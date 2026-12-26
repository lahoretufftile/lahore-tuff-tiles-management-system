/** Builders for the trigger tests: master data and documents posted the way a Worker would. */
import type { D1Database, D1PreparedStatement } from '@cloudflare/workers-types';
import { discountShares, lineGross, returnCredit, toSqlInteger } from '@ltt/shared';
import { expect } from 'vitest';
import { id, insert, type Row } from './fixture';

const pkt = (daysAgo: number) =>
  new Date(Date.now() + 5 * 3600_000 - daysAgo * 86_400_000).toISOString().slice(0, 10);
export const TODAY = pkt(0);
export const daysAgo = pkt;
export const YEAR = Number(TODAY.slice(0, 4));
export const NOW = `${TODAY} 10:00:00`;

/** Error codes that a test has seen the database raise. */
export const seen = new Set<string>();

let db: D1Database;
let serial = 0;
export const key = (prefix: string) => id(`${prefix}-${++serial}`);
export const q = (sql: string, ...args: unknown[]) => db.prepare(sql).bind(...args);
export const run = (...statements: D1PreparedStatement[]) => db.batch(statements);
export const get = async <T = Row>(sql: string, ...args: unknown[]) =>
  (await q(sql, ...args).first<T>())!;
export const all = async <T = Row>(sql: string, ...args: unknown[]) =>
  (await q(sql, ...args).all<T>()).results;
export const val = async (sql: string, ...args: unknown[]) =>
  Object.values(await get<Record<string, number>>(sql, ...args))[0]!;

/** Expects the whole batch to be refused with this code. */
export async function refused(code: string, ...statements: D1PreparedStatement[]) {
  await expect(db.batch(statements)).rejects.toThrow(new RegExp(`\\b${code}\\b`));
  seen.add(code);
}

export const add = (table: string, row: Row) => insert(db, table, row);

/** One INSERT for all the lines of a document, so a long document stays within the query limit. */
export function many(table: string, rows: Row[]): D1PreparedStatement[] {
  if (rows.length === 0) return [];
  const columns = Object.keys(rows[0]!);
  const picked = columns.map((c) => `value->>'${c}'`).join(', ');
  return [
    q(
      `INSERT INTO ${table} (${columns.join(', ')}) SELECT ${picked} FROM json_each(?1) ORDER BY key`,
      JSON.stringify(rows),
    ),
  ];
}
const who = () => ({ created_by: id('emp'), session_id: id('ses') });
const owned = () => ({ created_by: id('owner'), session_id: id('oses') });
export const post = (table: string, docId: string) =>
  q(`UPDATE ${table} SET status = 'posted' WHERE id = ?`, docId);
export const voidDoc = (
  table: string,
  docId: string,
  by = 'owner',
  approval: string | null = null,
) =>
  q(
    `UPDATE ${table} SET status = 'void', voided_by = ?, voided_at = ?, void_reason = 'entered by mistake',
     void_approval_id = ? WHERE id = ?`,
    id(by),
    NOW,
    approval,
    docId,
  );
const sealed = (docId: string, status: 'posted' | 'unsealed' = 'posted') => ({
  id: docId,
  status,
  idempotency_key: docId,
  ...who(),
});

export async function approval(entity: string): Promise<string> {
  const pin = key('pin');
  await add('pin_approvals', {
    id: pin,
    session_id: id('oses'),
    requested_by: id('owner'),
    action_key: 'test',
    entity_type: 'test',
    entity_id: entity,
    reason: 'test',
    approved_at: NOW,
  }).run();
  return pin;
}

/** The next document number for a table and location. */
export async function number(table: string, code: string, loc: string, date = TODAY) {
  const year = Number(date.slice(0, 4));
  const seq =
    Number(
      await val(
        `SELECT COALESCE(MAX(doc_seq), 0) FROM ${table} WHERE location_id = ? AND doc_year = ?`,
        id(loc),
        year,
      ),
    ) + 1;
  return {
    location_id: id(loc),
    doc_year: year,
    doc_seq: seq,
    doc_no: `${loc}-${code}-${year}-${String(seq).padStart(6, '0')}`,
  };
}
export const noNumber = (loc: string) => ({
  location_id: id(loc),
  doc_year: null,
  doc_seq: null,
  doc_no: null,
});

export async function setUp(database: D1Database) {
  db = database;
  const statements = [];
  for (const code of ['HO', 'JC', 'PH', 'PL']) {
    const unit = code === 'HO' ? 0 : 1;
    statements.push(
      add('locations', {
        id: id(code),
        code,
        name: code,
        location_type: unit ? 'factory' : 'office',
        can_hold_stock: unit,
        can_produce: unit,
        can_hold_cash: 1,
        status: 'operational',
      }),
      add('cash_accounts', {
        id: id(`cash-${code}`),
        location_id: id(code),
        name: `Cash ${code}`,
        account_type: 'cash',
        is_active: 1,
      }),
    );
  }
  statements.push(
    add('cash_accounts', {
      id: id('bank'),
      location_id: id('HO'),
      name: 'Bank',
      account_type: 'bank',
      is_active: 1,
    }),
    add('employees', { id: id('owner'), name: 'Owner', is_owner: 1, status: 'active' }),
    add('employees', { id: id('emp'), name: 'Staff', is_owner: 0, status: 'active' }),
  );
  for (const [acc, type] of [
    ['staff', 'staff'],
    ['boss', 'owner'],
  ]) {
    statements.push(
      add('accounts', {
        id: id(acc!),
        account_type: type!,
        username: acc!,
        password_hash: 'test-only',
        password_algo: 'none',
        failed_login_count: 0,
        failed_pin_count: 0,
        is_active: 1,
      }),
    );
  }
  for (const [ses, acc, emp] of [
    ['ses', 'staff', 'emp'],
    ['oses', 'boss', 'owner'],
  ]) {
    statements.push(
      add('sessions', {
        id: id(ses!),
        account_id: id(acc!),
        employee_id: id(emp!),
        token_hash: ses!,
        created_at: NOW,
        expires_at: NOW,
      }),
    );
  }
  statements.push(
    add('units', { id: id('u'), code: 'PC', name: 'Piece', is_active: 1 }),
    add('units', { id: id('box'), code: 'BOX', name: 'Box', is_active: 1 }),
    add('product_categories', { id: id('cat'), name: 'Tiles', is_active: 1 }),
    add('expense_categories', { id: id('ec'), name: 'Fuel', is_production: 1, is_active: 1 }),
  );
  await run(...statements);
  // Money can only be paid out of an account that holds it.
  await run(
    ...['cash-HO', 'cash-JC', 'cash-PH', 'cash-PL', 'bank'].map(
      (a) => fund(a, 1_000_000_000_000_000).statement,
    ),
  );
}

export function fund(account: string, amount: number) {
  const docId = key('fund');
  return {
    id: docId,
    statement: add('money_entries', {
      ...sealed(docId),
      entry_type: 'opening_balance',
      amount_paisa: amount,
      entry_date: TODAY,
      cash_account_id: id(account),
      reason: 'opening balance',
      created_by: id('owner'),
      session_id: id('oses'),
    }),
  };
}

async function item(type: 'product' | 'raw_material') {
  const itemId = key(type === 'product' ? 'tile' : 'mat');
  await run(
    add('items', {
      id: itemId,
      item_type: type,
      code: itemId,
      name: type,
      base_unit_id: id('u'),
      is_active: 1,
    }),
    type === 'product'
      ? add('products', { item_id: itemId, category_id: id('cat') })
      : add('raw_materials', { item_id: itemId }),
  );
  return itemId;
}
export const product = () => item('product');
export const material = () => item('raw_material');

export async function customer() {
  const c = key('cust');
  await add('customers', {
    id: c,
    code: c,
    name: 'Customer',
    discount_bps: 0,
    is_walk_in: 0,
    is_active: 1,
  }).run();
  return c;
}
export async function supplier() {
  const s = key('sup');
  await add('suppliers', { id: s, code: s, name: 'Supplier', is_active: 1 }).run();
  return s;
}

// ---- stock ----
export interface AdjustLine {
  item: string;
  qty: number;
  cost?: number | null;
}
export async function adjustment(
  loc: string,
  type: string,
  lines: AdjustLine[],
  options: { approval?: string | null } = {},
) {
  const docId = key('adj');
  const pin = options.approval === undefined ? await approval(docId) : options.approval;
  const num =
    type === 'opening_balance' ? noNumber(loc) : await number('stock_adjustments', 'ADJ', loc);
  const lineIds = lines.map(() => key('adjl'));
  return {
    id: docId,
    lineIds,
    statements: [
      add('stock_adjustments', {
        ...sealed(docId, 'unsealed'),
        ...num,
        adjustment_type: type,
        adjustment_date: TODAY,
        reason: 'test',
        approval_id: pin,
      }),
      ...many(
        'stock_adjustment_items',
        lines.map((l, i) => ({
          id: lineIds[i]!,
          stock_adjustment_id: docId,
          line_no: i + 1,
          item_id: l.item,
          delta_qty_milli: l.qty,
          unit_cost_paisa: l.cost ?? null,
        })),
      ),
      post('stock_adjustments', docId),
    ],
  };
}
export async function stock(loc: string, itemId: string, qty: number, cost?: number) {
  const doc = await adjustment(loc, 'found', [{ item: itemId, qty, cost: cost ?? null }]);
  await run(...doc.statements);
}
export const balance = async (loc: string, itemId: string) =>
  (await q(
    'SELECT quantity_milli AS qty, value_paisa AS value FROM stock_balances WHERE location_id = ? AND item_id = ?',
    id(loc),
    itemId,
  ).first<{ qty: number; value: number | null }>()) ?? { qty: 0, value: null };

// ---- sales ----
export interface SaleLine {
  item: string;
  qty: number;
  price: number;
  loc?: string;
  discount?: number;
  replaces?: string | null;
  orderItem?: string | null;
}
export interface SaleOptions {
  customer: string;
  lines: SaleLine[];
  location?: string;
  invoiceDiscount?: number;
  delivery?: number;
  order?: string;
  replaces?: string;
  adjustment?: number;
  replacementFor?: string;
  date?: string;
  /** Change a computed column to show that the database refuses it. */
  header?: Row;
  line?: Row;
}
export async function sale(o: SaleOptions) {
  const docId = key('sale');
  const units = new Set(o.lines.map((l) => l.loc ?? 'JC'));
  const location = o.location ?? (units.size === 1 ? [...units][0]! : 'HO');
  const gross = o.lines.map((l) => toSqlInteger(lineGross(BigInt(l.qty), BigInt(l.price))));
  const discounts = o.lines.map((l) => l.discount ?? 0);
  const invoiceDiscount = o.invoiceDiscount ?? 0;
  const shares = discountShares(
    BigInt(invoiceDiscount),
    gross.map((g, i) => BigInt(g - discounts[i]!)),
  ).map(toSqlInteger);
  const sum = (a: number[]) => a.reduce((x, y) => x + y, 0);
  const total = sum(gross) - sum(discounts) - invoiceDiscount + (o.delivery ?? 0);
  const lineIds = o.lines.map(() => key('line'));
  const statements = [
    add('sales', {
      ...sealed(docId, 'unsealed'),
      ...(await number('sales', 'INV', location, o.date)),
      sale_type: 'delivery',
      customer_id: o.customer,
      sales_order_id: o.order ?? null,
      replacement_for_return_id: o.replacementFor ?? null,
      sale_date: o.date ?? TODAY,
      fulfilment: 'pickup',
      subtotal_paisa: sum(gross),
      line_discount_paisa: sum(discounts),
      invoice_discount_paisa: invoiceDiscount,
      delivery_charge_paisa: o.delivery ?? 0,
      total_paisa: total,
      return_adjustment_paisa: o.adjustment ?? 0,
      replaces_id: o.replaces ?? null,
      ...o.header,
    }),
    ...many(
      'sale_items',
      o.lines.map((l, i) => ({
        id: lineIds[i]!,
        sale_id: docId,
        line_no: i + 1,
        sales_order_item_id: l.orderItem ?? null,
        replaces_sale_item_id: l.replaces ?? null,
        supplying_location_id: id(l.loc ?? 'JC'),
        item_id: l.item,
        item_description: 'Tile',
        entered_unit_id: id('u'),
        entered_qty_milli: l.qty,
        factor_num: 1,
        factor_den: 1,
        base_qty_milli: l.qty,
        unit_price_paisa: l.price,
        gross_paisa: gross[i]!,
        line_discount_paisa: discounts[i]!,
        invoice_discount_share_paisa: shares[i]!,
        net_paisa: gross[i]! - discounts[i]! - shares[i]!,
        ...o.line,
      })),
    ),
  ];
  const seal = post('sales', docId);
  return { id: docId, lineIds, total, draft: statements, seal, statements: [...statements, seal] };
}

export interface ReturnLine {
  line: string;
  qty: number;
  condition?: 'sellable' | 'damaged';
  credit?: number;
}
export async function saleReturn(o: {
  sale: string;
  customer: string;
  lines: ReturnLine[];
  location?: string;
  settlement?: string;
}) {
  const docId = key('ret');
  const location = o.location ?? 'JC';
  const lines = [];
  for (const l of o.lines) {
    let credit = l.credit;
    if (credit === undefined) {
      // The same figures the database uses: earlier invoices in the chain, then this line.
      const r = await get<{
        net: number;
        sold: number;
        earlier: number;
        own: number;
        paid: number;
      }>(
        `SELECT i.net_paisa AS net, i.base_qty_milli AS sold,
           (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN
              (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = i.id)) AS earlier,
           (SELECT COALESCE(SUM(base_qty_milli), 0) FROM v_posted_returns WHERE sale_item_id = i.id) AS own,
           (SELECT COALESCE(SUM(credit_paisa), 0) FROM v_posted_returns WHERE sale_item_id = i.id) AS paid
         FROM sale_items i WHERE i.id = ?`,
        l.line,
      );
      const part = (returned: number) =>
        returnCredit({
          lineNetPaisa: BigInt(r.net),
          soldMilli: BigInt(r.sold),
          returnedSoFarMilli: BigInt(Math.min(returned, r.sold)),
          creditInEffectPaisa: 0n,
        });
      const before = r.earlier ? part(r.earlier) : 0n;
      const due = part(r.earlier + r.own + l.qty) - before - BigInt(r.paid);
      credit = due > 0n ? toSqlInteger(due) : 0;
    }
    lines.push({ ...l, credit, id: key('retl') });
  }
  const total = lines.reduce((s, l) => s + l.credit, 0);
  return {
    id: docId,
    total,
    statements: [
      add('sale_returns', {
        ...sealed(docId, 'unsealed'),
        ...(await number('sale_returns', 'RET', location)),
        sale_id: o.sale,
        customer_id: o.customer,
        return_date: TODAY,
        settlement: o.settlement ?? 'credit',
        total_paisa: total,
        reason: 'test',
      }),
      ...many(
        'sale_return_items',
        lines.map((l) => ({
          id: l.id,
          sale_return_id: docId,
          sale_item_id: l.line,
          base_qty_milli: l.qty,
          credit_paisa: l.credit,
          condition: l.condition ?? 'sellable',
        })),
      ),
      post('sale_returns', docId),
    ],
  };
}

export async function payment(
  customerId: string,
  amount: number,
  options: { method?: string; location?: string; account?: string; order?: string } = {},
) {
  const docId = key('pay');
  const method = options.method ?? 'cash';
  const location = options.location ?? 'JC';
  const opening = method === 'opening_advance';
  const account = opening
    ? null
    : (options.account ?? (method === 'cash' ? `cash-${location}` : 'bank'));
  const statement = add('customer_payments', {
    ...sealed(docId),
    ...(opening ? noNumber(location) : await number('customer_payments', 'RCP', location)),
    customer_id: customerId,
    sales_order_id: options.order ?? null,
    payment_date: TODAY,
    amount_paisa: amount,
    method,
    cash_account_id: account && id(account),
    unallocated_paisa: amount,
  });
  return { id: docId, statement };
}
export const allocate = (paymentId: string, saleId: string, amount: number) =>
  add('payment_allocations', {
    id: key('al'),
    customer_payment_id: paymentId,
    sale_id: saleId,
    amount_paisa: amount,
    status: 'active',
    created_by: id('emp'),
  });
export const reverse = (table: string, where: string, value: string, reason = 'correction') =>
  q(
    `UPDATE ${table} SET status = 'reversed', reversal_reason = ? WHERE ${where} = ? AND status = 'active'`,
    reason,
    value,
  );
export const refund = (
  paymentId: string,
  customerId: string,
  amount: number,
  options: { method?: string; account?: string; extra?: Row } = {},
) => {
  const docId = key('cref');
  const method = options.method ?? 'cash';
  return {
    id: docId,
    statement: add('customer_refunds', {
      ...sealed(docId),
      customer_id: customerId,
      customer_payment_id: paymentId,
      cash_account_id: id(options.account ?? (method === 'cash' ? 'cash-JC' : 'bank')),
      refund_date: TODAY,
      amount_paisa: amount,
      method,
      cheque_state: method === 'cheque' ? 'pending' : null,
      reason: 'test',
      ...options.extra,
    }),
  };
};
export const unused = (table: string, docId: string) =>
  val(`SELECT unallocated_paisa FROM ${table} WHERE id = ?`, docId);
export const due = (saleId: string) =>
  val(
    `SELECT total_paisa + return_adjustment_paisa - (SELECT COALESCE(SUM(amount_paisa), 0)
       FROM payment_allocations WHERE sale_id = s.id AND status = 'active') FROM sales s WHERE id = ?`,
    saleId,
  );
export const cash = (column: string, docId: string) =>
  val(`SELECT COALESCE(SUM(amount_paisa), 0) FROM cash_transactions WHERE ${column} = ?`, docId);
export const clearCheque = (table: string, docId: string, state: 'cleared' | 'bounced') =>
  q(
    `UPDATE ${table} SET cheque_state = ?, cheque_state_date = ? WHERE id = ?`,
    state,
    TODAY,
    docId,
  );

// ---- purchasing ----
export interface PurchaseLine {
  item?: string;
  qty: number;
  price: number;
  loc?: string;
  total?: number;
}
export function purchase(supplierId: string, lines: PurchaseLine[], header: Row = {}) {
  const docId = key('pur');
  const lineIds = lines.map(() => key('puri'));
  const allocationIds = lines.map(() => key('pura'));
  const totals = lines.map((l) => l.total ?? Math.floor((l.qty * l.price + 500) / 1000));
  const total = totals.reduce((a, b) => a + b, 0);
  return {
    id: docId,
    lineIds,
    allocationIds,
    total,
    statements: [
      add('purchases', {
        ...sealed(docId, 'unsealed'),
        supplier_id: supplierId,
        purchase_type: 'purchase',
        purchase_date: TODAY,
        total_paisa: total,
        discount_paisa: 0,
        ...header,
      }),
      ...many(
        'purchase_items',
        lines.map((l, i) => ({
          id: lineIds[i]!,
          purchase_id: docId,
          line_no: i + 1,
          line_kind: l.item ? 'material' : 'supply',
          item_id: l.item ?? null,
          unit_id: l.item ? id('u') : null,
          expense_category_id: l.item ? null : id('ec'),
          description: 'line',
          qty_milli: l.qty,
          unit_price_paisa: l.price,
          line_total_paisa: totals[i]!,
        })),
      ),
      ...many(
        'purchase_allocations',
        lines.map((l, i) => allocationRow(allocationIds[i]!, lineIds[i]!, l.loc ?? 'JC', l.qty)),
      ),
      post('purchases', docId),
    ],
  };
}
const allocationRow = (allocationId: string, lineId: string, loc: string, qty: number) => ({
  id: allocationId,
  purchase_item_id: lineId,
  location_id: id(loc),
  qty_milli: qty,
  status: 'active',
  created_by: id('emp'),
});
export const allocation = (allocationId: string, lineId: string, loc: string, qty: number) =>
  add('purchase_allocations', allocationRow(allocationId, lineId, loc, qty));
export function receipt(
  purchaseId: string,
  lines: { allocation: string; qty: number; value: number; replaces?: string }[],
  loc = 'JC',
) {
  const docId = key('rec');
  const lineIds = lines.map(() => key('recl'));
  return {
    id: docId,
    lineIds,
    statements: [
      add('purchase_receipts', {
        ...sealed(docId, 'unsealed'),
        purchase_id: purchaseId,
        location_id: id(loc),
        receipt_date: TODAY,
      }),
      ...many(
        'purchase_receipt_items',
        lines.map((l, i) => ({
          id: lineIds[i]!,
          purchase_receipt_id: docId,
          purchase_allocation_id: l.allocation,
          qty_milli: l.qty,
          value_paisa: l.value,
          replaces_return_item_id: l.replaces ?? null,
        })),
      ),
      post('purchase_receipts', docId),
    ],
  };
}
export function supplierPayment(
  supplierId: string,
  amount: number,
  options: { method?: string; account?: string | null } = {},
) {
  const docId = key('spay');
  const method = options.method ?? 'bank_transfer';
  const account =
    options.account !== undefined
      ? options.account
      : method === 'opening_advance'
        ? null
        : method === 'cash'
          ? 'cash-HO'
          : 'bank';
  return {
    id: docId,
    statement: add('supplier_payments', {
      ...sealed(docId),
      supplier_id: supplierId,
      payment_date: TODAY,
      amount_paisa: amount,
      method,
      cash_account_id: account && id(account),
      cheque_state: method === 'cheque' ? 'pending' : null,
      unallocated_paisa: amount,
    }),
  };
}
export const supplierAllocate = (paymentId: string, purchaseId: string, amount: number) =>
  add('supplier_payment_allocations', {
    id: key('sal'),
    supplier_payment_id: paymentId,
    purchase_id: purchaseId,
    amount_paisa: amount,
    status: 'active',
    created_by: id('emp'),
  });
export function creditNote(
  supplierId: string,
  purchaseId: string,
  kind: string,
  amount: number,
  lines: { receiptItem: string; qty: number }[] = [],
  purchaseItem: string | null = null,
) {
  const docId = key('cn');
  const lineIds = lines.map(() => key('cnl'));
  return {
    id: docId,
    lineIds,
    statements: [
      add('supplier_credit_notes', {
        ...sealed(docId, 'unsealed'),
        supplier_id: supplierId,
        purchase_id: purchaseId,
        purchase_item_id: purchaseItem,
        kind,
        note_date: TODAY,
        amount_paisa: amount,
        reason: 'test',
      }),
      ...lines.map((l, i) =>
        add('supplier_return_items', {
          id: lineIds[i]!,
          supplier_credit_note_id: docId,
          purchase_receipt_item_id: l.receiptItem,
          qty_milli: l.qty,
        }),
      ),
      post('supplier_credit_notes', docId),
    ],
  };
}
export function supplierRefund(
  supplierId: string,
  paymentId: string,
  amount: number,
  options: {
    purchase?: string | null;
    note?: string | null;
    account?: string;
    method?: string;
  } = {},
) {
  const docId = key('sref');
  return {
    id: docId,
    statement: add('supplier_refunds', {
      ...sealed(docId),
      supplier_id: supplierId,
      supplier_payment_id: paymentId,
      purchase_id: options.purchase ?? null,
      supplier_credit_note_id: options.note ?? null,
      cash_account_id: id(options.account ?? 'bank'),
      refund_date: TODAY,
      amount_paisa: amount,
      method: options.method ?? 'bank_transfer',
    }),
  };
}

// ---- expenses and money ----
export function expense(amount: number, splits?: [string, number][], header: Row = {}) {
  const docId = key('exp');
  return {
    id: docId,
    statements: [
      add('expenses', {
        ...sealed(docId, 'unsealed'),
        category_id: id('ec'),
        expense_date: TODAY,
        amount_paisa: amount,
        description: 'test',
        ...header,
      }),
      ...(splits ?? [['JC', amount]]).map(([loc, part]) =>
        add('expense_splits', {
          id: key('spl'),
          expense_id: docId,
          location_id: id(loc as string),
          amount_paisa: part as number,
        }),
      ),
      post('expenses', docId),
    ],
  };
}
export const expenseAllocate = (paymentId: string, expenseId: string, amount: number) =>
  add('expense_payment_allocations', {
    id: key('eal'),
    expense_payment_id: paymentId,
    expense_id: expenseId,
    amount_paisa: amount,
    status: 'active',
    created_by: id('emp'),
  });
export function expensePayment(
  amount: number,
  parts: [string, number][],
  options: { method?: string; account?: string } = {},
) {
  const docId = key('epay');
  const method = options.method ?? 'cash';
  return {
    id: docId,
    statements: [
      add('expense_payments', {
        ...sealed(docId, 'unsealed'),
        cash_account_id: id(options.account ?? (method === 'cash' ? 'cash-JC' : 'bank')),
        payment_date: TODAY,
        amount_paisa: amount,
        method,
        cheque_state: method === 'cheque' ? 'pending' : null,
      }),
      ...parts.map(([expenseId, part]) => expenseAllocate(docId, expenseId, part)),
      post('expense_payments', docId),
    ],
  };
}
export function owned_expense(amount: number, replaces: string) {
  return expense(amount, undefined, { replaces_id: replaces, ...owned() });
}
