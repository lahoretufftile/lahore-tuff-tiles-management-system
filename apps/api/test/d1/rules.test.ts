/** Trigger scenarios and refusals: all migrations (0001 to 0014) applied. */
import { readdirSync, readFileSync } from 'node:fs';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { approvedRules, ownerRecordChecks } from './approved';
import { id } from './fixture';
import { createLocalD1, type LocalD1 } from './harness';
import * as w from './world';

let local: LocalD1;
beforeAll(async () => {
  local = await createLocalD1('schema/wrangler.toml');
  await local.migrate();
  await w.setUp(local.db);
}, 180_000);
afterAll(async () => local?.dispose());

const run = async (doc: { statements: Parameters<typeof w.run> }) => w.run(...doc.statements);
/** A product with stock at JC, and a customer. */
async function shop(qty = 100_000) {
  const tile = await w.product();
  await w.stock('JC', tile, qty);
  return { tile, cust: await w.customer() };
}

describe('invoices and stock', () => {
  it('posts an invoice, issues stock and keeps the balance equal to the ledger', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 10_000, price: 10_000 }] });
    await run(s);
    expect((await w.balance('JC', tile)).qty).toBe(90_000);
    const sum = await w.val(
      'SELECT SUM(quantity_milli) FROM stock_movements WHERE item_id = ? AND location_id = ?',
      tile,
      id('JC'),
    );
    expect(sum).toBe(90_000);
  });

  it('numbers a two-unit invoice at HO and refuses a wrong number location', async () => {
    const { tile, cust } = await shop();
    const other = await w.product();
    await w.stock('PH', other, 5_000);
    const lines = [
      { item: tile, qty: 1_000, price: 100 },
      { item: other, qty: 1_000, price: 100, loc: 'PH' },
    ];
    await w.refused(
      'wrong_number_location',
      ...(await w.sale({ customer: cust, lines, location: 'JC' })).statements,
    );
    const s = await w.sale({ customer: cust, lines });
    await run(s);
    const row = await w.get<{ doc_no: string }>('SELECT doc_no FROM sales WHERE id = ?', s.id);
    expect(row.doc_no.startsWith('HO-INV-')).toBe(true);
  });

  it('keeps unit sequences separate, starts each year at 1 and allows three days back', async () => {
    const { tile, cust } = await shop();
    const lines = [{ item: tile, qty: 1_000, price: 100 }];
    await run(await w.sale({ customer: cust, lines, date: w.daysAgo(3) }));
    await w.refused(
      'date_outside_three_days',
      ...(await w.sale({ customer: cust, lines, date: w.daysAgo(4) })).statements,
    );
    await w.refused(
      'date_outside_three_days',
      ...(await w.sale({ customer: cust, lines, date: w.daysAgo(-1) })).statements,
    );
    await w.refused(
      'number_out_of_order',
      ...(await w.sale({ customer: cust, lines, header: { doc_seq: 999_999 } })).statements,
    );
    await w.refused(
      'number_year_differs_from_date',
      ...(await w.sale({ customer: cust, lines, header: { sale_date: `${w.YEAR - 1}-12-31` } }))
        .statements,
    );
    await w.refused(
      'number_wrong_location_code',
      ...(await w.sale({ customer: cust, lines, header: { doc_no: 'JC-INV-1' } })).statements,
    );
    // another year has its own sequence
    const first = await w.val(
      'SELECT COALESCE(MAX(doc_seq), 0) FROM sales WHERE location_id = ? AND doc_year = ?',
      id('JC'),
      w.YEAR + 1,
    );
    expect(first).toBe(0);
    await w.refused(
      'location_code_in_use',
      w.q("UPDATE locations SET code = 'XX' WHERE code = 'JC'"),
    );
  });

  it('refuses wrong totals, shares, conversions and locations', async () => {
    const { tile, cust } = await shop();
    const lines = [
      { item: tile, qty: 1_000, price: 10_000 },
      { item: tile, qty: 2_000, price: 10_000 },
    ];
    const bad = async (code: string, extra: Partial<Parameters<typeof w.sale>[0]>) =>
      w.refused(code, ...(await w.sale({ customer: cust, lines, ...extra })).statements);
    await bad('total_mismatch', { header: { subtotal_paisa: 40_000, total_paisa: 40_000 } });
    await bad('quantity_conversion_mismatch', { line: { base_qty_milli: 500 } });
    await bad('supplying_location_cannot_hold_stock', {
      lines: [{ item: tile, qty: 1_000, price: 100, loc: 'HO' }],
    });
    await bad('delivery_needs_lines', { lines: [], location: 'JC' });
    const s = await w.sale({ customer: cust, lines, invoiceDiscount: 100 });
    await w.refused(
      'discount_share_mismatch',
      ...s.draft,
      w.q(
        'UPDATE sale_items SET invoice_discount_share_paisa = 100 - invoice_discount_share_paisa, net_paisa = gross_paisa - line_discount_paisa - (100 - invoice_discount_share_paisa) WHERE sale_id = ?',
        s.id,
      ),
      s.seal,
    );
    await run(await w.sale({ customer: cust, lines, invoiceDiscount: 100 }));
  });

  it('refuses over-dispatch of stock, and only one of two dispatches of the last stock succeeds', async () => {
    const { tile, cust } = await shop(5_000);
    const other = await w.product();
    await w.stock('PH', other, 5_000);
    const a = await w.sale({ customer: cust, lines: [{ item: tile, qty: 5_000, price: 100 }] });
    const b = await w.sale({
      customer: cust,
      lines: [
        { item: tile, qty: 5_000, price: 100 },
        { item: other, qty: 1_000, price: 100, loc: 'PH' },
      ],
    });
    const results = await Promise.allSettled([run(a), run(b)]);
    expect(results.filter((r) => r.status === 'fulfilled')).toHaveLength(1);
    expect((await w.balance('JC', tile)).qty).toBe(0);
  });

  it('accepts one of two identical submissions', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 1_000, price: 100 }] });
    const results = await Promise.allSettled([run(s), run(s)]);
    expect(results.filter((r) => r.status === 'fulfilled')).toHaveLength(1);
    expect((await w.balance('JC', tile)).qty).toBe(99_000);
  });
});

describe('posted records', () => {
  it('refuses edits and deletes of posted documents, lines, ledgers and logs', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 1_000, price: 100 }] });
    await run(s);
    await w.refused(
      'posted_row_is_frozen',
      w.q('UPDATE sales SET total_paisa = 0, subtotal_paisa = 0 WHERE id = ?', s.id),
    );
    await w.refused(
      'posted_row_is_frozen',
      w.q('UPDATE sale_items SET unit_price_paisa = 1 WHERE sale_id = ?', s.id),
    );
    await w.refused('delete_forbidden', w.q('DELETE FROM sale_items WHERE sale_id = ?', s.id));
    await w.refused('delete_forbidden', w.q('DELETE FROM sales WHERE id = ?', s.id));
    await w.refused(
      'append_only',
      w.q('UPDATE stock_movements SET quantity_milli = -1 WHERE item_id = ?', tile),
    );
    await w.refused('delete_forbidden', w.q('DELETE FROM stock_movements WHERE item_id = ?', tile));
    await w.refused(
      'balance_is_maintained',
      w.q('UPDATE stock_balances SET quantity_milli = 5 WHERE item_id = ?', tile),
    );
    await w.refused(
      'invalid_status_change',
      w.q("UPDATE sales SET status = 'unsealed' WHERE id = ?", s.id),
    );
    await w
      .add('audit_log', {
        id: w.key('aud'),
        occurred_at: w.NOW,
        action: 'create',
        entity_type: 'sales',
        entity_id: s.id,
        summary: 'test',
      })
      .run();
    await w.refused('append_only', w.q("UPDATE audit_log SET action = 'x'"));
    await w.refused('delete_forbidden', w.q('DELETE FROM audit_log'));
    await w
      .q(
        'UPDATE sales SET delivered_confirmed_at = ?, delivered_confirmed_by = ? WHERE id = ?',
        w.NOW,
        id('emp'),
        s.id,
      )
      .run();
    await w.refused(
      'set_only_once',
      w.q('UPDATE sales SET delivered_confirmed_by = ? WHERE id = ?', id('owner'), s.id),
    );
  });

  it('requires the posting sequence, the session employee and a fresh approval', async () => {
    const { tile, cust } = await shop();
    await w.refused(
      'wrong_initial_status',
      ...(
        await w.sale({
          customer: cust,
          lines: [{ item: tile, qty: 1, price: 1 }],
          header: { status: 'posted' },
        })
      ).draft,
    );
    await w.refused(
      'employee_not_selected',
      ...(
        await w.sale({
          customer: cust,
          lines: [{ item: tile, qty: 1, price: 1 }],
          header: { created_by: id('owner') },
        })
      ).draft,
    );
    await w.refused(
      'owner_session_must_be_owner',
      w.add('sessions', {
        id: w.key('s'),
        account_id: id('boss'),
        employee_id: id('emp'),
        token_hash: 'x',
        created_at: w.NOW,
        expires_at: w.NOW,
      }),
    );
    await w.refused(
      'session_identity_is_fixed',
      w.q('UPDATE sessions SET employee_id = ? WHERE id = ?', id('owner'), id('ses')),
    );
    const first = await w.adjustment('JC', 'found', [{ item: tile, qty: 1_000 }]);
    await run(first);
    const used = (
      await w.get<{ a: string }>(
        'SELECT approval_id AS a FROM stock_adjustments WHERE id = ?',
        first.id,
      )
    ).a;
    await w.refused(
      'approval_already_used_or_for_another_record',
      ...(await w.adjustment('JC', 'found', [{ item: tile, qty: 1_000 }], { approval: used }))
        .statements,
    );
    await w.refused(
      'approval_is_fixed',
      w.q('UPDATE pin_approvals SET consumed_at = NULL WHERE id = ?', used),
    );
  });
});

describe('payments, refunds and paisa (X-122 to X-124)', () => {
  it('handles Rs 100.50 as a payment, a refund and an expense without rounding', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 1_000, price: 30_000 }] });
    await run(s);
    const p = await w.payment(cust, 10_050);
    await w.run(p.statement, w.allocate(p.id, s.id, 10_000));
    expect(await w.due(s.id)).toBe(20_000);
    expect(await w.unused('customer_payments', p.id)).toBe(50);
    await w.refused('refund_above_unused_money', w.refund(p.id, cust, 51).statement);
    await w.refused('over_allocation_of_payment', w.allocate(p.id, s.id, 51));
    await w.run(w.reverse('payment_allocations', 'customer_payment_id', p.id));
    const f = w.refund(p.id, cust, 10_050);
    await w.run(f.statement);
    expect(await w.unused('customer_payments', p.id)).toBe(0);
    expect(await w.cash('customer_payment_id', p.id)).toBe(10_050);
    expect(await w.cash('customer_refund_id', f.id)).toBe(-10_050);

    const e = w.expense(10_050);
    await run(e);
    const ep = w.expensePayment(10_050, [[e.id, 10_050]]);
    await run(ep);
    expect(await w.cash('expense_payment_id', ep.id)).toBe(-10_050);
  });

  it('refuses allocations above the payment or the invoice', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 1_000, price: 10_000 }] });
    await run(s);
    const p = await w.payment(cust, 30_000);
    await w.run(p.statement);
    await w.refused('over_allocation_of_invoice', w.allocate(p.id, s.id, 10_001));
    await w.run(w.allocate(p.id, s.id, 10_000));
    await w.refused(
      'cached_value_is_maintained',
      w.q('UPDATE customer_payments SET unallocated_paisa = 30000 WHERE id = ?', p.id),
    );
    await w.refused(
      'allocation_can_only_be_reversed',
      w.q('UPDATE payment_allocations SET amount_paisa = 1 WHERE customer_payment_id = ?', p.id),
    );
    await w.refused('reverse_allocations_first', w.voidDoc('customer_payments', p.id));
    await w.run(
      w.reverse('payment_allocations', 'customer_payment_id', p.id),
      w.voidDoc('customer_payments', p.id),
    );
    expect(await w.cash('customer_payment_id', p.id)).toBe(0);
    expect(await w.unused('customer_payments', p.id)).toBe(0);
    await w.refused('payment_and_invoice_do_not_match', w.allocate(p.id, s.id, 1));
  });

  it('enforces cash and bank account rules', async () => {
    const cust = await w.customer();
    const sup = await w.supplier();
    const wrong = 'account_type_does_not_match_method';
    const held = await w.payment(cust, 100);
    await w.run(held.statement);
    await w.refused(wrong, w.refund(held.id, cust, 1, { account: 'bank' }).statement);
    await w.refused(
      wrong,
      (await w.payment(cust, 100, { method: 'bank_transfer', account: 'cash-JC' })).statement,
    );
    await w.refused(
      'cash_box_of_another_location',
      (await w.payment(cust, 100, { account: 'cash-PH' })).statement,
    );
    await w.refused(
      wrong,
      w.supplierPayment(sup, 100, { method: 'cash', account: 'bank' }).statement,
    );
    await w.refused(wrong, w.supplierPayment(sup, 100, { account: 'cash-HO' }).statement);

    await w.refused(
      'supplier_payment_needs_head_office_account',
      w.supplierPayment(sup, 100, { method: 'cash', account: 'cash-JC' }).statement,
    );
    await expect(
      w.run(w.supplierPayment(sup, 100, { method: 'cash', account: null }).statement),
    ).rejects.toThrow();
    const opening = w.supplierPayment(sup, 100, { method: 'opening_advance' });
    await w.run(opening.statement);
    expect(await w.cash('supplier_payment_id', opening.id)).toBe(0);
    await w.refused(
      'bank_account_only_at_head_office',
      w.add('cash_accounts', {
        id: w.key('ca'),
        location_id: id('JC'),
        name: 'JC bank',
        account_type: 'bank',
        is_active: 1,
      }),
    );
    await w.refused(
      'cash_account_identity_is_fixed',
      w.q('UPDATE cash_accounts SET location_id = ? WHERE id = ?', id('PH'), id('cash-JC')),
    );
    expect(await w.val("SELECT COUNT(*) FROM cash_accounts WHERE account_type = 'cash'")).toBe(4);
  });

  it('keeps large amounts exact and refuses products that would overflow', async () => {
    const cust = await w.customer();
    const big = 900_000_000_000_001; // about Rs 9 trillion and 1 paisa
    const p = await w.payment(cust, big, { method: 'bank_transfer' });
    await w.run(p.statement);
    const f = w.refund(p.id, cust, 1, { method: 'bank_transfer' });
    await w.run(f.statement);
    expect(await w.unused('customer_payments', p.id)).toBe(big - 1);
    expect(await w.cash('customer_payment_id', p.id)).toBe(big);
    const e = w.expense(big);
    await run(e);
    await run(w.expensePayment(big, [[e.id, big]], { method: 'bank_transfer' }));

    const tile = await w.product();
    await w.stock('JC', tile, 4_000_000_000);
    const huge = await w.sale({
      customer: cust,
      lines: [{ item: tile, qty: 1_000, price: 100 }],
      line: {
        entered_qty_milli: 3_000_000_000,
        base_qty_milli: 3_000_000_000,
        unit_price_paisa: 4_000_000_000,
      },
    });
    await expect(run(huge)).rejects.toThrow();
    expect((await w.balance('JC', tile)).qty).toBe(4_000_000_000);
  });

  it('applies an order advance to the delivery and protects the order', async () => {
    const { tile, cust } = await shop();
    const order = w.key('ord');
    const line = w.key('ordl');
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
      w.add('sales_order_items', {
        id: line,
        sales_order_id: order,
        line_no: 1,
        item_id: tile,
        unit_id: id('u'),
        qty_milli: 10_000,
        base_qty_milli: 10_000,
        unit_price_paisa: 10_000,
        line_discount_paisa: 0,
      }),
    );
    const p = await w.payment(cust, 30_000, { order });
    await w.run(p.statement);
    const orderLine = [{ item: tile, qty: 2_000, price: 10_000, orderItem: line }];
    await w.refused(
      'order_price_differs',
      ...(await w.sale({ customer: cust, order, lines: [{ ...orderLine[0]!, price: 9_000 }] }))
        .statements,
    );
    await w.refused(
      'order_does_not_match',
      ...(await w.sale({ customer: await w.customer(), order, lines: orderLine })).statements,
    );
    const s = await w.sale({ customer: cust, order, lines: orderLine });
    await run(s);
    expect(await w.due(s.id)).toBe(0);
    expect(await w.unused('customer_payments', p.id)).toBe(10_000);
    await w.refused(
      'below_dispatched_quantity',
      w.q(
        'UPDATE sales_order_items SET qty_milli = 1000, base_qty_milli = 1000 WHERE id = ?',
        line,
      ),
    );
  });

  it('writes a cheque refund to the bank only when cleared and restores credit on a bounce', async () => {
    const cust = await w.customer();
    const p = await w.payment(cust, 20_000);
    await w.run(p.statement);
    const bounced = w.refund(p.id, cust, 20_000, { method: 'cheque' });
    await w.run(bounced.statement);
    expect(await w.unused('customer_payments', p.id)).toBe(0);
    expect(await w.cash('customer_refund_id', bounced.id)).toBe(0);
    await w.run(w.clearCheque('customer_refunds', bounced.id, 'bounced'));
    expect(await w.unused('customer_payments', p.id)).toBe(20_000);
    const cleared = w.refund(p.id, cust, 20_000, { method: 'cheque' });
    await w.run(cleared.statement);
    await w.run(w.clearCheque('customer_refunds', cleared.id, 'cleared'));
    expect(await w.cash('customer_refund_id', cleared.id)).toBe(-20_000);
    await w.refused(
      'invalid_cheque_change',
      w.clearCheque('customer_refunds', cleared.id, 'bounced'),
    );
  });
});

describe('returns and corrections', () => {
  it('splits return credit 33, 34, 33 rupees over three single returns', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({
      customer: cust,
      lines: [{ item: tile, qty: 3_000, price: 10_000, discount: 20_000 }],
    });
    await run(s);
    const credits = [];
    for (let i = 0; i < 3; i++) {
      const r = await w.saleReturn({
        sale: s.id,
        customer: cust,
        lines: [{ line: s.lineIds[0]!, qty: 1_000 }],
      });
      await run(r);
      credits.push(r.total);
    }
    expect(credits).toEqual([3_300, 3_400, 3_300]);
    expect(await w.due(s.id)).toBe(0);
    await w.refused(
      'over_return',
      ...(
        await w.saleReturn({
          sale: s.id,
          customer: cust,
          lines: [{ line: s.lineIds[0]!, qty: 1, credit: 0 }],
        })
      ).statements,
    );
  });

  it('corrects a paid, returned and refunded invoice to the new price', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 10_000, price: 10_000 }] });
    await run(s);
    const p = await w.payment(cust, 100_000);
    await w.run(p.statement, w.allocate(p.id, s.id, 100_000));
    const r = await w.saleReturn({
      sale: s.id,
      customer: cust,
      lines: [{ line: s.lineIds[0]!, qty: 2_000 }],
    });
    await run(r);
    const credit = await w.get<{ id: string }>(
      'SELECT id FROM customer_payments WHERE sale_return_id = ?',
      r.id,
    );
    const f = w.refund(credit.id, cust, 20_000);
    await w.run(f.statement);
    await w.refused(
      'invoice_has_return_and_no_replacement',
      w.reverse('payment_allocations', 'sale_id', s.id),
      w.voidDoc('sales', s.id),
    );

    const lines = [{ item: tile, qty: 10_000, price: 9_000, replaces: s.lineIds[0]! }];
    const draft = async (extra: object = {}) =>
      w.sale({ customer: cust, replaces: s.id, adjustment: 2_000, lines, ...extra });
    const correct = (n: Awaited<ReturnType<typeof draft>>) => [
      ...n.draft,
      w.reverse('payment_allocations', 'sale_id', s.id),
      w.voidDoc('sales', s.id),
      n.seal,
    ];
    await w.refused(
      'returned_line_not_carried',
      ...correct(await draft({ adjustment: 0, lines: [{ item: tile, qty: 1_000, price: 9_000 }] })),
    );
    await w.refused(
      'customer_cannot_change_after_return',
      ...correct(await draft({ customer: await w.customer() })),
    );
    await w.refused('return_adjustment_mismatch', ...correct(await draft({ adjustment: 0 })));
    await w.refused(
      'owner_only',
      w.reverse('payment_allocations', 'sale_id', s.id),
      w.voidDoc('sales', s.id, 'emp'),
    );
    await w.refused('replaced_record_not_void', ...(await draft()).statements);

    const n = await draft();
    await w.run(...correct(n));
    expect(
      await w.val('SELECT total_paisa + return_adjustment_paisa FROM sales WHERE id = ?', n.id),
    ).toBe(92_000);
    await w.run(w.allocate(p.id, n.id, 92_000));
    expect(await w.due(n.id)).toBe(0);
    // Rs 1,000 paid and Rs 200 refunded against goods worth Rs 720 kept: Rs 80 credit remains.
    expect(await w.unused('customer_payments', p.id)).toBe(8_000);
    await w.refused('void_refunds_first', w.voidDoc('sale_returns', r.id));
  });

  it('voids a return only when nothing depends on its credit, and reverses stock', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 4_000, price: 10_000 }] });
    await run(s);
    const r = await w.saleReturn({
      sale: s.id,
      customer: cust,
      lines: [{ line: s.lineIds[0]!, qty: 1_000 }],
    });
    await run(r);
    expect((await w.balance('JC', tile)).qty).toBe(97_000);
    expect(await w.due(s.id)).toBe(30_000);
    await w.refused('reverse_allocations_first', w.voidDoc('sale_returns', r.id));
    await w.run(w.reverse('payment_allocations', 'sale_id', s.id), w.voidDoc('sale_returns', r.id));
    expect((await w.balance('JC', tile)).qty).toBe(96_000);
    expect(await w.due(s.id)).toBe(40_000);
    await w.run(w.voidDoc('sales', s.id));
    expect((await w.balance('JC', tile)).qty).toBe(100_000);
    await w.refused(
      'posted_row_is_frozen',
      w.q("UPDATE sales SET void_reason = 'x' WHERE id = ?", s.id),
    );
  });

  it('refuses returns against another customer, and damaged goods do not restock', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 4_000, price: 10_000 }] });
    await run(s);
    const lines = [{ line: s.lineIds[0]!, qty: 1_000 }];
    await w.refused(
      'return_does_not_match_invoice',
      ...(await w.saleReturn({ sale: s.id, customer: await w.customer(), lines })).statements,
    );
    await w.refused(
      'return_credit_mismatch',
      ...(
        await w.saleReturn({ sale: s.id, customer: cust, lines: [{ ...lines[0]!, credit: 9_900 }] })
      ).statements,
    );
    await run(
      await w.saleReturn({
        sale: s.id,
        customer: cust,
        lines: [{ ...lines[0]!, condition: 'damaged' }],
      }),
    );
    expect((await w.balance('JC', tile)).qty).toBe(96_000);
  });
});

describe('purchasing', () => {
  /** Buy 100 at Rs 1,000, pay Rs 50,000 in advance, receive 40. */
  async function bought() {
    const sup = await w.supplier();
    const mat = await w.material();
    const pu = w.purchase(sup, [{ item: mat, qty: 100_000, price: 100_000 }]);
    await run(pu);
    const pay = w.supplierPayment(sup, 5_000_000);
    await w.run(pay.statement);
    const rc = w.receipt(pu.id, [
      { allocation: pu.allocationIds[0]!, qty: 40_000, value: 4_000_000 },
    ]);
    await run(rc);
    return { sup, mat, pu, pay, rc };
  }

  it('values receipts in proportion and refuses over-receipt and over-allocation', async () => {
    const { sup, mat, pu } = await bought();
    expect(await w.balance('JC', mat)).toEqual({ qty: 40_000, value: 4_000_000 });
    const a = pu.allocationIds[0]!;
    await w.refused(
      'over_receipt',
      ...w.receipt(pu.id, [{ allocation: a, qty: 60_001, value: 6_000_100 }]).statements,
    );
    await w.refused(
      'receipt_value_mismatch',
      ...w.receipt(pu.id, [{ allocation: a, qty: 1_000, value: 99_999 }]).statements,
    );
    await w.refused(
      'allocation_of_another_purchase_or_unit',
      ...w.receipt(pu.id, [{ allocation: a, qty: 1_000, value: 100_000 }], 'PH').statements,
    );
    await w.refused(
      'over_allocation_of_purchase_line',
      w.allocation(w.key('x'), pu.lineIds[0]!, 'PH', 1),
    );
    await w.refused(
      'allocation_has_receipts',
      w.q(
        "UPDATE purchase_allocations SET status = 'reversed', reversed_by = ?, reversal_reason = 'x' WHERE id = ?",
        id('emp'),
        a,
      ),
    );
    await w.refused('void_receipts_first', w.voidDoc('purchases', pu.id));
    const bad = w.purchase(sup, [
      { item: mat, qty: 1_000, price: 100, total: 101 },
      { item: mat, qty: 1_000, price: 100, total: 99 },
    ]);
    await w.refused('line_total_above_quantity_times_price', ...bad.statements);
  });

  it('refunds only money above what the received goods cost (X-119, X-121)', async () => {
    const sup = await w.supplier();
    const mat = await w.material();
    const pu = w.purchase(sup, [{ item: mat, qty: 50_000, price: 100_000 }]);
    await run(pu);
    await run(
      w.receipt(pu.id, [{ allocation: pu.allocationIds[0]!, qty: 40_000, value: 4_000_000 }]),
    );
    const first = w.supplierPayment(sup, 3_000_000);
    const second = w.supplierPayment(sup, 2_000_000);
    await w.run(first.statement, w.supplierAllocate(first.id, pu.id, 3_000_000));
    await w.run(second.statement, w.supplierAllocate(second.id, pu.id, 2_000_000));
    const release = (pay: string) =>
      w.reverse('supplier_payment_allocations', 'supplier_payment_id', pay, 'supplier_refund');
    // Owed 40,000 against 50,000 allocated: release by reversing and re-entering the smaller amount.
    await w.run(release(first.id), w.supplierAllocate(first.id, pu.id, 2_000_000));
    await w.refused(
      'released_money_needs_its_purchase',
      w.supplierRefund(sup, first.id, 1_000_000).statement,
    );
    const f = w.supplierRefund(sup, first.id, 1_000_000, { purchase: pu.id });
    await w.run(f.statement);
    expect(await w.cash('supplier_refund_id', f.id)).toBe(1_000_000);
    expect(await w.unused('supplier_payments', first.id)).toBe(0);
    // Nothing above the received value is left: a further refund is refused.
    await w.refused(
      'refund_would_uncover_received_goods',
      release(second.id),
      w.supplierRefund(sup, second.id, 1, { purchase: pu.id }).statement,
    );
    await w.run(w.voidDoc('supplier_refunds', f.id));
    expect(await w.cash('supplier_refund_id', f.id)).toBe(0);
    expect(await w.unused('supplier_payments', first.id)).toBe(1_000_000);
  });

  it('refunds an advance with no purchase up to the unused amount', async () => {
    const sup = await w.supplier();
    const pay = w.supplierPayment(sup, 5_000_000);
    await w.run(pay.statement);
    await w.run(w.supplierRefund(sup, pay.id, 2_000_000).statement);
    await w.refused(
      'refund_above_unused_money',
      w.supplierRefund(sup, pay.id, 3_000_001).statement,
    );
    expect(await w.unused('supplier_payments', pay.id)).toBe(3_000_000);
  });

  it('reverses allocations when a supplier cheque bounces and writes no bank row', async () => {
    const sup = await w.supplier();
    const pu = w.purchase(sup, [{ qty: 1_000, price: 10_050 }]);
    await run(pu);
    const pay = w.supplierPayment(sup, 10_050, { method: 'cheque' });
    await w.run(pay.statement, w.supplierAllocate(pay.id, pu.id, 10_050));
    await w.refused('cheque_not_cleared', w.supplierRefund(sup, pay.id, 1).statement);
    await w.run(w.clearCheque('supplier_payments', pay.id, 'bounced'));
    expect(
      await w.val(
        "SELECT COUNT(*) FROM supplier_payment_allocations WHERE supplier_payment_id = ? AND status = 'active'",
        pay.id,
      ),
    ).toBe(0);
    expect(await w.unused('supplier_payments', pay.id)).toBe(0);
    expect(await w.cash('supplier_payment_id', pay.id)).toBe(0);
  });

  it('returns goods at average cost, receives replacements and limits credits', async () => {
    const { sup, mat, pu, rc } = await bought();
    const item = rc.lineIds[0]!;
    await w.refused(
      'over_return_to_supplier',
      ...w.creditNote(sup, pu.id, 'return', 100, [{ receiptItem: item, qty: 40_001 }]).statements,
    );
    await w.refused(
      'credit_above_received_value',
      ...w.creditNote(sup, pu.id, 'return', 4_000_001, [{ receiptItem: item, qty: 1_000 }])
        .statements,
    );
    await w.refused(
      'price_reduction_has_return_lines',
      ...w.creditNote(
        sup,
        pu.id,
        'price_reduction',
        100,
        [{ receiptItem: item, qty: 1_000 }],
        pu.lineIds[0]!,
      ).statements,
    );
    const note = w.creditNote(sup, pu.id, 'replacement', 0, [{ receiptItem: item, qty: 10_000 }]);
    await run(note);
    expect(await w.balance('JC', mat)).toEqual({ qty: 30_000, value: 3_000_000 });
    await w.refused('void_the_return_note_first', w.voidDoc('purchase_receipts', rc.id));
    const rep = w.receipt(pu.id, [
      {
        allocation: pu.allocationIds[0]!,
        qty: 10_000,
        value: 1_000_000,
        replaces: note.lineIds[0]!,
      },
    ]);
    await run(rep);
    expect(await w.balance('JC', mat)).toEqual({ qty: 40_000, value: 4_000_000 });
    await w.refused(
      'void_the_replacement_receipt_first',
      w.voidDoc('supplier_credit_notes', note.id),
    );
    await run({
      statements: [
        w.voidDoc('purchase_receipts', rep.id),
        w.voidDoc('supplier_credit_notes', note.id),
        w.voidDoc('purchase_receipts', rc.id),
      ],
    });
    expect(await w.balance('JC', mat)).toEqual({ qty: 0, value: 0 });
  });
});

describe('production and adjustments', () => {
  it('consumes materials at average cost, records wastage and reverses on void', async () => {
    const tile = await w.product();
    const mat = await w.material();
    await w.refused(
      'unit_cost_required',
      ...(await w.adjustment('JC', 'found', [{ item: mat, qty: 1_000 }])).statements,
    );
    await run(
      await w.adjustment('JC', 'opening_balance', [{ item: mat, qty: 3_000, cost: 1_000 }]),
    );
    const recipe = w.key('rcp');
    await w.run(
      w.add('recipes', {
        id: recipe,
        product_id: tile,
        version: 1,
        batch_output_milli: 1_000,
        is_active: 1,
        created_by: id('owner'),
      }),
    );
    await w.run(
      w.add('recipe_items', {
        id: w.key('ri'),
        recipe_id: recipe,
        raw_material_id: mat,
        qty_per_batch_milli: 400,
      }),
    );
    const batch = async (loc: string, actual: number, wasted: number) => {
      const b = w.key('batch');
      return {
        id: b,
        statements: [
          w.add('production_batches', {
            id: b,
            ...(await w.number('production_batches', 'PRD', loc)),
            batch_date: w.TODAY,
            product_id: tile,
            recipe_id: recipe,
            good_qty_milli: 5_000,
            damaged_qty_milli: 0,
            status: 'unsealed',
            idempotency_key: b,
            created_by: id('emp'),
            session_id: id('ses'),
          }),
          w.add('production_material_usage', {
            id: w.key('use'),
            batch_id: b,
            raw_material_id: mat,
            expected_qty_milli: 2_000,
            actual_qty_milli: actual,
            wasted_qty_milli: wasted,
          }),
          w.post('production_batches', b),
        ],
      };
    };
    await w.refused('not_enough_stock', ...(await batch('JC', 3_001, 0)).statements);
    const b = await batch('JC', 2_000, 500);
    await run(b);
    expect(await w.balance('JC', mat)).toEqual({ qty: 1_000, value: 1_000 });
    expect((await w.balance('JC', tile)).qty).toBe(5_000);
    await w.refused(
      'recipe_already_used_make_a_new_version',
      w.add('recipe_items', {
        id: w.key('ri'),
        recipe_id: recipe,
        raw_material_id: await w.material(),
        qty_per_batch_milli: 1,
      }),
    );
    await w.run(w.voidDoc('production_batches', b.id));
    expect(await w.balance('JC', mat)).toEqual({ qty: 3_000, value: 3_000 });
    expect((await w.balance('JC', tile)).qty).toBe(0);
  });

  it('splits average value across repeated lines and takes the whole value with the last unit', async () => {
    const mat = await w.material();
    await run(await w.adjustment('PL', 'opening_balance', [{ item: mat, qty: 3_000, cost: 100 }]));
    await run(
      await w.adjustment('PL', 'count_correction', [
        { item: mat, qty: -1_000 },
        { item: mat, qty: -1_000 },
      ]),
    );
    const left = await w.balance('PL', mat);
    expect(left.qty).toBe(1_000);
    await run(await w.adjustment('PL', 'damage', [{ item: mat, qty: -1_000 }]));
    expect(await w.balance('PL', mat)).toEqual({ qty: 0, value: 0 });
  });

  it('freezes item units after a movement and refuses wrong item kinds', async () => {
    const tile = await w.product();
    await w.stock('JC', tile, 1_000);
    await w.refused(
      'item_already_moved',
      w.q('UPDATE items SET base_unit_id = ? WHERE id = ?', id('box'), tile),
    );
    await w.refused('wrong_item_type', w.add('raw_materials', { item_id: tile }));
    const mat = await w.material();
    await w.refused(
      'conversions_are_for_products',
      w.add('item_unit_conversions', {
        id: w.key('c'),
        item_id: mat,
        unit_id: id('box'),
        factor_num: 2,
        factor_den: 1,
      }),
    );
    const line = await w.get<{ id: string }>('SELECT id FROM stock_adjustment_items LIMIT 1');
    await w.refused(
      'movement_does_not_match_source',
      w.add('stock_movements', {
        id: w.key('m'),
        location_id: id('JC'),
        item_id: tile,
        movement_type: 'adjustment_in',
        quantity_milli: 1,
        movement_date: w.TODAY,
        stock_adjustment_item_id: line.id,
        created_at: w.NOW,
      }),
    );
  });
});

describe('expenses, advances and money', () => {
  it('checks splits, payments and worker advances', async () => {
    await w.refused(
      'splits_do_not_add_up',
      ...w.expense(100, [
        ['JC', 60],
        ['PH', 39],
      ]).statements,
    );
    const e = w.expense(10_000, [
      ['JC', 6_000],
      ['PH', 4_000],
    ]);
    await run(e);
    await w.refused(
      'allocations_do_not_add_up',
      ...w.expensePayment(5_000, [[e.id, 4_000]]).statements,
    );
    await w.refused(
      'over_allocation_of_payment',
      ...w.expensePayment(5_000, [[e.id, 6_000]]).statements,
    );
    await w.refused(
      'over_payment_of_expense',
      ...w.expensePayment(10_001, [[e.id, 10_001]]).statements,
    );
    const ep = w.expensePayment(6_000, [[e.id, 6_000]]);
    await run(ep);
    await w.refused('reverse_allocations_first', w.voidDoc('expenses', e.id));

    const worker = w.key('wrk');
    await w.run(w.add('workers', { id: worker, name: 'Worker', is_active: 1 }));
    const entry = (type: string, amount: number, extra: object = {}) => {
      const k = w.key('wa');
      return {
        id: k,
        statement: w.add('worker_advance_entries', {
          id: k,
          worker_id: worker,
          entry_type: type,
          amount_paisa: amount,
          entry_date: w.TODAY,
          cash_account_id: type === 'given' || type === 'repaid' ? id('cash-JC') : null,
          status: 'posted',
          idempotency_key: k,
          created_by: id('emp'),
          session_id: id('ses'),
          ...extra,
        }),
      };
    };
    const given = entry('given', 3_000);
    await w.run(given.statement);
    await w.refused('above_advance_balance', entry('repaid', 3_001).statement);
    const small = w.expense(500);
    await run(small);
    await w.refused(
      'over_payment_of_expense',
      entry('deducted_from_wages', 501, { expense_id: small.id }).statement,
    );
    await w.run(entry('repaid', 1_000).statement);
    await w.refused('above_advance_balance', w.voidDoc('worker_advance_entries', given.id));
    expect(await w.cash('worker_advance_entry_id', given.id)).toBe(-3_000);
  });

  it('allows the owner alone to replace a voided expense', async () => {
    const e = w.expense(500);
    await run(e);
    await w.run(w.voidDoc('expenses', e.id));
    await w.refused('owner_only', ...w.expense(600, undefined, { replaces_id: e.id }).statements);
    await run(w.owned_expense(600, e.id));
  });

  it('numbers unit cash collections and moves money between accounts', async () => {
    const transfer = async (
      from: string,
      to: string,
      numbered: string | null,
      extra: object = {},
    ) => {
      const k = w.key('tr');
      const loc = from === 'bank' ? 'HO' : from.slice(5);
      return {
        id: k,
        statement: w.add('money_transfers', {
          id: k,
          ...(numbered ? await w.number('money_transfers', 'COL', numbered) : w.noNumber(loc)),
          transfer_date: w.TODAY,
          from_account_id: id(from),
          to_account_id: id(to),
          amount_paisa: 10_050,
          status: 'posted',
          idempotency_key: k,
          created_by: id('emp'),
          session_id: id('ses'),
          ...extra,
        }),
      };
    };
    await w.refused(
      'collection_number_only_from_unit_cash_box',
      (await transfer('cash-JC', 'cash-HO', null)).statement,
    );
    await w.refused(
      'collection_number_only_from_unit_cash_box',
      (await transfer('bank', 'cash-HO', 'HO')).statement,
    );
    await w.refused(
      'unit_cash_goes_to_head_office',
      (await transfer('cash-JC', 'cash-PH', 'JC')).statement,
    );
    await w.refused(
      'wrong_number_location',
      (await transfer('cash-JC', 'cash-HO', 'PH')).statement,
    );
    const t = await transfer('cash-JC', 'cash-HO', 'JC');
    await w.run(t.statement);
    await w.run((await transfer('cash-HO', 'bank', null)).statement);
    expect(
      await w.val(
        'SELECT SUM(amount_paisa) FROM cash_transactions WHERE money_transfer_id = ?',
        t.id,
      ),
    ).toBe(0);
    await w.run(w.voidDoc('money_transfers', t.id));
    expect(
      await w.val('SELECT COUNT(*) FROM cash_transactions WHERE money_transfer_id = ?', t.id),
    ).toBe(4);
  });

  it('gives money entries the right direction and refuses hand-made cash rows', async () => {
    const loan = w.key('loan');
    await w.run(
      w.add('loans', {
        id: loan,
        party_name: 'Lender',
        direction: 'received',
        created_by: id('owner'),
      }),
    );
    const entry = (type: string, extra: object = {}) => {
      const k = w.key('me');
      return {
        id: k,
        statement: w.add('money_entries', {
          id: k,
          entry_type: type,
          amount_paisa: 700,
          entry_date: w.TODAY,
          cash_account_id: type === 'opening_loan' ? null : id('bank'),
          reason: 'test entry',
          status: 'posted',
          idempotency_key: k,
          created_by: id('owner'),
          session_id: id('oses'),
          ...extra,
        }),
      };
    };
    const inward = entry('owner_deposit');
    const outward = entry('loan_repaid', { loan_id: loan });
    await w.run(
      inward.statement,
      outward.statement,
      entry('opening_loan', { loan_id: loan }).statement,
    );
    expect(await w.cash('money_entry_id', inward.id)).toBe(700);
    expect(await w.cash('money_entry_id', outward.id)).toBe(-700);
    await w.refused('loan_direction_mismatch', entry('loan_given', { loan_id: loan }).statement);
    const row = (extra: object) =>
      w.add('cash_transactions', {
        id: w.key('ct'),
        cash_account_id: id('bank'),
        amount_paisa: 700,
        txn_date: w.TODAY,
        created_at: w.NOW,
        money_entry_id: inward.id,
        ...extra,
      });
    await w.refused('cash_row_does_not_match_source', row({ amount_paisa: 800 }));
    await w.refused('append_only', w.q('UPDATE cash_transactions SET amount_paisa = 1'));
    await w.refused('delete_forbidden', w.q('DELETE FROM cash_transactions'));
  });
});

describe('long documents with triggers', () => {
  /** Runs one batch and reports its size and cost. */
  async function measured(label: string, doc: { statements: Parameters<typeof w.run> }) {
    const started = Date.now();
    const results = await w.run(...doc.statements);
    const sum = (k: 'rows_read' | 'rows_written') =>
      results.reduce((n, r) => n + (r.meta[k] ?? 0), 0);
    console.log(
      `${label}: ${doc.statements.length} queries, ${sum('rows_read')} read, ${sum('rows_written')} written, ${Date.now() - started} ms`,
    );
    expect(doc.statements.length).toBeLessThanOrEqual(10);
  }

  it('posts, returns, corrects and voids a 200-line invoice within the query budget', async () => {
    const { tile, cust } = await shop(1_000_000);
    const line = { item: tile, qty: 2_000, price: 10_050 };
    const lines = Array.from({ length: 200 }, () => line);
    const s = await w.sale({ customer: cust, lines, invoiceDiscount: 10_000 });
    await measured('200-line invoice', s);
    expect((await w.balance('JC', tile)).qty).toBe(600_000);
    const r = await w.saleReturn({
      sale: s.id,
      customer: cust,
      lines: s.lineIds.map((id_) => ({ line: id_, qty: 1_000 })),
    });
    await measured('200-line return', r);
    const adjustmentDue = await w.val(
      `SELECT SUM(credit_paisa - ((2 * i.net_paisa * r.base_qty_milli + 100 * i.base_qty_milli) / (200 * i.base_qty_milli)) * 100)
         FROM sale_return_items r JOIN sale_items i ON i.id = r.sale_item_id WHERE r.sale_return_id = ?`,
      r.id,
    );
    const n = await w.sale({
      customer: cust,
      replaces: s.id,
      invoiceDiscount: 10_000,
      adjustment: adjustmentDue,
      lines: s.lineIds.map((id_) => ({ ...line, replaces: id_ })),
    });
    await measured('200-line correction', {
      statements: [
        ...n.draft,
        w.reverse('payment_allocations', 'sale_id', s.id),
        w.voidDoc('sales', s.id),
        n.seal,
      ],
    });
    await measured(
      'return against the correction',
      await w.saleReturn({
        sale: n.id,
        customer: cust,
        lines: [{ line: n.lineIds[0]!, qty: 1_000 }],
      }),
    );
  });

  it('posts 200-line purchases, receipts and adjustments within the query budget', async () => {
    const sup = await w.supplier();
    const mat = await w.material();
    const pu = w.purchase(
      sup,
      Array.from({ length: 200 }, () => ({ item: mat, qty: 1_000, price: 10_050 })),
    );
    await measured('200-line purchase', pu);
    await measured(
      '200-line receipt',
      w.receipt(
        pu.id,
        pu.allocationIds.map((a) => ({ allocation: a, qty: 1_000, value: 10_050 })),
      ),
    );
    expect(await w.balance('JC', mat)).toEqual({ qty: 200_000, value: 2_010_000 });
    await measured(
      '200-line adjustment',
      await w.adjustment(
        'JC',
        'damage',
        Array.from({ length: 200 }, () => ({ item: mat, qty: -1_000 })),
      ),
    );
    expect(await w.balance('JC', mat)).toEqual({ qty: 0, value: 0 });
  });

  it('posts 200-line order and replacement invoices within the query budget', async () => {
    const { tile, cust } = await shop(1_000_000);
    const order = w.key('ord');
    const lineIds = Array.from({ length: 200 }, () => w.key('ordl'));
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
      ...w.many(
        'sales_order_items',
        lineIds.map((lineId, i) => ({
          id: lineId,
          sales_order_id: order,
          line_no: i + 1,
          item_id: tile,
          unit_id: id('u'),
          qty_milli: 1_000,
          base_qty_milli: 1_000,
          unit_price_paisa: 10_000,
          line_discount_paisa: 0,
        })),
      ),
    );
    const sold = await w.sale({
      customer: cust,
      order,
      lines: lineIds.map((orderItem) => ({ item: tile, qty: 1_000, price: 10_000, orderItem })),
    });
    await measured('200-line order invoice', sold);
    const back = await w.saleReturn({
      sale: sold.id,
      customer: cust,
      settlement: 'replacement',
      lines: sold.lineIds.map((line) => ({ line, qty: 1_000 })),
    });
    await w.run(...back.statements);
    await measured(
      '200-line replacement invoice',
      await w.sale({
        customer: cust,
        replacementFor: back.id,
        lines: sold.lineIds.map(() => ({ item: tile, qty: 1_000, price: 10_000 })),
      }),
    );
  });

  it('leaves nothing behind when the 200th line fails', async () => {
    const { tile, cust } = await shop(199_000);
    const s = await w.sale({
      customer: cust,
      lines: Array.from({ length: 200 }, () => ({ item: tile, qty: 1_000, price: 100 })),
    });
    await expect(w.run(...s.statements)).rejects.toThrow();
    expect(await w.val('SELECT COUNT(*) FROM sales WHERE id = ?', s.id)).toBe(0);
    expect((await w.balance('JC', tile)).qty).toBe(199_000);
  });
});

describe('remaining cash, cheque, stock and numbering effects', () => {
  it('writes and reverses the rows of cheques, advances, entries and voids', async () => {
    const e = w.expense(10_050);
    await run(e);
    const ep = w.expensePayment(10_050, [[e.id, 10_050]], { method: 'cheque' });
    await run(ep);
    expect(await w.cash('expense_payment_id', ep.id)).toBe(0);
    await w.run(w.clearCheque('expense_payments', ep.id, 'cleared'));
    expect(await w.cash('expense_payment_id', ep.id)).toBe(-10_050);
    await w.run(
      w.reverse('expense_payment_allocations', 'expense_payment_id', ep.id),
      w.voidDoc('expense_payments', ep.id),
    );
    expect(await w.cash('expense_payment_id', ep.id)).toBe(0);

    const sup = await w.supplier();
    const pay = w.supplierPayment(sup, 10_050, { method: 'cheque' });
    await w.run(pay.statement);
    await w.run(w.clearCheque('supplier_payments', pay.id, 'cleared'));
    expect(await w.cash('supplier_payment_id', pay.id)).toBe(-10_050);
    await w.run(w.voidDoc('supplier_payments', pay.id));
    expect(await w.cash('supplier_payment_id', pay.id)).toBe(0);

    const cust = await w.customer();
    const p = await w.payment(cust, 10_050);
    await w.run(p.statement);
    const f = w.refund(p.id, cust, 10_050);
    await w.run(f.statement);
    await w.run(w.voidDoc('customer_refunds', f.id));
    expect(await w.cash('customer_refund_id', f.id)).toBe(0);
    expect(await w.unused('customer_payments', p.id)).toBe(10_050);

    const k = w.key('me');
    await w.run(
      w.add('money_entries', {
        id: k,
        entry_type: 'owner_withdrawal',
        amount_paisa: 10_050,
        entry_date: w.TODAY,
        cash_account_id: id('cash-HO'),
        reason: 'test entry',
        status: 'posted',
        idempotency_key: k,
        created_by: id('owner'),
        session_id: id('oses'),
      }),
    );
    await w.run(w.voidDoc('money_entries', k));
    expect(await w.cash('money_entry_id', k)).toBe(0);
  });

  it('values raw stock added back at average cost and reverses a voided adjustment', async () => {
    const mat = await w.material();
    await run(
      await w.adjustment('PH', 'opening_balance', [{ item: mat, qty: 2_000, cost: 10_050 }]),
    );
    const found = await w.adjustment('PH', 'found', [{ item: mat, qty: 1_000 }]);
    await run(found);
    expect(await w.balance('PH', mat)).toEqual({ qty: 3_000, value: 30_150 });
    await w.run(w.voidDoc('stock_adjustments', found.id));
    expect(await w.balance('PH', mat)).toEqual({ qty: 2_000, value: 20_100 });
  });

  it('starts a new sequence in a new year', async () => {
    const trigger = 'tr_customer_payments__numbering';
    const { sql } = await w.get<{ sql: string }>(
      'SELECT sql FROM sqlite_master WHERE name = ?',
      trigger,
    );
    const cust = await w.customer();
    const year = w.YEAR - 1;
    const k = w.key('old');
    // The date window forbids back-dating, so last year's row is written with the trigger set aside.
    await w.run(
      w.q(`DROP TRIGGER ${trigger}`),
      w.add('customer_payments', {
        id: k,
        location_id: id('PL'),
        doc_year: year,
        doc_seq: 7,
        doc_no: `PL-RCP-${year}-000007`,
        customer_id: cust,
        payment_date: `${year}-12-31`,
        amount_paisa: 100,
        method: 'cash',
        cash_account_id: id('cash-PL'),
        unallocated_paisa: 100,
        status: 'posted',
        idempotency_key: k,
        created_by: id('emp'),
        session_id: id('ses'),
      }),
      w.q(sql),
    );
    const p = await w.payment(cust, 100, { location: 'PL' });
    await w.run(p.statement);
    const row = await w.get<{ doc_no: string }>(
      'SELECT doc_no FROM customer_payments WHERE id = ?',
      p.id,
    );
    expect(row.doc_no).toBe(`PL-RCP-${w.YEAR}-000001`);
  });
});

describe('remaining refusals', () => {
  /** A received material purchase with two lines of 10 units at Rs 1,000. */
  async function received() {
    const sup = await w.supplier();
    const mat = await w.material();
    const line = { item: mat, qty: 10_000, price: 100_000 };
    const pu = w.purchase(sup, [line, line]);
    await run(pu);
    const rc = w.receipt(
      pu.id,
      pu.allocationIds.map((a) => ({ allocation: a, qty: 10_000, value: 1_000_000 })),
    );
    await run(rc);
    return { sup, mat, pu, rc };
  }
  const reduction = (x: Awaited<ReturnType<typeof received>>, amount: number, line = 0) =>
    w.creditNote(x.sup, x.pu.id, 'price_reduction', amount, [], x.pu.lineIds[line]!);
  const paidSale = async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 4_000, price: 10_000 }] });
    await run(s);
    const r = await w.saleReturn({
      sale: s.id,
      customer: cust,
      lines: [{ line: s.lineIds[0]!, qty: 1_000 }],
      settlement: 'replacement',
    });
    await run(r);
    return { tile, cust, s, r };
  };

  it('purchases, allocations and receipts', async () => {
    const x = await received();
    const sup2 = await w.supplier();
    await w.refused('purchase_needs_lines', ...w.purchase(x.sup, []).statements);
    await w.refused(
      'opening_balance_has_lines',
      ...w.purchase(x.sup, [{ qty: 1_000, price: 100 }], { purchase_type: 'opening_balance' })
        .statements,
    );
    await w.refused('receipt_needs_lines', ...w.receipt(x.pu.id, []).statements);
    await w.refused(
      'allocation_is_never_edited',
      w.q('UPDATE purchase_allocations SET qty_milli = 1 WHERE id = ?', x.pu.allocationIds[0]!),
    );
    const open = w.purchase(x.sup, [{ item: x.mat, qty: 2_000, price: 1_000 }]);
    await run(open);
    const close = (status: string) =>
      w.q(
        "UPDATE purchase_allocations SET status = ?, reversal_reason = 'closed short', reversed_by = ? WHERE id = ?",
        status,
        id('emp'),
        open.allocationIds[0]!,
      );
    await w.refused('nothing_received_to_close', close('closed'));
    await run(
      w.receipt(open.id, [{ allocation: open.allocationIds[0]!, qty: 1_000, value: 1_000 }]),
    );
    await w.run(close('closed'));
    await w.refused(
      'allocation_not_active',
      ...w.receipt(open.id, [{ allocation: open.allocationIds[0]!, qty: 1_000, value: 1_000 }])
        .statements,
    );
    const gone = w.purchase(x.sup, [{ item: x.mat, qty: 1_000, price: 1_000 }]);
    await run(gone);
    await w.run(w.voidDoc('purchases', gone.id));
    await w.refused('purchase_is_void', w.allocation(w.key('a'), gone.lineIds[0]!, 'JC', 1));
    await w.refused(
      'purchase_not_posted',
      ...w.receipt(gone.id, [{ allocation: gone.allocationIds[0]!, qty: 1_000, value: 1_000 }])
        .statements,
    );
    const boxed = w.key('pur');
    await w.refused(
      'wrong_unit_for_material',
      w.add('purchases', {
        id: boxed,
        supplier_id: sup2,
        purchase_type: 'purchase',
        purchase_date: w.TODAY,
        total_paisa: 100,
        discount_paisa: 0,
        status: 'unsealed',
        idempotency_key: boxed,
        created_by: id('emp'),
        session_id: id('ses'),
      }),
      w.add('purchase_items', {
        id: w.key('pi'),
        purchase_id: boxed,
        line_no: 1,
        line_kind: 'material',
        item_id: x.mat,
        unit_id: id('box'),
        description: 'x',
        qty_milli: 1_000,
        unit_price_paisa: 100,
        line_total_paisa: 100,
      }),
    );
  });

  it('supplier credit notes, replacements, payments and refunds', async () => {
    const x = await received();
    const y = await received();
    const item = x.rc.lineIds[0]!;
    await w.refused(
      'note_does_not_match_purchase',
      ...w.creditNote(y.sup, x.pu.id, 'return', 100, [{ receiptItem: item, qty: 1_000 }])
        .statements,
    );
    await w.refused(
      'return_needs_lines',
      ...w.creditNote(x.sup, x.pu.id, 'return', 100).statements,
    );
    await w.refused(
      'line_of_another_purchase',
      ...w.creditNote(x.sup, x.pu.id, 'price_reduction', 1, [], y.pu.lineIds[0]!).statements,
    );
    await w.refused(
      'returned_goods_not_received_on_this_purchase',
      ...w.creditNote(x.sup, x.pu.id, 'return', 100, [
        { receiptItem: y.rc.lineIds[0]!, qty: 1_000 },
      ]).statements,
    );
    await w.refused('price_reduction_above_line_value', ...reduction(x, 1_000_001).statements);

    const pay = w.supplierPayment(x.sup, 2_500_000);
    await w.run(pay.statement, w.supplierAllocate(pay.id, x.pu.id, 2_000_000));
    await w.refused('over_allocation_of_purchase', w.supplierAllocate(pay.id, x.pu.id, 1));
    await w.refused('payment_and_purchase_do_not_match', w.supplierAllocate(pay.id, y.pu.id, 1));
    const note = reduction(x, 100);
    await run(note);
    await w.refused(
      'credits_would_exceed_received_value',
      ...[w.voidDoc('purchase_receipts', x.rc.id)],
    );
    const at = { purchase: x.pu.id, note: note.id };
    await w.refused('refund_above_credit_note', w.supplierRefund(x.sup, pay.id, 101, at).statement);
    await w.refused(
      'refund_does_not_match_note',
      w.supplierRefund(x.sup, pay.id, 1, { note: note.id }).statement,
    );
    await w.refused('refund_does_not_match_payment', w.supplierRefund(y.sup, pay.id, 1).statement);
    await w.refused(
      'refund_does_not_match_purchase',
      w.supplierRefund(x.sup, pay.id, 1, { purchase: y.pu.id }).statement,
    );
    await w.run(w.supplierRefund(x.sup, pay.id, 100, at).statement);
    await w.refused('void_the_refund_first', w.voidDoc('supplier_credit_notes', note.id));
    await w.refused(
      'unallocated_must_equal_amount',
      w.add('supplier_payments', {
        id: w.key('sp'),
        supplier_id: x.sup,
        payment_date: w.TODAY,
        amount_paisa: 5,
        method: 'bank_transfer',
        cash_account_id: id('bank'),
        unallocated_paisa: 6,
        status: 'posted',
        idempotency_key: w.key('k'),
        created_by: id('emp'),
        session_id: id('ses'),
      }),
    );
    await w.refused(
      'cheque_starts_pending',
      w.add('supplier_payments', {
        id: w.key('sp'),
        supplier_id: x.sup,
        payment_date: w.TODAY,
        amount_paisa: 5,
        method: 'cheque',
        cheque_state: 'cleared',
        cheque_state_date: w.TODAY,
        cash_account_id: id('bank'),
        unallocated_paisa: 5,
        status: 'posted',
        idempotency_key: w.key('k'),
        created_by: id('emp'),
        session_id: id('ses'),
      }),
    );

    const back = w.creditNote(y.sup, y.pu.id, 'return', 100, [
      { receiptItem: y.rc.lineIds[0]!, qty: 1_000 },
    ]);
    await run(back);
    const againstReturn = [
      {
        allocation: y.pu.allocationIds[0]!,
        qty: 1_000,
        value: 100_000,
        replaces: back.lineIds[0]!,
      },
    ];
    await w.refused(
      'replacement_does_not_match_return',
      ...w.receipt(y.pu.id, againstReturn).statements,
    );
    const swap = w.creditNote(y.sup, y.pu.id, 'replacement', 0, [
      { receiptItem: y.rc.lineIds[0]!, qty: 1_000 },
    ]);
    await run(swap);
    const rep = (qty: number, value: number) =>
      w.receipt(y.pu.id, [
        { allocation: y.pu.allocationIds[0]!, qty, value, replaces: swap.lineIds[0]! },
      ]);
    await w.refused('replacement_above_returned_quantity', ...rep(1_001, 100_100).statements);
    await w.refused('replacement_value_mismatch', ...rep(1_000, 99_999).statements);

    const bare = w.purchase(x.sup, [{ item: x.mat, qty: 1_000, price: 1_000 }]);
    await run(bare);
    await run(w.creditNote(x.sup, bare.id, 'price_reduction', 0, [], bare.lineIds[0]!));
    await w.refused('void_credit_notes_first', w.voidDoc('purchases', bare.id));
  });

  it('returns, replacement deliveries and return credits', async () => {
    const a = await paidSale();
    const other = await w.customer();
    await w.refused(
      'return_needs_lines',
      ...(await w.saleReturn({ sale: a.s.id, customer: a.cust, lines: [] })).statements,
    );
    const b = await paidSale();
    await w.refused(
      'line_not_on_invoice',
      ...(
        await w.saleReturn({
          sale: a.s.id,
          customer: a.cust,
          lines: [{ line: b.s.lineIds[0]!, qty: 1_000 }],
        })
      ).statements,
    );
    const lines = [{ item: a.tile, qty: 1_000, price: 10_000 }];
    await w.refused(
      'replacement_return_does_not_match',
      ...(await w.sale({ customer: other, lines, replacementFor: a.r.id })).statements,
    );
    await w.refused(
      'replaced_line_not_on_replaced_invoice',
      ...(await w.sale({ customer: a.cust, lines: [{ ...lines[0]!, replaces: a.s.lineIds[0]! }] }))
        .statements,
    );
    const credit = await w.get<{ id: string }>(
      'SELECT id FROM customer_payments WHERE sale_return_id = ?',
      a.r.id,
    );
    await w.run(w.reverse('payment_allocations', 'customer_payment_id', credit.id));
    await w.refused('void_the_return_instead', w.voidDoc('customer_payments', credit.id));
    await w.refused(
      'return_credit_does_not_match',
      w.add('customer_payments', {
        id: w.key('cp'),
        ...(await w.number('customer_payments', 'RCP', 'JC')),
        customer_id: a.cust,
        sale_return_id: a.r.id,
        payment_date: w.TODAY,
        amount_paisa: 1,
        method: 'return_credit',
        unallocated_paisa: 1,
        status: 'posted',
        idempotency_key: w.key('k'),
        created_by: id('emp'),
        session_id: id('ses'),
      }),
    );
    await run(await w.sale({ customer: a.cust, lines, replacementFor: a.r.id }));
    await w.refused('replacement_delivery_exists', w.voidDoc('sale_returns', a.r.id));

    const n = await w.sale({
      customer: b.cust,
      replaces: b.s.id,
      lines: [{ item: b.tile, qty: 4_000, price: 10_000, replaces: b.s.lineIds[0]! }],
    });
    await w.run(
      ...n.draft,
      w.reverse('payment_allocations', 'sale_id', b.s.id),
      w.voidDoc('sales', b.s.id),
      n.seal,
    );
    await w.refused('correct_the_replacement_invoice_too', w.voidDoc('sale_returns', b.r.id));
  });

  it('allocations, orders, numbering and acknowledgements', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 1_000, price: 10_000 }] });
    await w.run(...s.draft);
    await w.refused(
      'number_is_fixed',
      w.q('UPDATE sales SET sale_date = ? WHERE id = ?', w.daysAgo(1), s.id),
    );
    const p = await w.payment(cust, 100, { method: 'bank_transfer' });
    await w.run(p.statement);
    await w.refused(
      'only_cash_is_acknowledged',
      w.q(
        'UPDATE customer_payments SET acknowledged_at = ?, acknowledged_by = ? WHERE id = ?',
        w.NOW,
        id('owner'),
        p.id,
      ),
    );
    await w.refused(
      'allocation_must_start_active',
      w.add('payment_allocations', {
        id: w.key('al'),
        customer_payment_id: p.id,
        sale_id: s.id,
        amount_paisa: 1,
        status: 'reversed',
        reversal_reason: 'test',
        created_by: id('emp'),
      }),
    );
    await w.refused(
      'refund_does_not_match_payment',
      w.refund(p.id, await w.customer(), 1).statement,
    );
    await w.refused(
      'cheque_starts_pending',
      w.refund(p.id, cust, 1, {
        method: 'cheque',
        extra: { cheque_state: 'cleared', cheque_state_date: w.TODAY },
      }).statement,
    );

    const order = w.key('ord');
    const line = w.key('ordl');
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
      w.add('sales_order_items', {
        id: line,
        sales_order_id: order,
        line_no: 1,
        item_id: await w.product(),
        unit_id: id('u'),
        qty_milli: 1_000,
        base_qty_milli: 1_000,
        unit_price_paisa: 100,
        line_discount_paisa: 0,
      }),
    );
    await w.refused(
      'order_line_does_not_match',
      ...(
        await w.sale({
          customer: cust,
          order,
          lines: [{ item: tile, qty: 1_000, price: 100, orderItem: line }],
        })
      ).statements,
    );
  });

  it('stock, production, expenses and places', async () => {
    const tile = await w.product();
    const mat = await w.material();
    await w.refused(
      'adjustment_needs_lines',
      ...(await w.adjustment('JC', 'found', [])).statements,
    );
    await w.refused(
      'location_cannot_hold_stock',
      ...(await w.adjustment('HO', 'found', [{ item: tile, qty: 1 }])).statements,
    );
    await w.refused(
      'amount_too_large',
      ...(
        await w.adjustment('JC', 'found', [{ item: mat, qty: 1_000_000_000, cost: 5_000_000_000 }])
      ).statements,
    );
    await w.refused(
      'approval_already_used',
      w.add('pin_approvals', {
        id: w.key('pin'),
        session_id: id('oses'),
        requested_by: id('owner'),
        action_key: 't',
        entity_type: 't',
        entity_id: 't',
        reason: 'test',
        approved_at: w.NOW,
        consumed_at: w.NOW,
      }),
    );
    await w.run(
      w.add('locations', {
        id: id('XX'),
        code: 'XX',
        name: 'No cash',
        location_type: 'office',
        can_hold_stock: 0,
        can_produce: 0,
        can_hold_cash: 0,
        status: 'operational',
      }),
    );
    await w.refused(
      'location_cannot_hold_cash',
      w.add('cash_accounts', {
        id: w.key('ca'),
        location_id: id('XX'),
        name: 'x',
        account_type: 'cash',
        is_active: 1,
      }),
    );

    const recipe = w.key('rcp');
    await w.run(
      w.add('recipes', {
        id: recipe,
        product_id: tile,
        version: 1,
        batch_output_milli: 1_000,
        is_active: 1,
        created_by: id('owner'),
      }),
    );
    const batch = async (loc: string, productId: string) => {
      const b = w.key('batch');
      return [
        w.add('production_batches', {
          id: b,
          ...(await w.number('production_batches', 'PRD', loc)),
          batch_date: w.TODAY,
          product_id: productId,
          recipe_id: recipe,
          good_qty_milli: 1,
          damaged_qty_milli: 0,
          status: 'unsealed',
          idempotency_key: b,
          created_by: id('emp'),
          session_id: id('ses'),
        }),
        w.post('production_batches', b),
      ];
    };
    await w.refused('location_cannot_produce', ...(await batch('HO', tile)));
    await w.refused('recipe_of_another_product', ...(await batch('JC', await w.product())));

    await w.stock('JC', tile, 1_000);
    const original = await w.get<{ id: string; line: string }>(
      'SELECT id, stock_adjustment_item_id AS line FROM stock_movements WHERE item_id = ?',
      tile,
    );
    const move = (extra: object) =>
      w.add('stock_movements', {
        id: w.key('m'),
        location_id: id('JC'),
        item_id: tile,
        movement_type: 'adjustment_in',
        quantity_milli: 1_000,
        movement_date: w.TODAY,
        stock_adjustment_item_id: original.line,
        created_at: w.NOW,
        ...extra,
      });
    await w.refused('movement_value_only_for_raw_materials', move({ value_paisa: 5 }));
    const undo = { movement_type: 'reversal', reverses_movement_id: original.id };
    await w.refused('reversal_does_not_match_original', move({ ...undo, quantity_milli: -999 }));
    await w.refused('reversal_without_void', move({ ...undo, quantity_milli: -1_000 }));

    const gone = w.expense(100);
    await run(gone);
    await w.run(w.voidDoc('expenses', gone.id));
    await w.refused(
      'payment_or_expense_not_open',
      ...w.expensePayment(100, [[gone.id, 100]]).statements,
    );
    const e = w.expense(100);
    await run(e);
    const worker = w.key('wrk');
    await w.run(w.add('workers', { id: worker, name: 'Worker', is_active: 1 }));
    const entry = (type: string, extra: object = {}) => {
      const k = w.key('wa');
      return w.add('worker_advance_entries', {
        id: k,
        worker_id: worker,
        entry_type: type,
        amount_paisa: 100,
        entry_date: w.TODAY,
        status: 'posted',
        idempotency_key: k,
        created_by: id('emp'),
        session_id: id('ses'),
        ...extra,
      });
    };
    await w.run(entry('opening'), entry('deducted_from_wages', { expense_id: e.id }));
    await w.refused('void_deductions_first', w.voidDoc('expenses', e.id));
  });
});

describe('rows cannot be written over', () => {
  it('refuses OR REPLACE on logs, ledgers, balances and posted documents', async () => {
    const { tile, cust } = await shop();
    const p = await w.payment(cust, 500);
    await w.run(p.statement);
    const sp = w.supplierPayment(await w.supplier(), 500);
    await w.run(sp.statement);
    const log = w.key('aud');
    await w
      .add('audit_log', {
        id: log,
        occurred_at: w.NOW,
        action: 'create',
        entity_type: 'x',
        entity_id: 'x',
        summary: 'first',
      })
      .run();
    const over = (table: string, set: string, where: string, arg: string) => {
      return w.q(
        `INSERT OR REPLACE INTO ${table} SELECT ${set} FROM ${table} WHERE ${where} = ?`,
        arg,
      );
    };
    await w.refused('row_already_exists', over('audit_log', '*', 'id', log));
    await w.refused('row_already_exists', over('supplier_payments', '*', 'id', sp.id));
    await w.refused(
      'row_already_exists',
      over('cash_transactions', '*', 'customer_payment_id', p.id),
    );
    await w.refused('row_already_exists', over('stock_movements', '*', 'item_id', tile));
    // Either of two guards on balances may answer first.
    await expect(w.run(over('stock_balances', '*', 'item_id', tile))).rejects.toThrow(
      /row_already_exists|balance_is_maintained/,
    );
    const draft = await w.sale({ customer: cust, lines: [{ item: tile, qty: 1, price: 1 }] });
    await w.run(...draft.draft);
    await w.refused(
      'key_is_fixed',
      w.q('UPDATE OR REPLACE sales SET idempotency_key = ? WHERE id = ?', p.id, draft.id),
    );
    expect((await w.balance('JC', tile)).qty).toBe(100_000);
  });
});

describe('checklist gaps', () => {
  it('posts Rs 100.49 as Rs 100 and Rs 100.50 as Rs 101, and refunds a supplier Rs 100.50', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({
      customer: cust,
      lines: [
        { item: tile, qty: 1_000, price: 10_049 },
        { item: tile, qty: 1_000, price: 10_050 },
      ],
    });
    await run(s);
    expect(await w.due(s.id)).toBe(10_000 + 10_100);

    const sup = await w.supplier();
    const pay = w.supplierPayment(sup, 10_050);
    await w.run(pay.statement);
    const back = w.supplierRefund(sup, pay.id, 10_050);
    await w.run(back.statement);
    expect(await w.cash('supplier_refund_id', back.id)).toBe(10_050);
  });

  it('leaves no number gap after a failed seal', async () => {
    const { tile, cust } = await shop(1_000);
    const seq = async (saleId: string) => w.val('SELECT doc_seq FROM sales WHERE id = ?', saleId);
    const lines = [{ item: tile, qty: 500, price: 10_000 }];
    const first = await w.sale({ customer: cust, lines });
    await run(first);
    await expect(
      run(await w.sale({ customer: cust, lines: [{ ...lines[0]!, qty: 501 }] })),
    ).rejects.toThrow();
    const next = await w.sale({ customer: cust, lines });
    await run(next);
    expect(await seq(next.id)).toBe((await seq(first.id)) + 1);
  });

  it('cannot over-allocate with two payments sent together', async () => {
    const { tile, cust } = await shop();
    const s = await w.sale({ customer: cust, lines: [{ item: tile, qty: 1_000, price: 10_000 }] });
    await run(s);
    const a = await w.payment(cust, 10_000);
    await w.run(a.statement);
    const b = await w.payment(cust, 10_000);
    await w.run(b.statement);
    const results = await Promise.allSettled([
      w.run(w.allocate(a.id, s.id, 10_000)),
      w.run(w.allocate(b.id, s.id, 10_000)),
    ]);
    expect(results.filter((r) => r.status === 'fulfilled')).toHaveLength(1);
    expect(await w.due(s.id)).toBe(0);
  });
});

describe('cheques use a Head Office bank account (X-125)', () => {
  const code = 'cheque_needs_head_office_bank_account';
  const cheque = { method: 'cheque' };

  /** Each kind of outgoing cheque, drawn on the given account. */
  async function cheques() {
    const sup = await w.supplier();
    const cust = await w.customer();
    const held = await w.payment(cust, 10_050);
    await w.run(held.statement);
    const bill = w.expense(10_050, [['PH', 10_050]]);
    await run(bill);
    return {
      supplier: (account: string) => {
        const d = w.supplierPayment(sup, 10_050, { ...cheque, account });
        return { id: d.id, table: 'supplier_payments', statements: [d.statement] };
      },
      expense: (account: string) => ({
        ...w.expensePayment(10_050, [[bill.id, 10_050]], { ...cheque, account }),
        table: 'expense_payments',
      }),
      refund: (account: string) => {
        const d = w.refund(held.id, cust, 10_050, { ...cheque, account });
        return { id: d.id, table: 'customer_refunds', statements: [d.statement] };
      },
    };
  }

  it('refuses every cash account for all three kinds of cheque', async () => {
    const make = await cheques();
    for (const kind of [make.supplier, make.expense, make.refund]) {
      for (const account of ['cash-HO', 'cash-JC', 'cash-PH', 'cash-PL']) {
        await w.refused(code, ...kind(account).statements);
      }
    }
  });

  it('refuses a bank account outside Head Office, even if one existed', async () => {
    const make = await cheques();
    const unitBank = () =>
      w.add('cash_accounts', {
        id: id('bank-PH'),
        location_id: id('PH'),
        name: 'PH bank',
        account_type: 'bank',
        is_active: 1,
      });
    await w.refused('bank_account_only_at_head_office', unitBank());
    // Set that rule aside inside a batch that fails, to prove the cheque rule holds on its own.
    const name = 'tr_cash_accounts__rules_insert';
    const { sql } = await w.get<{ sql: string }>(
      'SELECT sql FROM sqlite_master WHERE name = ?',
      name,
    );
    for (const kind of [make.supplier, make.expense, make.refund]) {
      await w.refused(
        code,
        w.q(`DROP TRIGGER ${name}`),
        unitBank(),
        w.q(sql),
        ...kind('bank-PH').statements,
      );
    }
    expect(await w.val('SELECT COUNT(*) FROM cash_accounts WHERE id = ?', id('bank-PH'))).toBe(0);
  });

  it('accepts the Head Office bank, for another location too, and keeps it at clearing', async () => {
    const make = await cheques();
    for (const kind of [make.supplier, make.expense, make.refund]) {
      const doc = kind('bank');
      await run(doc);
      await expect(
        w.run(
          w.q(
            `UPDATE ${doc.table} SET cheque_state = 'cleared', cheque_state_date = ?, cash_account_id = ? WHERE id = ?`,
            w.TODAY,
            id('cash-HO'),
            doc.id,
          ),
        ),
      ).rejects.toThrow(/posted_row_is_frozen|cheque_needs_head_office_bank_account/);
      await w.run(w.clearCheque(doc.table, doc.id, 'cleared'));
    }
  });

  it('still refuses a customer paying by cheque', async () => {
    const paid = await w.payment(await w.customer(), 100, { method: 'cheque' });
    await expect(w.run(paid.statement)).rejects.toThrow(/ck_customer_payments__/);
  });
});

approvedRules();
ownerRecordChecks();

describe('coverage', () => {
  it('has raised every refusal code written in the trigger migrations', () => {
    const folder = new URL('../../../../migrations/', import.meta.url);
    const codes = new Set<string>();
    for (const file of readdirSync(folder)) {
      if (!file.endsWith('.sql')) continue;
      const sql = readFileSync(new URL(file, folder), 'utf8');
      for (const m of sql.matchAll(/RAISE\(ABORT, '([a-z_]+)'\)/g)) codes.add(m[1]!);
    }
    expect([...codes].filter((c) => !w.seen.has(c)).sort()).toEqual([]);
  });
});
