/** The cash (X-126), production (X-127) and dispatch and replacement (X-128) rules.
 * Registered by rules.test.ts, so they share its database and its refusal-code coverage check. */
import { describe, expect, it } from 'vitest';
import { id } from './fixture';
import * as w from './world';

const run = async (doc: { statements: Parameters<typeof w.run> }) => w.run(...doc.statements);
const settled = async (...work: Promise<unknown>[]) =>
  (await Promise.allSettled(work)).filter((r) => r.status === 'fulfilled').length;

// ---- X-126 ----
const FUNDS = 'insufficient_funds';

/** A new account holding exactly `amount`. */
async function account(amount: number, type: 'bank' | 'cash' = 'bank', loc = 'HO') {
  const name = w.key(type).replace(/\.+$/, '');
  await w.run(
    w.add('cash_accounts', {
      id: id(name),
      location_id: id(loc),
      name,
      account_type: type,
      is_active: 1,
    }),
    ...(amount ? [w.fund(name, amount).statement] : []),
  );
  return name;
}
const inAccount = (name: string) =>
  w.val(
    'SELECT COALESCE(SUM(amount_paisa), 0) FROM cash_transactions WHERE cash_account_id = ?',
    id(name),
  );

const who = (k: string) => ({
  id: k,
  status: 'posted',
  idempotency_key: k,
  created_by: id('emp'),
  session_id: id('ses'),
});
function entry(type: string, amount: number, name: string, extra: object = {}) {
  const k = w.key('me');
  return {
    id: k,
    statement: w.add('money_entries', {
      ...who(k),
      entry_type: type,
      amount_paisa: amount,
      entry_date: w.TODAY,
      cash_account_id: id(name),
      reason: 'test entry',
      ...extra,
    }),
  };
}
async function transfer(from: string, to: string, amount: number) {
  const k = w.key('tr');
  return {
    id: k,
    statement: w.add('money_transfers', {
      ...who(k),
      ...w.noNumber('HO'),
      transfer_date: w.TODAY,
      from_account_id: id(from),
      to_account_id: id(to),
      amount_paisa: amount,
    }),
  };
}
async function worker() {
  const k = w.key('wrk');
  await w.run(w.add('workers', { id: k, name: 'Worker', is_active: 1 }));
  return k;
}
function advance(workerId: string, type: string, amount: number, name: string) {
  const k = w.key('wa');
  return {
    id: k,
    statement: w.add('worker_advance_entries', {
      ...who(k),
      worker_id: workerId,
      entry_type: type,
      amount_paisa: amount,
      entry_date: w.TODAY,
      cash_account_id: id(name),
    }),
  };
}
async function bill(amount: number) {
  const e = w.expense(amount);
  await run(e);
  return e;
}

export function approvedRules() {
  describe('no cash or bank balance goes below zero (X-126)', () => {
    it('refuses every kind of money going out above the balance, and allows exactly the balance', async () => {
      const bank = await account(1_000);
      const other = await account(0);
      const box = await account(1_000, 'cash', 'JC');
      const sup = await w.supplier();
      const cust = await w.customer();
      const held = await w.payment(cust, 5_000);
      await w.run(held.statement);
      const e = await bill(5_000);
      const loan = w.key('loan');
      await w.run(
        w.add('loans', {
          id: loan,
          party_name: 'Friend',
          direction: 'given',
          created_by: id('owner'),
        }),
      );
      const person = await worker();

      await w.refused(FUNDS, w.supplierPayment(sup, 1_001, { account: bank }).statement);
      await w.refused(
        FUNDS,
        w.refund(held.id, cust, 1_001, { method: 'bank_transfer', account: bank }).statement,
      );
      await w.refused(
        FUNDS,
        ...w.expensePayment(1_001, [[e.id, 1_001]], { method: 'bank_transfer', account: bank })
          .statements,
      );
      await w.refused(FUNDS, advance(person, 'given', 1_001, box).statement);
      await w.refused(FUNDS, entry('loan_given', 1_001, bank, { loan_id: loan }).statement);
      await w.refused(FUNDS, entry('owner_withdrawal', 1_001, bank).statement);
      await w.refused(FUNDS, (await transfer(bank, other, 1_001)).statement);
      expect(await inAccount(bank)).toBe(1_000);
      expect(await inAccount(box)).toBe(1_000);

      await w.run(w.supplierPayment(sup, 1_000, { account: bank }).statement);
      await w.run(advance(person, 'given', 1_000, box).statement);
      expect(await inAccount(bank)).toBe(0);
      expect(await inAccount(box)).toBe(0);
      await w.refused(FUNDS, entry('owner_withdrawal', 1, bank).statement);
    });

    it('reserves money for a written cheque until it clears, bounces or is voided', async () => {
      const bank = await account(1_000);
      const sup = await w.supplier();
      const cheque = (amount: number) =>
        w.supplierPayment(sup, amount, { method: 'cheque', account: bank });
      const first = cheque(600);
      await w.run(first.statement);
      expect(await inAccount(bank)).toBe(1_000);
      await w.refused(FUNDS, w.supplierPayment(sup, 401, { account: bank }).statement);
      await w.refused(FUNDS, cheque(401).statement);
      await w.run(w.supplierPayment(sup, 400, { account: bank }).statement);
      // Clearing a reserved cheque always succeeds.
      await w.run(w.clearCheque('supplier_payments', first.id, 'cleared'));
      expect(await inAccount(bank)).toBe(0);

      await w.run(entry('owner_deposit', 500, bank).statement);
      const bounced = cheque(500);
      await w.run(bounced.statement);
      await w.refused(FUNDS, entry('owner_withdrawal', 1, bank).statement);
      await w.run(w.clearCheque('supplier_payments', bounced.id, 'bounced'));
      const voided = cheque(500);
      await w.run(voided.statement);
      await w.run(w.voidDoc('supplier_payments', voided.id));
      await w.run(entry('owner_withdrawal', 500, bank).statement);
    });

    it('counts expense and refund cheques as reservations too', async () => {
      const bank = await account(1_000);
      const cust = await w.customer();
      const held = await w.payment(cust, 5_000);
      await w.run(held.statement);
      const e = await bill(5_000);
      const part = (amount: number) =>
        w.expensePayment(amount, [[e.id, amount]], { method: 'cheque', account: bank });
      await w.refused(FUNDS, ...part(1_001).statements);
      const paid = part(700);
      await run(paid);
      await w.refused(
        FUNDS,
        w.refund(held.id, cust, 301, { method: 'cheque', account: bank }).statement,
      );
      const back = w.refund(held.id, cust, 300, { method: 'cheque', account: bank });
      await w.run(back.statement);
      await w.refused(FUNDS, entry('owner_withdrawal', 1, bank).statement);
      await w.run(w.clearCheque('expense_payments', paid.id, 'cleared'));
      await w.run(w.clearCheque('customer_refunds', back.id, 'cleared'));
      expect(await inAccount(bank)).toBe(0);
    });

    it('refuses to void money received once it has been spent', async () => {
      const sup = await w.supplier();
      const spend = (name: string, amount: number) =>
        w.run(entry('owner_withdrawal', amount, name).statement);

      const box = await account(0, 'cash', 'JC');
      const cust = await w.customer();
      const receipt = await w.payment(cust, 800, { account: box });
      await w.run(receipt.statement);
      await spend(box, 1);
      await w.refused(FUNDS, w.voidDoc('customer_payments', receipt.id));

      const bank = await account(1_000);
      const pay = w.supplierPayment(sup, 1_000, { account: bank });
      await w.run(pay.statement);
      const back = w.supplierRefund(sup, pay.id, 1_000, { account: bank });
      await w.run(back.statement);
      await spend(bank, 1);
      await w.refused(FUNDS, w.voidDoc('supplier_refunds', back.id));

      const deposit = entry('owner_deposit', 100, await account(0));
      const name = await account(0);
      const own = entry('owner_deposit', 100, name);
      await w.run(deposit.statement, own.statement);
      await spend(name, 1);
      await w.refused(FUNDS, w.voidDoc('money_entries', own.id));

      const from = await account(100);
      const to = await account(0);
      const moved = await transfer(from, to, 100);
      await w.run(moved.statement);
      await spend(to, 1);
      await w.refused(FUNDS, w.voidDoc('money_transfers', moved.id));

      const person = await worker();
      const wallet = await account(100, 'cash', 'JC');
      await w.run(advance(person, 'given', 100, wallet).statement);
      const repaid = advance(person, 'repaid', 100, wallet);
      await w.run(repaid.statement);
      await spend(wallet, 1);
      await w.refused(FUNDS, w.voidDoc('worker_advance_entries', repaid.id));
    });

    it('lets only one of two payments of the same money succeed', async () => {
      const bank = await account(1_000);
      const sup = await w.supplier();
      const pay = (method: string) =>
        w.run(w.supplierPayment(sup, 1_000, { method, account: bank }).statement);
      expect(await settled(pay('bank_transfer'), pay('bank_transfer'))).toBe(1);
      await w.run(entry('owner_deposit', 1_000, bank).statement);
      expect(await settled(pay('cheque'), pay('bank_transfer'))).toBe(1);
    });
  });

  describe('correcting a receipt whose money has been spent (X-126)', () => {
    const link = (table: string, replacement: string, original: string) =>
      w.q(`UPDATE ${table} SET replaces_id = ? WHERE id = ?`, original, replacement);

    async function spentReceipt(amount: number) {
      const box = await account(0, 'cash', 'JC');
      const cust = await w.customer();
      const receipt = await w.payment(cust, amount, { account: box });
      await w.run(receipt.statement);
      await w.run(entry('owner_withdrawal', amount, box).statement);
      return { box, cust, receipt };
    }

    it('enters the right receipt first, voids the wrong one and links them, in one batch', async () => {
      const { box, receipt } = await spentReceipt(800);
      const right = await w.payment(await w.customer(), 800, { account: box });
      await w.refused(FUNDS, w.voidDoc('customer_payments', receipt.id));
      await w.run(
        right.statement,
        w.voidDoc('customer_payments', receipt.id),
        link('customer_payments', right.id, receipt.id),
      );
      expect(await inAccount(box)).toBe(0);
      // Both receipts and all their rows stay: the receipt, its reversal and the replacement.
      const rows = await w.all<{ a: number }>(
        'SELECT amount_paisa AS a FROM cash_transactions WHERE customer_payment_id IN (?, ?)',
        receipt.id,
        right.id,
      );
      expect(rows.map((r) => r.a).sort()).toEqual([-800, 800, 800]);
      const kept = await w.get(
        'SELECT status, replaces_id FROM customer_payments WHERE id = ?',
        right.id,
      );
      expect(kept).toEqual({ status: 'posted', replaces_id: receipt.id });
      await w.refused('correction_link_refused', link('customer_payments', right.id, right.id));
      const again = await w.payment(await w.customer(), 1, { account: box });
      await w.run(again.statement);
      await w.refused('correction_link_refused', link('customer_payments', again.id, receipt.id));
      await w.refused('correction_link_refused', link('customer_payments', again.id, right.id));
    });

    it('moves an allocated receipt entered against the wrong customer', async () => {
      const box = await account(0, 'cash', 'JC');
      const [wrong, right] = [await w.customer(), await w.customer()];
      const tile = await w.product();
      await w.stock('JC', tile, 10_000);
      const sold = await w.sale({
        customer: right,
        lines: [{ item: tile, qty: 1_000, price: 800 }],
      });
      await run(sold);
      const receipt = await w.payment(wrong, 800, { account: box });
      await w.run(receipt.statement, entry('owner_withdrawal', 800, box).statement);
      const fixed = await w.payment(right, 800, { account: box });
      await w.run(
        fixed.statement,
        w.reverse('payment_allocations', 'customer_payment_id', receipt.id),
        w.voidDoc('customer_payments', receipt.id),
        link('customer_payments', fixed.id, receipt.id),
        w.allocate(fixed.id, sold.id, 800),
      );
      expect(await inAccount(box)).toBe(0);
    });

    it('needs the real source of spent money before an overstated receipt can be corrected', async () => {
      const { box, cust, receipt } = await spentReceipt(800);
      const actual = async () => {
        const r = await w.payment(cust, 500, { account: box });
        return [
          r.statement,
          w.voidDoc('customer_payments', receipt.id),
          link('customer_payments', r.id, receipt.id),
        ];
      };
      await w.refused(FUNDS, ...(await actual()));
      expect(
        await w.val(
          "SELECT COUNT(*) FROM customer_payments WHERE customer_id = ? AND status = 'posted'",
          cust,
        ),
      ).toBe(1);
      await w.run(entry('owner_deposit', 300, box).statement);
      await w.run(...(await actual()));
      expect(await inAccount(box)).toBe(0);
    });

    it('works the same way for other money entries and transfers', async () => {
      const bank = await account(0);
      const wrong = entry('owner_deposit', 900, bank);
      await w.run(wrong.statement, entry('owner_withdrawal', 900, bank).statement);
      const loan = w.key('loan');
      await w.run(
        w.add('loans', {
          id: loan,
          party_name: 'Friend',
          direction: 'given',
          created_by: id('owner'),
        }),
      );
      const fixed = entry('loan_returned', 900, bank, { loan_id: loan });
      await w.run(
        fixed.statement,
        w.voidDoc('money_entries', wrong.id),
        link('money_entries', fixed.id, wrong.id),
      );
      expect(await inAccount(bank)).toBe(0);

      const from = await account(200);
      const to = await account(0);
      const first = await transfer(from, to, 100);
      await w.run(first.statement, entry('owner_withdrawal', 100, to).statement);
      const second = await transfer(from, to, 100);
      await w.run(
        second.statement,
        w.voidDoc('money_transfers', first.id),
        link('money_transfers', second.id, first.id),
      );
      expect(await inAccount(from)).toBe(100);
      expect(await inAccount(to)).toBe(0);
    });

    it('cannot yet re-enter a spent supplier refund first when it used the whole amount', async () => {
      const bank = await account(1_000);
      const sup = await w.supplier();
      const pay = w.supplierPayment(sup, 1_000, { account: bank });
      await w.run(pay.statement);
      const back = w.supplierRefund(sup, pay.id, 1_000, { account: bank });
      await w.run(back.statement, entry('owner_withdrawal', 1_000, bank).statement);
      await w.refused(
        'refund_above_unused_money',
        w.supplierRefund(sup, pay.id, 1_000, { account: bank }).statement,
      );
    });
  });

  // ---- X-127 ----
  async function recipe(lines: [string, number][], output = 100_000, active = 1) {
    const tile = await w.product();
    const k = w.key('rcp');
    await w.run(
      w.add('recipes', {
        id: k,
        product_id: tile,
        version: 1,
        batch_output_milli: output,
        is_active: active,
        created_by: id('owner'),
      }),
      ...lines.map(([mat, qty]) =>
        w.add('recipe_items', {
          id: w.key('ri'),
          recipe_id: k,
          raw_material_id: mat,
          qty_per_batch_milli: qty,
        }),
      ),
    );
    return { id: k, tile };
  }
  async function stocked(qty = 10_000_000) {
    const mat = await w.material();
    await run(await w.adjustment('JC', 'opening_balance', [{ item: mat, qty, cost: 100 }]));
    return mat;
  }
  /** A batch; each usage line is [material, expected, actual]. */
  async function batch(
    r: { id: string; tile: string },
    good: number,
    damaged: number,
    usage: [string, number, number][],
  ) {
    const k = w.key('batch');
    return {
      id: k,
      statements: [
        w.add('production_batches', {
          ...who(k),
          id: k,
          ...(await w.number('production_batches', 'PRD', 'JC')),
          status: 'unsealed',
          batch_date: w.TODAY,
          product_id: r.tile,
          recipe_id: r.id,
          good_qty_milli: good,
          damaged_qty_milli: damaged,
        }),
        ...usage.map(([mat, expected, actual]) =>
          w.add('production_material_usage', {
            id: w.key('use'),
            batch_id: k,
            raw_material_id: mat,
            expected_qty_milli: expected,
            actual_qty_milli: actual,
            wasted_qty_milli: 0,
          }),
        ),
        w.post('production_batches', k),
      ],
    };
  }

  describe('production against the recipe (X-127)', () => {
    it('counts 900 good and 100 damaged tiles as 1,000 tiles of output', async () => {
      const cement = await stocked();
      const r = await recipe([[cement, 250_000]]);
      await w.refused(
        'expected_quantity_mismatch',
        ...(await batch(r, 900_000, 100_000, [[cement, 2_250_000, 2_250_000]])).statements,
      );
      await run(await batch(r, 900_000, 100_000, [[cement, 2_500_000, 2_500_000]]));
      expect((await w.balance('JC', r.tile)).qty).toBe(900_000);
      expect((await w.balance('JC', cement)).qty).toBe(7_500_000);
      await run(await batch(r, 0, 100_000, [[cement, 250_000, 250_000]]));
      expect((await w.balance('JC', r.tile)).qty).toBe(900_000);
    });

    it('rounds the expected quantity half up to a thousandth', async () => {
      const mat = await stocked();
      const half = await recipe([[mat, 1]], 2);
      await w.refused(
        'expected_quantity_mismatch',
        ...(await batch(half, 1, 0, [[mat, 0, 1]])).statements,
      );
      await run(await batch(half, 1, 0, [[mat, 1, 1]]));
      const third = await recipe([[mat, 1_000]], 3_000);
      await run(await batch(third, 1_000, 0, [[mat, 333, 333]]));
    });

    it('needs each recipe material once, allows extra materials and reports the differences', async () => {
      const [sand, dye, extra] = [await stocked(), await stocked(), await stocked()];
      const r = await recipe(
        [
          [sand, 1_000],
          [dye, 10],
        ],
        1_000,
      );
      const need: [string, number, number][] = [
        [sand, 1_000, 1_200],
        [dye, 10, 5],
      ];
      const code = 'each_recipe_material_needs_one_line';
      await w.refused(code, ...(await batch(r, 1_000, 0, [need[0]!])).statements);
      await w.refused(code, ...(await batch(r, 1_000, 0, [...need, need[0]!])).statements);
      await w.refused(
        'expected_quantity_mismatch',
        ...(await batch(r, 1_000, 0, [...need, [extra, 7, 7]])).statements,
      );
      const b = await batch(r, 1_000, 0, [...need, [extra, 0, 7]]);
      await run(b);
      const report = await w.all(
        'SELECT raw_material_id AS m, variance_qty_milli AS v FROM v_production_variance WHERE batch_id = ?',
        b.id,
      );
      expect(Object.fromEntries(report.map((x) => [x.m, x.v]))).toEqual({
        [sand]: 200,
        [dye]: -5,
        [extra]: 7,
      });
      await w.run(w.voidDoc('production_batches', b.id));
      expect(
        await w.val('SELECT COUNT(*) FROM v_production_variance WHERE batch_id = ?', b.id),
      ).toBe(0);
    });

    it('refuses a material listed twice in a recipe and an inactive recipe', async () => {
      const mat = await stocked();
      const r = await recipe([[mat, 1]]);
      await w.refused(
        'material_listed_twice_in_recipe',
        w.add('recipe_items', {
          id: w.key('ri'),
          recipe_id: r.id,
          raw_material_id: mat,
          qty_per_batch_milli: 2,
        }),
      );
      const off = await recipe([[mat, 1]], 1_000, 0);
      await w.refused(
        'recipe_not_active',
        ...(await batch(off, 1_000, 0, [[mat, 1, 1]])).statements,
      );
    });

    it('freezes a used recipe; a change is a new version', async () => {
      const mat = await stocked();
      const r = await recipe([[mat, 100]], 1_000);
      await run(await batch(r, 1_000, 0, [[mat, 100, 100]]));
      const code = 'recipe_already_used_make_a_new_version';
      await w.refused(code, w.q('UPDATE recipes SET batch_output_milli = 5 WHERE id = ?', r.id));
      await w.refused(
        code,
        w.q('UPDATE recipes SET product_id = ? WHERE id = ?', await w.product(), r.id),
      );
      await w.refused(
        code,
        w.q('UPDATE recipe_items SET qty_per_batch_milli = 1 WHERE recipe_id = ?', r.id),
      );
      await w.refused('delete_forbidden', w.q('DELETE FROM recipes WHERE id = ?', r.id));
      const next = w.key('rcp');
      await w.run(
        w.q('UPDATE recipes SET is_active = 0 WHERE id = ?', r.id),
        w.add('recipes', {
          id: next,
          product_id: r.tile,
          version: 2,
          batch_output_milli: 1_000,
          is_active: 1,
          created_by: id('owner'),
        }),
        w.add('recipe_items', {
          id: w.key('ri'),
          recipe_id: next,
          raw_material_id: mat,
          qty_per_batch_milli: 120,
        }),
      );
      await w.refused(
        'recipe_not_active',
        ...(await batch(r, 1_000, 0, [[mat, 100, 100]])).statements,
      );
      await run(await batch({ id: next, tile: r.tile }, 1_000, 0, [[mat, 120, 120]]));
      await expect(
        w.run(w.q('UPDATE recipes SET is_active = 1 WHERE id = ?', r.id)),
      ).rejects.toThrow(/UNIQUE constraint failed/);
      expect(
        await w.all(
          'SELECT version, is_active AS active, batch_output_milli AS output FROM recipes WHERE product_id = ? ORDER BY version',
          r.tile,
        ),
      ).toEqual([
        { version: 1, active: 0, output: 1_000 },
        { version: 2, active: 1, output: 1_000 },
      ]);
      expect(
        await w.all(
          'SELECT recipe_id AS recipe FROM production_batches WHERE product_id = ? ORDER BY doc_seq',
          r.tile,
        ),
      ).toEqual([{ recipe: r.id }, { recipe: next }]);
      await w.refused(
        'posted_row_is_frozen',
        w.q('UPDATE production_batches SET recipe_id = ? WHERE recipe_id = ?', next, r.id),
      );
      await w.refused(
        'recipe_already_used_make_a_new_version',
        w.add('recipe_items', {
          id: w.key('ri'),
          recipe_id: r.id,
          raw_material_id: await w.material(),
          qty_per_batch_milli: 1,
        }),
      );
    });
  });

  // ---- X-128 ----
  /** An order for tiles held at JC (and a second product at PH). */
  async function ordered(qty = 10_000) {
    const tile = await w.product();
    const kerb = await w.product();
    await w.stock('JC', tile, 1_000_000);
    await w.stock('PH', kerb, 1_000_000);
    await w.stock('PH', tile, 1_000_000);
    const cust = await w.customer();
    const order = w.key('ord');
    const lines = [w.key('ordl'), w.key('ordl')];
    await w.run(
      w.add('sales_orders', {
        id: order,
        customer_id: cust,
        order_date: w.TODAY,
        status: 'pending',
        fulfilment: 'pickup',
        discount_bps: 0,
        delivery_charge_paisa: 0,
        created_by: id('emp'),
      }),
      ...[tile, kerb].map((item, i) =>
        w.add('sales_order_items', {
          id: lines[i]!,
          sales_order_id: order,
          line_no: i + 1,
          item_id: item,
          unit_id: id('u'),
          qty_milli: qty,
          base_qty_milli: qty,
          unit_price_paisa: 10_000,
          line_discount_paisa: 0,
        }),
      ),
    );
    const line = (q: number) => ({ item: tile, qty: q, price: 10_000, orderItem: lines[0]! });
    const kerbs = (q: number) => ({
      item: kerb,
      qty: q,
      price: 10_000,
      orderItem: lines[1]!,
      loc: 'PH',
    });
    const invoice = (q: number, extra: object = {}) =>
      w.sale({ customer: cust, order, lines: [line(q)], ...extra });
    return { tile, kerb, cust, order, lines, line, kerbs, invoice };
  }

  describe('no dispatch above the order (X-128)', () => {
    it('adds up posted invoices, allows exactly the ordered quantity and no more', async () => {
      const o = await ordered();
      await run(await o.invoice(6_000));
      await w.refused('over_dispatch', ...(await o.invoice(4_001)).statements);
      await w.refused(
        'over_dispatch',
        ...(
          await w.sale({ customer: o.cust, order: o.order, lines: [o.line(2_000), o.line(2_001)] })
        ).statements,
      );
      await run(await o.invoice(4_000, { delivery: 50_000 }));
      await w.refused('over_dispatch', ...(await o.invoice(1)).statements);
    });

    it('needs an order line on every product line of an order invoice', async () => {
      const o = await ordered();
      const loose = { item: o.tile, qty: 1_000, price: 10_000 };
      await w.refused(
        'order_line_required',
        ...(await w.sale({ customer: o.cust, order: o.order, lines: [o.line(1_000), loose] }))
          .statements,
      );
      await run(await w.sale({ customer: o.cust, lines: [loose] }));
    });

    it('frees a cancelled invoice quantity, keeps returned quantity used, and follows the order', async () => {
      const o = await ordered();
      const first = await o.invoice(10_000);
      await run(first);
      await w.run(w.voidDoc('sales', first.id));
      const second = await o.invoice(10_000);
      await run(second);
      await run(
        await w.saleReturn({
          sale: second.id,
          customer: o.cust,
          lines: [{ line: second.lineIds[0]!, qty: 2_000 }],
        }),
      );
      await w.refused('over_dispatch', ...(await o.invoice(1)).statements);
      await w.run(
        w.q(
          'UPDATE sales_order_items SET qty_milli = 12000, base_qty_milli = 12000 WHERE id = ?',
          o.lines[0]!,
        ),
      );
      await run(await o.invoice(2_000));
      await w.refused(
        'below_dispatched_quantity',
        w.q(
          'UPDATE sales_order_items SET qty_milli = 11999, base_qty_milli = 11999 WHERE id = ?',
          o.lines[0]!,
        ),
      );
    });

    it('counts a corrected invoice once', async () => {
      const o = await ordered();
      const first = await o.invoice(10_000);
      await run(first);
      const fixed = async (qty: number) => {
        const n = await o.invoice(qty, { replaces: first.id });
        return { n, statements: [...n.draft, w.voidDoc('sales', first.id), n.seal] };
      };
      await w.refused('over_dispatch', ...(await fixed(10_001)).statements);
      await run(await fixed(10_000));
    });

    it('lets only one of two invoices for the same remaining quantity post', async () => {
      const o = await ordered();
      const a = await o.invoice(10_000);
      const b = await w.sale({
        customer: o.cust,
        order: o.order,
        lines: [o.line(10_000), o.kerbs(1_000)],
      });
      expect(await settled(run(a), run(b))).toBe(1);
    });
  });

  describe('replacement deliveries are controlled by the return (X-128)', () => {
    /** 10 tiles delivered and 4 returned. */
    async function returned(settlement = 'replacement') {
      const o = await ordered();
      const sold = await o.invoice(10_000);
      await run(sold);
      const r = await w.saleReturn({
        sale: sold.id,
        customer: o.cust,
        settlement,
        lines: [{ line: sold.lineIds[0]!, qty: 4_000 }],
      });
      await run(r);
      const send = (qty: number, loc = 'JC', extra: object = {}) =>
        w.sale({
          customer: o.cust,
          replacementFor: r.id,
          lines: [{ item: o.tile, qty, price: 10_000, loc }],
          ...extra,
        });
      return { ...o, sold, r, send };
    }

    it('sends up to the returned quantity, without counting against the order', async () => {
      const x = await returned();
      await run(await x.send(3_000));
      await w.refused('over_replacement', ...(await x.send(1_001)).statements);
      await run(await x.send(1_000));
      await w.refused('over_replacement', ...(await x.send(1)).statements);
      await w.refused('over_dispatch', ...(await x.invoice(1)).statements);
    });

    it('refuses another product, an order link and a return not settled by replacement', async () => {
      const x = await returned();
      await w.refused(
        'over_replacement',
        ...(
          await w.sale({
            customer: x.cust,
            replacementFor: x.r.id,
            lines: [{ item: x.kerb, qty: 1, price: 10_000, loc: 'PH' }],
          })
        ).statements,
      );
      await w.refused(
        'replacement_is_not_an_order_delivery',
        ...(
          await w.sale({
            customer: x.cust,
            order: x.order,
            replacementFor: x.r.id,
            lines: [x.kerbs(1_000)],
          })
        ).statements,
      );
      for (const settlement of ['credit', 'refund']) {
        const other = await returned(settlement);
        await w.refused('return_is_not_for_replacement', ...(await other.send(1_000)).statements);
      }
    });

    it('frees a cancelled replacement and keeps the link through a correction', async () => {
      const x = await returned();
      const first = await x.send(4_000);
      await run(first);
      await w.run(w.voidDoc('sales', first.id));
      const second = await x.send(4_000);
      await run(second);
      const correct = async (linked: boolean) => {
        const n = await x.send(4_000, 'JC', {
          replaces: second.id,
          ...(linked ? {} : { replacementFor: undefined }),
        });
        return { statements: [...n.draft, w.voidDoc('sales', second.id), n.seal] };
      };
      await w.refused('correction_must_keep_the_return_link', ...(await correct(false)).statements);
      await run(await correct(true));
      await w.refused('over_replacement', ...(await x.send(1)).statements);
    });

    it('cannot lose its return while a replacement stands', async () => {
      const x = await returned();
      const sent = await x.send(4_000);
      await run(sent);
      // The return credit went to the unpaid invoice; release it first.
      await w.run(
        w.q(
          `UPDATE payment_allocations SET status = 'reversed', reversal_reason = 'return cancelled'
            WHERE status = 'active' AND customer_payment_id IN (SELECT id FROM customer_payments WHERE sale_return_id = ?)`,
          x.r.id,
        ),
      );
      await w.refused('replacement_delivery_exists', w.voidDoc('sale_returns', x.r.id));
      await w.run(w.voidDoc('sales', sent.id));
      await w.run(w.voidDoc('sale_returns', x.r.id));
      await w.refused('replacement_return_does_not_match', ...(await x.send(4_000)).statements);
    });

    it('lets only one of two replacements for the same goods post', async () => {
      const x = await returned();
      expect(await settled(run(await x.send(4_000, 'JC')), run(await x.send(4_000, 'PH')))).toBe(1);
    });
  });
}

// ---- Owner-requested record checks: audit trail and customer balance ----
/** Unpaid dues less unused money and credit (workflows section 3). */
const owes = (cust: string) =>
  w.val(
    `SELECT COALESCE((SELECT SUM(total_paisa + return_adjustment_paisa) FROM sales WHERE customer_id = ?1 AND status = 'posted'), 0)
       - COALESCE((SELECT SUM(a.amount_paisa) FROM payment_allocations a JOIN sales s ON s.id = a.sale_id
           WHERE s.customer_id = ?1 AND s.status = 'posted' AND a.status = 'active'), 0)
       - COALESCE((SELECT SUM(unallocated_paisa) FROM customer_payments WHERE customer_id = ?1 AND status = 'posted'), 0)`,
    cust,
  );
/** Every cash row of a receipt, oldest amount first, with the row each one reverses. */
const cashRows = (payment: string) =>
  w.all<{ id: string; amount: number; reverses: string | null }>(
    `SELECT id, amount_paisa AS amount, reverses_transaction_id AS reverses
       FROM cash_transactions WHERE customer_payment_id = ? ORDER BY amount_paisa DESC`,
    payment,
  );
const record = (payment: string) =>
  w.get(
    `SELECT status, amount_paisa AS amount, doc_no IS NOT NULL AS numbered, voided_by IS NOT NULL AS voided_by,
            voided_at IS NOT NULL AS voided_at, void_reason IS NOT NULL AS reason, replaces_id AS replaces
       FROM customer_payments WHERE id = ?`,
    payment,
  );
const posted = (amount: number, replaces: string | null = null) => ({
  status: 'posted',
  amount,
  numbered: 1,
  voided_by: 0,
  voided_at: 0,
  reason: 0,
  replaces,
});
const voided = (amount: number) => ({
  status: 'void',
  amount,
  numbered: 1,
  voided_by: 1,
  voided_at: 1,
  reason: 1,
  replaces: null,
});
/** A customer with one delivery invoice from JC. */
async function invoiced(cust: string, qty: number, price: number) {
  const tile = await w.product();
  await w.stock('JC', tile, 100_000);
  const sale = await w.sale({ customer: cust, lines: [{ item: tile, qty, price }] });
  await run(sale);
  return sale;
}

export function ownerRecordChecks() {
  describe('receipt corrections and exchanges keep the records and the customer balance', () => {
    it('voids a duplicate Rs 800 receipt and leaves the good one untouched', async () => {
      const box = await account(0, 'cash', 'JC');
      const cust = await w.customer();
      const sold = await invoiced(cust, 1_000, 80_000);
      const good = await w.payment(cust, 80_000, { account: box });
      await w.run(good.statement, w.allocate(good.id, sold.id, 80_000));
      const duplicate = await w.payment(cust, 80_000, { account: box });
      await w.run(duplicate.statement);
      expect(await owes(cust)).toBe(-80_000);
      const goodRows = await cashRows(good.id);

      await w.run(w.voidDoc('customer_payments', duplicate.id));

      expect(await record(good.id)).toEqual(posted(80_000));
      expect(await record(duplicate.id)).toEqual(voided(80_000));
      expect(await cashRows(good.id)).toEqual(goodRows);
      const [entry_, reversal] = await cashRows(duplicate.id);
      expect([entry_!.amount, reversal!.amount]).toEqual([80_000, -80_000]);
      expect(reversal!.reverses).toBe(entry_!.id);
      expect(await inAccount(box)).toBe(80_000);
      expect(await w.unused('customer_payments', duplicate.id)).toBe(0);
      expect(await w.due(sold.id)).toBe(0);
      expect(await owes(cust)).toBe(0);
    });

    it('corrects Rs 800 entered when Rs 500 was received', async () => {
      const box = await account(0, 'cash', 'JC');
      const cust = await w.customer();
      const sold = await invoiced(cust, 1_000, 80_000);
      const wrong = await w.payment(cust, 80_000, { account: box });
      await w.run(wrong.statement, w.allocate(wrong.id, sold.id, 80_000));
      expect(await owes(cust)).toBe(0);
      const right = await w.payment(cust, 50_000, { account: box });

      await w.run(
        right.statement,
        w.reverse('payment_allocations', 'customer_payment_id', wrong.id),
        w.voidDoc('customer_payments', wrong.id),
        w.q('UPDATE customer_payments SET replaces_id = ? WHERE id = ?', wrong.id, right.id),
        w.allocate(right.id, sold.id, 50_000),
      );

      expect(await record(wrong.id)).toEqual(voided(80_000));
      expect(await record(right.id)).toEqual(posted(50_000, wrong.id));
      const [entry_, reversal] = await cashRows(wrong.id);
      expect([entry_!.amount, reversal!.amount]).toEqual([80_000, -80_000]);
      expect(reversal!.reverses).toBe(entry_!.id);
      expect((await cashRows(right.id)).map((r) => r.amount)).toEqual([50_000]);
      expect(await inAccount(box)).toBe(50_000);
      const allocations = await w.all(
        'SELECT amount_paisa AS amount, status FROM payment_allocations WHERE sale_id = ? ORDER BY amount_paisa DESC',
        sold.id,
      );
      expect(allocations).toEqual([
        { amount: 80_000, status: 'reversed' },
        { amount: 50_000, status: 'active' },
      ]);
      expect(await w.due(sold.id)).toBe(30_000);
      expect(await owes(cust)).toBe(30_000);
    });

    it('exchanges returned goods for a different product through a separate invoice', async () => {
      const box = await account(0, 'cash', 'JC');
      const cust = await w.customer();
      const sold = await invoiced(cust, 10_000, 10_000);
      const paid = await w.payment(cust, 100_000, { account: box });
      await w.run(paid.statement, w.allocate(paid.id, sold.id, 100_000));
      const back = await w.saleReturn({
        sale: sold.id,
        customer: cust,
        settlement: 'credit',
        lines: [{ line: sold.lineIds[0]!, qty: 4_000 }],
      });
      await run(back);
      expect(await owes(cust)).toBe(-40_000);
      const credit = await w.get<{ id: string }>(
        'SELECT id FROM customer_payments WHERE sale_return_id = ?',
        back.id,
      );
      const other = await invoiced(cust, 5_000, 10_000);
      await w.run(w.allocate(credit.id, other.id, 40_000));

      expect(await w.due(other.id)).toBe(10_000);
      expect(await owes(cust)).toBe(10_000);
      expect(await w.unused('customer_payments', credit.id)).toBe(0);
      expect(await inAccount(box)).toBe(100_000);
      expect(await record(paid.id)).toEqual(posted(100_000));
      const originals = await w.all(
        'SELECT status, total_paisa AS total FROM sales WHERE id IN (?, ?) ORDER BY total_paisa DESC',
        sold.id,
        other.id,
      );
      expect(originals).toEqual([
        { status: 'posted', total: 100_000 },
        { status: 'posted', total: 50_000 },
      ]);
      expect(
        await w.val(
          "SELECT COUNT(*) FROM sale_returns WHERE id = ? AND status = 'posted'",
          back.id,
        ),
      ).toBe(1);
    });
  });
}
