/** One valid row or more in every table, with every foreign key filled somewhere. Test data only. */
import type { D1Database } from '@cloudflare/workers-types';

/** A 26-character test identifier. */
export const id = (name: string) => name.padEnd(26, '.');

export type Row = Record<string, string | number | null>;
interface Column {
  name: string;
  type: string;
  notnull: number;
  pk: number;
}

let serial = 0;
export const fresh = () => ++serial;

export async function columnsOf(db: D1Database, table: string): Promise<Column[]> {
  return (await db.prepare(`PRAGMA table_info(${table})`).all<Column>()).results;
}

export function insert(db: D1Database, table: string, row: Row) {
  const keys = Object.keys(row);
  return db
    .prepare(`INSERT INTO ${table} (${keys.join(', ')}) VALUES (${keys.map(() => '?').join(', ')})`)
    .bind(...keys.map((k) => row[k]));
}

/** Fills the required columns a test row does not care about. */
function complete(columns: Column[], given: Row): Row {
  const row: Row = { ...given };
  for (const { name, type, notnull } of columns) {
    if (name in row || !notnull) continue;
    if (name === 'created_by') row[name] = id('emp');
    else if (name === 'session_id') row[name] = id('ses');
    else if (name === 'status') row[name] = 'posted';
    else if (name === 'idempotency_key') row[name] = `key-${fresh()}`;
    else if (/_date$|^effective_from$/.test(name)) row[name] = '2026-01-15';
    else if (/_at$/.test(name)) row[name] = '2026-01-15 10:00:00';
    else row[name] = type === 'INTEGER' ? 0 : 'x';
  }
  return row;
}

const numbered = (code: string, seq: number, location = 'JC'): Row => ({
  location_id: id(location),
  doc_year: 2026,
  doc_seq: seq,
  doc_no: `${location}-${code}-2026-${String(seq).padStart(6, '0')}`,
});

const FIXTURE: [string, Row][] = [];
const add = (table: string, key: string | null, row: Row) =>
  FIXTURE.push([table, key === null ? row : { id: id(key), ...row }]);

// Foundation
for (const code of ['HO', 'JC'])
  add('locations', code, {
    code,
    name: code,
    location_type: code === 'HO' ? 'office' : 'factory',
    can_hold_cash: 1,
    status: 'operational',
  });
add('employees', 'owner', { name: 'Test Owner', is_owner: 1, status: 'active' });
add('employees', 'emp', { name: 'Test Employee', is_owner: 0, status: 'active' });
add('accounts', 'staff', { account_type: 'staff', username: 'staff' });
add('accounts', 'boss', {
  account_type: 'owner',
  username: 'owner',
  employee_id: id('owner'),
  pin_hash: 'test-only',
});
add('sessions', 'ses', { account_id: id('staff'), employee_id: id('emp'), token_hash: 't1' });
add('pin_approvals', 'pin', { session_id: id('ses'), requested_by: id('emp') });
add('audit_log', 'aud', {
  account_id: id('staff'),
  employee_id: id('emp'),
  session_id: id('ses'),
  location_id: id('JC'),
  pin_approval_id: id('pin'),
  entity_id: id('x'),
});
add('business_settings', 'set', { setting_key: 'k', value_json: '{}', updated_by: id('owner') });
add('numbering_cases', 'case', { location_id: id('JC'), status: 'open', closed_by: id('owner') });

// Catalog
add('units', 'u', { code: 'PC', name: 'Piece' });
add('product_categories', 'cat', { name: 'Tiles' });
add('product_categories', 'cat2', { name: 'Kerbs', parent_id: id('cat') });
add('items', 'tile', { item_type: 'product', code: 'P1', name: 'Tile', base_unit_id: id('u') });
add('items', 'cem', {
  item_type: 'raw_material',
  code: 'M1',
  name: 'Cement',
  base_unit_id: id('u'),
});
add('products', null, { item_id: id('tile'), category_id: id('cat') });
add('raw_materials', null, { item_id: id('cem') });
add('item_unit_conversions', 'conv', {
  item_id: id('tile'),
  unit_id: id('u'),
  factor_num: 1,
  factor_den: 1,
});
add('item_stock_levels', 'lvl', { item_id: id('tile'), location_id: id('JC') });
add('product_prices', 'price', { location_id: id('HO'), item_id: id('tile'), unit_id: id('u') });

// Parties
add('customers', 'cust', { code: 'C1', name: 'Customer', discount_bps: 0 });
add('customer_phones', 'ph', { customer_id: id('cust'), phone: '000', is_primary: 1 });
add('customer_addresses', 'addr', { customer_id: id('cust'), address: 'a', is_primary: 1 });
add('customer_prices', 'cpr', { customer_id: id('cust'), item_id: id('tile'), unit_id: id('u') });
add('suppliers', 'sup', { code: 'S1', name: 'Supplier' });
add('cash_accounts', 'cash', { location_id: id('HO'), name: 'Cash', account_type: 'cash' });
add('cash_accounts', 'bank', { location_id: id('HO'), name: 'Bank', account_type: 'bank' });
add('workers', 'wrk', { name: 'Worker', location_id: id('JC') });
add('expense_categories', 'ec', { name: 'Fuel' });
add('expense_categories', 'ec2', { name: 'Diesel', parent_id: id('ec') });

// Sales
add('sales_orders', 'so', {
  customer_id: id('cust'),
  status: 'pending',
  fulfilment: 'pickup',
  address_id: id('addr'),
  discount_bps: 0,
  cancelled_by: id('owner'),
});
add('sales_order_items', 'soi', {
  sales_order_id: id('so'),
  line_no: 1,
  item_id: id('tile'),
  unit_id: id('u'),
  qty_milli: 1000,
  base_qty_milli: 1000,
});
const sale = (seq: number): Row => ({
  ...numbered('INV', seq),
  sale_type: 'delivery',
  customer_id: id('cust'),
  fulfilment: 'pickup',
});
add('sales', 's1', {
  ...sale(1),
  sales_order_id: id('so'),
  address_id: id('addr'),
  delivered_confirmed_at: '2026-01-16 09:00:00',
  delivered_confirmed_by: id('emp'),
});
const line = (saleKey: string, lineNo: number): Row => ({
  sale_id: id(saleKey),
  line_no: lineNo,
  supplying_location_id: id('JC'),
  item_id: id('tile'),
  entered_unit_id: id('u'),
  entered_qty_milli: 1000,
  factor_num: 1,
  factor_den: 1,
  base_qty_milli: 1000,
});
add('sale_items', 'si1', { ...line('s1', 1), sales_order_item_id: id('soi') });
add('sale_returns', 'ret', {
  ...numbered('RET', 1),
  sale_id: id('s1'),
  customer_id: id('cust'),
  settlement: 'replacement',
});
add('sales', 's2', { ...sale(2), replacement_for_return_id: id('ret'), replaces_id: id('s1') });
add('sale_items', 'si2', { ...line('s2', 1), replaces_sale_item_id: id('si1') });
add('customer_payments', 'pay', {
  ...numbered('RCP', 1),
  customer_id: id('cust'),
  sales_order_id: id('so'),
  method: 'cash',
  cash_account_id: id('cash'),
  amount_paisa: 10000,
  unallocated_paisa: 10000,
  acknowledged_by: id('owner'),
});
add('customer_payments', 'rcred', {
  ...numbered('RCP', 2),
  customer_id: id('cust'),
  method: 'return_credit',
  sale_return_id: id('ret'),
  amount_paisa: 10000,
});
add('payment_allocations', 'pa', {
  customer_payment_id: id('pay'),
  sale_id: id('s1'),
  amount_paisa: 100,
  status: 'active',
});
add('sale_return_items', 'reti', {
  sale_return_id: id('ret'),
  sale_item_id: id('si1'),
  base_qty_milli: 1000,
  condition: 'sellable',
});
add('customer_refunds', 'cref', {
  customer_id: id('cust'),
  customer_payment_id: id('pay'),
  sales_order_id: id('so'),
  sale_return_id: id('ret'),
  cash_account_id: id('cash'),
  method: 'cash',
  amount_paisa: 100,
  approval_id: id('pin'),
});

// Purchasing
add('purchases', 'pur', { supplier_id: id('sup'), purchase_type: 'purchase' });
add('purchase_items', 'pi', {
  purchase_id: id('pur'),
  line_no: 1,
  line_kind: 'material',
  item_id: id('cem'),
  unit_id: id('u'),
  qty_milli: 1000,
});
add('purchase_items', 'pis', {
  purchase_id: id('pur'),
  line_no: 2,
  line_kind: 'supply',
  expense_category_id: id('ec'),
  qty_milli: 1000,
});
add('purchase_allocations', 'pal', {
  purchase_item_id: id('pi'),
  location_id: id('JC'),
  qty_milli: 1000,
  status: 'active',
  reversed_by: id('owner'),
});
add('purchase_receipts', 'rec', { purchase_id: id('pur'), location_id: id('JC') });
add('purchase_receipt_items', 'reci', {
  purchase_receipt_id: id('rec'),
  purchase_allocation_id: id('pal'),
  qty_milli: 1000,
});
add('supplier_payments', 'spay', {
  supplier_id: id('sup'),
  method: 'bank_transfer',
  cash_account_id: id('bank'),
  amount_paisa: 10000,
  unallocated_paisa: 0,
});
add('supplier_payment_allocations', 'spa', {
  supplier_payment_id: id('spay'),
  purchase_id: id('pur'),
  amount_paisa: 100,
  status: 'active',
});
add('supplier_credit_notes', 'cn', {
  supplier_id: id('sup'),
  purchase_id: id('pur'),
  kind: 'return',
  approval_id: id('pin'),
});
add('supplier_credit_notes', 'cnp', {
  supplier_id: id('sup'),
  purchase_id: id('pur'),
  kind: 'price_reduction',
  purchase_item_id: id('pi'),
});
add('supplier_return_items', 'sri', {
  supplier_credit_note_id: id('cn'),
  purchase_receipt_item_id: id('reci'),
  qty_milli: 1000,
});
add('purchase_receipt_items', 'reci2', {
  purchase_receipt_id: id('rec'),
  purchase_allocation_id: id('pal'),
  qty_milli: 1000,
  replaces_return_item_id: id('sri'),
});
add('supplier_refunds', 'sref', {
  supplier_id: id('sup'),
  supplier_credit_note_id: id('cn'),
  supplier_payment_id: id('spay'),
  purchase_id: id('pur'),
  cash_account_id: id('bank'),
  method: 'bank_transfer',
  amount_paisa: 100,
  approval_id: id('pin'),
});
add('assets', 'ast', {
  asset_type: 'mould',
  name: 'Mould',
  location_id: id('JC'),
  quantity: 1,
  purchase_item_id: id('pi'),
  status: 'in_use',
});

// Production and stock
add('recipes', 'rcp', {
  product_id: id('tile'),
  version: 1,
  batch_output_milli: 1000,
  is_active: 1,
});
add('recipe_items', 'rcpi', {
  recipe_id: id('rcp'),
  raw_material_id: id('cem'),
  qty_per_batch_milli: 1000,
});
add('production_batches', 'pb', {
  ...numbered('PRD', 1),
  product_id: id('tile'),
  recipe_id: id('rcp'),
});
add('production_material_usage', 'pmu', { batch_id: id('pb'), raw_material_id: id('cem') });
add('stock_adjustments', 'adj', {
  ...numbered('ADJ', 1),
  adjustment_type: 'count_correction',
  approval_id: id('pin'),
});
add('stock_adjustment_items', 'adji', {
  stock_adjustment_id: id('adj'),
  line_no: 1,
  item_id: id('tile'),
  delta_qty_milli: 1000,
});

// Expenses and money
add('expenses', 'exp', { category_id: id('ec'), worker_id: id('wrk'), amount_paisa: 10000 });
add('expense_splits', 'spl', { expense_id: id('exp'), location_id: id('JC'), amount_paisa: 10000 });
add('expense_payments', 'epay', {
  cash_account_id: id('cash'),
  method: 'cash',
  amount_paisa: 10000,
});
add('expense_payment_allocations', 'epa', {
  expense_payment_id: id('epay'),
  expense_id: id('exp'),
  amount_paisa: 100,
  status: 'active',
});
add('worker_advance_entries', 'wgiv', {
  worker_id: id('wrk'),
  entry_type: 'given',
  cash_account_id: id('cash'),
  amount_paisa: 100,
});
add('worker_advance_entries', 'wded', {
  worker_id: id('wrk'),
  entry_type: 'deducted_from_wages',
  expense_id: id('exp'),
  amount_paisa: 100,
});
add('loans', 'loan', { direction: 'received', party_name: 'Lender' });
add('money_entries', 'me', {
  cash_account_id: id('bank'),
  entry_type: 'loan_received',
  loan_id: id('loan'),
  amount_paisa: 100,
  approval_id: id('pin'),
});
add('money_transfers', 'mt', {
  ...numbered('COL', 1),
  from_account_id: id('cash'),
  to_account_id: id('bank'),
  amount_paisa: 100,
});

// Ledgers
const movement = (seq: number, key: string, type: string, qty: number, source: Row) =>
  add('stock_movements', key, {
    seq,
    location_id: id('JC'),
    item_id: id('tile'),
    movement_type: type,
    quantity_milli: qty,
    ...source,
  });
movement(1, 'm1', 'purchase_receipt', 1000, { purchase_receipt_item_id: id('reci') });
movement(2, 'm2', 'supplier_return', -1000, { supplier_return_item_id: id('sri') });
movement(3, 'm3', 'production_consume', -1000, { production_material_usage_id: id('pmu') });
movement(4, 'm4', 'production_output', 1000, { production_batch_id: id('pb') });
movement(5, 'm5', 'sale_issue', -1000, { sale_item_id: id('si1') });
movement(6, 'm6', 'sale_return_restock', 1000, { sale_return_item_id: id('reti') });
movement(7, 'm7', 'adjustment_in', 1000, { stock_adjustment_item_id: id('adji') });
movement(8, 'm8', 'reversal', -1000, {
  stock_adjustment_item_id: id('adji'),
  reverses_movement_id: id('m7'),
});
add('stock_balances', null, {
  location_id: id('JC'),
  item_id: id('tile'),
  quantity_milli: 0,
  last_movement_id: id('m8'),
});
add('stock_balances', null, {
  location_id: id('JC'),
  item_id: id('cem'),
  quantity_milli: 0,
  last_movement_id: id('m3'),
});

const cashRow = (key: string, amount: number, source: Row) =>
  add('cash_transactions', key, {
    cash_account_id: id('cash'),
    amount_paisa: amount,
    ...source,
  });
cashRow('t1', 100, { customer_payment_id: id('pay') });
cashRow('t2', -100, { customer_refund_id: id('cref') });
cashRow('t3', -100, { supplier_payment_id: id('spay') });
cashRow('t4', 100, { supplier_refund_id: id('sref') });
cashRow('t5', -100, { expense_payment_id: id('epay') });
cashRow('t6', -100, { worker_advance_entry_id: id('wgiv') });
cashRow('t7', -100, { money_transfer_id: id('mt') });
cashRow('t8', 100, { money_transfer_id: id('mt') });
cashRow('t9', 100, { money_entry_id: id('me') });
cashRow('t10', -100, { money_entry_id: id('me'), reverses_transaction_id: id('t9') });

export async function loadFixture(db: D1Database): Promise<void> {
  const columns = new Map<string, Column[]>();
  const voidable = new Set<string>();
  const statements = [];
  const voided = [];
  for (const [table, row] of FIXTURE) {
    if (!columns.has(table)) columns.set(table, await columnsOf(db, table));
    const cols = columns.get(table)!;
    const full = complete(cols, row);
    statements.push(insert(db, table, full));
    // Each voidable table also gets one voided row that replaces its first row.
    if (cols.some((c) => c.name === 'voided_at') && !voidable.has(table)) {
      voidable.add(table);
      const copy: Row = {
        ...full,
        id: id(`void-${table.slice(0, 20)}`),
        status: 'void',
        idempotency_key: `key-${fresh()}`,
        voided_by: id('owner'),
        void_approval_id: id('pin'),
        voided_at: '2026-01-17 10:00:00',
        void_reason: 'entered by mistake',
        // An invoice has only one replacement, and s1 already has one.
        replaces_id: table === 'sales' ? id('s2') : full.id!,
      };
      if (typeof copy.doc_seq === 'number') {
        copy.doc_seq = 900;
        copy.doc_no = String(copy.doc_no).replace(/\d{6}$/, '000900');
      }
      voided.push(insert(db, table, copy));
    }
  }
  await db.batch([...statements, ...voided]);
}
