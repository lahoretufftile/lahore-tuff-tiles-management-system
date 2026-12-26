/**
 * Money, balance, stock, audit and long-document checks on the real Stage B schema (LOCAL D1 only).
 * No triggers exist yet: these show what the tables and integer SQL do, not database enforcement
 * of cross-row rules.
 */
import type { D1Database, D1PreparedStatement } from '@cloudflare/workers-types';
import {
  discountShares,
  lineGross,
  parseRupees,
  rateDiscount,
  returnCredit,
  toSqlInteger,
} from '@ltt/shared';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { id, insert, loadFixture, type Row } from './fixture';
import { createLocalD1, type LocalD1 } from './harness';

let local: LocalD1;
let db: D1Database;
const q = (sql: string, ...args: unknown[]) => db.prepare(sql).bind(...args);
const get = async <T = Row>(sql: string, ...args: unknown[]) => (await q(sql, ...args).first<T>())!;
const count = async (table: string, where = '1') =>
  (await get<{ n: number }>(`SELECT COUNT(*) AS n FROM ${table} WHERE ${where}`)).n;

/** The free plan allows 50 queries per Worker request; sign-in and lookups need some of them. */
const DOCUMENT_QUERY_BUDGET = 10;

async function post(name: string, statements: D1PreparedStatement[]) {
  expect(statements.length).toBeLessThanOrEqual(DOCUMENT_QUERY_BUDGET);
  const results = await db.batch(statements);
  const written = results.reduce((sum, r) => sum + (r.meta.rows_written ?? 0), 0);
  console.log(`${name}: ${statements.length} queries in one batch, ${written} rows written`);
}

const who = { created_by: id('emp'), session_id: id('ses') };
const audit = (table: string, entity: string) =>
  q(
    `INSERT INTO audit_log (id, occurred_at, employee_id, session_id, action, entity_type, entity_id, summary)
     VALUES (?1, '2026-02-01 10:00:00', ?2, ?3, 'post', ?4,
       (SELECT id FROM ${table} WHERE id = ?5 AND status = 'posted'), 'posted')`,
    id(`a-${entity.slice(0, 20)}`),
    id('emp'),
    id('ses'),
    table,
    id(entity),
  );

/** One multi-row insert from a single JSON parameter. */
function insertMany(table: string, rows: Row[]) {
  const columns = Object.keys(rows[0]!);
  return q(
    `INSERT INTO ${table} (${columns.join(', ')})
     SELECT ${columns.map((c) => `value->>'${c}'`).join(', ')} FROM json_each(?1)`,
    JSON.stringify(rows),
  );
}

const PRICE = 10050; // Rs 100.50 per unit, so every line rounds up to Rs 101

function invoice(key: string, seq: number, lines: number, gross = 10100) {
  const total = lines * gross;
  return {
    header: insert(db, 'sales', {
      id: id(key),
      location_id: id('JC'),
      doc_year: 2027,
      doc_seq: seq,
      doc_no: `JC-INV-2027-${String(seq).padStart(6, '0')}`,
      sale_type: 'delivery',
      customer_id: id('cust'),
      sale_date: '2027-01-05',
      fulfilment: 'pickup',
      subtotal_paisa: total,
      line_discount_paisa: 0,
      invoice_discount_paisa: 0,
      delivery_charge_paisa: 0,
      total_paisa: total,
      return_adjustment_paisa: 0,
      status: 'unsealed',
      idempotency_key: key,
      ...who,
    }),
    lines: insertMany(
      'sale_items',
      Array.from({ length: lines }, (_, i) => ({
        id: id(`${key}-${i}`),
        sale_id: id(key),
        line_no: i + 1,
        supplying_location_id: id('JC'),
        item_id: id('tile'),
        item_description: 'Tile',
        entered_unit_id: id('u'),
        entered_qty_milli: 1000,
        factor_num: 1,
        factor_den: 1,
        base_qty_milli: 1000,
        unit_price_paisa: PRICE,
        gross_paisa: gross,
        line_discount_paisa: 0,
        invoice_discount_share_paisa: 0,
        net_paisa: gross,
      })),
    ),
    seal: q(`UPDATE sales SET status = 'posted' WHERE id = ?`, id(key)),
    audit: audit('sales', key),
  };
}

beforeAll(async () => {
  local = await createLocalD1('schema/wrangler.toml');
  db = local.db;
  await loadFixture(db);
});

afterAll(async () => {
  await local?.dispose();
});

describe('whole-rupee rounding on stored invoice lines', () => {
  it.each([
    ['100.49', 10000, 10100],
    ['100.50', 10100, 10000],
  ])('a line of Rs %s is stored as %i paisa and nothing else', async (price, right, wrong) => {
    const unitPrice = parseRupees(price);
    expect(toSqlInteger(lineGross(1000n, unitPrice))).toBe(right);
    const line = (key: string, gross: number) =>
      insert(db, 'sale_items', {
        id: id(key),
        sale_id: id('s1'),
        line_no: gross,
        supplying_location_id: id('JC'),
        item_id: id('tile'),
        item_description: 'Tile',
        entered_unit_id: id('u'),
        entered_qty_milli: 1000,
        factor_num: 1,
        factor_den: 1,
        base_qty_milli: 1000,
        unit_price_paisa: toSqlInteger(unitPrice),
        gross_paisa: gross,
        line_discount_paisa: 0,
        invoice_discount_share_paisa: 0,
        net_paisa: gross,
      });
    await expect(line(`bad-${price}`, wrong).run()).rejects.toThrow(/gross_half_up/);
    await line(`good-${price}`, right).run();
  });

  it('refuses a fraction of a paisa instead of storing a decimal', async () => {
    await expect(q('UPDATE expenses SET amount_paisa = 100.5').run()).rejects.toThrow(
      /cannot store REAL|datatype/i,
    );
  });
});

describe('integer SQL agrees with the TypeScript functions', () => {
  let seed = 11;
  const next = (max: number) => (seed = (seed * 48271) % 2147483647) % max;

  it('for 2,000 line amounts, discounts and return credits each', async () => {
    const vectors = Array.from({ length: 2000 }, () => {
      const qty = next(5_000_000) + 1;
      const price = next(1_000_000);
      const amount = next(10_000_000) * 100;
      const bps = next(10001);
      const net = next(1_000_000) * 100;
      const sold = next(100_000) + 1;
      const returned = next(sold) + 1;
      return { qty, price, amount, bps, net, sold, returned };
    });
    const { results } = await q(
      `SELECT ((value->>'qty') * (value->>'price') + 50000) / 100000 * 100 AS gross,
              ((value->>'amount') * (value->>'bps') + 500000) / 1000000 * 100 AS discount,
              (2 * (value->>'net') * (value->>'returned') + 100 * (value->>'sold'))
                / (200 * (value->>'sold')) * 100 AS credit
       FROM json_each(?1) ORDER BY key`,
      JSON.stringify(vectors),
    ).all<{ gross: number; discount: number; credit: number }>();
    const expected = vectors.map((v) => ({
      gross: Number(lineGross(BigInt(v.qty), BigInt(v.price))),
      discount: Number(rateDiscount(BigInt(v.amount), BigInt(v.bps))),
      credit: Number(
        returnCredit({
          lineNetPaisa: BigInt(v.net),
          soldMilli: BigInt(v.sold),
          returnedSoFarMilli: BigInt(v.returned),
          creditInEffectPaisa: 0n,
        }),
      ),
    }));
    expect(results).toEqual(expected);
  });

  it('stores discount shares that add up to the invoice discount', () => {
    expect(discountShares(20100n, [1005000n, 1005000n])).toEqual([10100n, 10000n]);
  });
});

describe('financial balances from stored rows', () => {
  it('buy 100 at Rs 1,000, receive 40, pay Rs 50,000: owed for Rs 40,000, advance Rs 10,000', async () => {
    await db.batch([
      insert(db, 'suppliers', { id: id('sup2'), code: 'S2', name: 'S', is_active: 1 }),
      insert(db, 'purchases', {
        id: id('p2'),
        supplier_id: id('sup2'),
        purchase_type: 'purchase',
        purchase_date: '2027-01-01',
        total_paisa: 10_000_000,
        discount_paisa: 0,
        status: 'posted',
        idempotency_key: 'p2',
        ...who,
      }),
      insert(db, 'purchase_items', {
        id: id('p2i'),
        purchase_id: id('p2'),
        line_no: 1,
        line_kind: 'material',
        item_id: id('cem'),
        unit_id: id('u'),
        description: 'Cement',
        qty_milli: 100_000,
        unit_price_paisa: 100_000,
        line_total_paisa: 10_000_000,
      }),
      insert(db, 'purchase_allocations', {
        id: id('p2a'),
        purchase_item_id: id('p2i'),
        location_id: id('JC'),
        qty_milli: 100_000,
        status: 'active',
        created_by: id('emp'),
      }),
      insert(db, 'purchase_receipts', {
        id: id('p2r'),
        purchase_id: id('p2'),
        location_id: id('JC'),
        receipt_date: '2027-01-02',
        status: 'posted',
        idempotency_key: 'p2r',
        ...who,
      }),
      insert(db, 'purchase_receipt_items', {
        id: id('p2ri'),
        purchase_receipt_id: id('p2r'),
        purchase_allocation_id: id('p2a'),
        qty_milli: 40_000,
        value_paisa: 4_000_000,
      }),
      insert(db, 'supplier_payments', {
        id: id('p2pay'),
        supplier_id: id('sup2'),
        payment_date: '2027-01-02',
        amount_paisa: 5_000_000,
        method: 'bank_transfer',
        cash_account_id: id('bank'),
        unallocated_paisa: 0,
        status: 'posted',
        idempotency_key: 'p2pay',
        ...who,
      }),
      insert(db, 'supplier_payment_allocations', {
        id: id('p2al'),
        supplier_payment_id: id('p2pay'),
        purchase_id: id('p2'),
        amount_paisa: 5_000_000,
        status: 'active',
        created_by: id('emp'),
      }),
    ]);
    const balance = await get(
      `WITH received AS (
         SELECT COALESCE(SUM(i.value_paisa), 0) AS v FROM purchase_receipt_items i
         JOIN purchase_receipts r ON r.id = i.purchase_receipt_id
         WHERE r.purchase_id = ?1 AND r.status = 'posted' AND i.replaces_return_item_id IS NULL),
       paid AS (
         SELECT COALESCE(SUM(amount_paisa), 0) AS v FROM supplier_payment_allocations
         WHERE purchase_id = ?1 AND status = 'active')
       SELECT received.v AS liability, MAX(received.v - paid.v, 0) AS due,
              MAX(paid.v - received.v, 0) AS advance FROM received, paid`,
      id('p2'),
    );
    expect(balance).toEqual({ liability: 4_000_000, due: 0, advance: 1_000_000 });
  });

  it('customer due is the invoice total less active allocations, ignoring reversed ones', async () => {
    const inv = invoice('due1', 1, 2);
    await db.batch([inv.header, inv.lines, inv.seal, inv.audit]);
    const allocation = (key: string, amount: number, status: string) =>
      insert(db, 'payment_allocations', {
        id: id(key),
        customer_payment_id: id('pay'),
        sale_id: id('due1'),
        amount_paisa: amount,
        status,
        created_by: id('emp'),
      });
    await db.batch([allocation('al1', 5000, 'reversed'), allocation('al2', 6000, 'active')]);
    const row = await get<{ due: number }>(
      `SELECT total_paisa + return_adjustment_paisa - COALESCE((SELECT SUM(amount_paisa)
         FROM payment_allocations WHERE sale_id = s.id AND status = 'active'), 0) AS due
       FROM sales s WHERE id = ?`,
      id('due1'),
    );
    expect(row.due).toBe(20200 - 6000);
  });
});

describe('stock integrity and audit history', () => {
  const movement = (seq: number, key: string, qty: number) =>
    insert(db, 'stock_movements', {
      seq,
      id: id(key),
      location_id: id('JC'),
      item_id: id('tile'),
      movement_type: qty > 0 ? 'adjustment_in' : 'adjustment_out',
      quantity_milli: qty,
      movement_date: '2027-01-01',
      stock_adjustment_item_id: id('adji'),
      created_at: '2027-01-01 10:00:00',
    });
  const change = (qty: number) =>
    q(
      `UPDATE stock_balances SET quantity_milli = quantity_milli + CAST(?1 AS INTEGER)
       WHERE location_id = ?2 AND item_id = ?3`,
      qty,
      id('JC'),
      id('tile'),
    );

  it('a balance below zero is refused and takes the whole batch with it', async () => {
    const before = await count('stock_movements');
    await expect(db.batch([movement(100, 'mneg', -1), change(-1)])).rejects.toThrow(
      /quantity_milli_not_negative/,
    );
    expect(await count('stock_movements')).toBe(before);
  });

  it('a change that posts nothing cannot write an audit row, and undoes the batch', async () => {
    const inv = invoice('noaudit', 2, 1);
    await expect(db.batch([inv.header, inv.lines, inv.audit])).rejects.toThrow(/NOT NULL/);
    expect(await count('sales', `idempotency_key = 'noaudit'`)).toBe(0);
    expect(await count('sale_items', `sale_id = '${id('noaudit')}'`)).toBe(0);
  });

  it.todo('posting creates stock and cash rows and keeps balances equal to them (Stage C trigger)');
  it.todo('audit_log, ledgers and posted documents refuse edits and deletes (Stage C trigger)');
});

describe('long documents stay within the query limit, in one batch', () => {
  it('a 200-line invoice', async () => {
    const inv = invoice('long', 3, 200);
    await post('200-line invoice', [inv.header, inv.lines, inv.seal, inv.audit]);
    const row = await get(
      `SELECT COUNT(*) AS lines, SUM(net_paisa) AS total FROM sale_items WHERE sale_id = ?`,
      id('long'),
    );
    expect(row).toEqual({ lines: 200, total: 200 * 10100 });
  });

  it('a bad 200th line leaves nothing behind', async () => {
    const inv = invoice('longbad', 4, 200);
    const spoil = q(
      `UPDATE sale_items SET net_paisa = 0 WHERE sale_id = ? AND line_no = 200`,
      id('longbad'),
    );
    await expect(db.batch([inv.header, inv.lines, spoil, inv.seal, inv.audit])).rejects.toThrow(
      /net_identity/,
    );
    expect(await count('sales', `idempotency_key = 'longbad'`)).toBe(0);
    expect(await count('sale_items', `sale_id = '${id('longbad')}'`)).toBe(0);
  });

  it('a 200-line purchase with allocations, then its receipt', async () => {
    const n = Array.from({ length: 200 }, (_, i) => i);
    await post('200-line purchase', [
      insert(db, 'purchases', {
        id: id('lp'),
        supplier_id: id('sup'),
        purchase_type: 'purchase',
        purchase_date: '2027-01-01',
        total_paisa: 200 * 100_000,
        discount_paisa: 0,
        status: 'unsealed',
        idempotency_key: 'lp',
        ...who,
      }),
      insertMany(
        'purchase_items',
        n.map((i) => ({
          id: id(`lpi-${i}`),
          purchase_id: id('lp'),
          line_no: i + 1,
          line_kind: 'material',
          item_id: id('cem'),
          unit_id: id('u'),
          description: 'Cement',
          qty_milli: 1000,
          unit_price_paisa: 100_000,
          line_total_paisa: 100_000,
        })),
      ),
      insertMany(
        'purchase_allocations',
        n.map((i) => ({
          id: id(`lpa-${i}`),
          purchase_item_id: id(`lpi-${i}`),
          location_id: id('JC'),
          qty_milli: 1000,
          status: 'active',
          created_by: id('emp'),
        })),
      ),
      q(`UPDATE purchases SET status = 'posted' WHERE id = ?`, id('lp')),
      audit('purchases', 'lp'),
    ]);
    await post('200-line receipt', [
      insert(db, 'purchase_receipts', {
        id: id('lr'),
        purchase_id: id('lp'),
        location_id: id('JC'),
        receipt_date: '2027-01-02',
        status: 'unsealed',
        idempotency_key: 'lr',
        ...who,
      }),
      insertMany(
        'purchase_receipt_items',
        n.map((i) => ({
          id: id(`lri-${i}`),
          purchase_receipt_id: id('lr'),
          purchase_allocation_id: id(`lpa-${i}`),
          qty_milli: 1000,
          value_paisa: 100_000,
        })),
      ),
      q(`UPDATE purchase_receipts SET status = 'posted' WHERE id = ?`, id('lr')),
      audit('purchase_receipts', 'lr'),
    ]);
    expect(await count('purchase_receipt_items', `purchase_receipt_id = '${id('lr')}'`)).toBe(200);
  });
});
