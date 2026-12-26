-- Migration 0004: Orders, invoices, customer money and returns.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE sales_orders (
  id TEXT NOT NULL PRIMARY KEY,
  customer_id TEXT NOT NULL,
  order_date TEXT NOT NULL,
  status TEXT NOT NULL,
  fulfilment TEXT NOT NULL,
  address_id TEXT,
  discount_bps INTEGER NOT NULL,
  delivery_charge_paisa INTEGER NOT NULL,
  notes TEXT,
  cancel_reason TEXT,
  cancelled_by TEXT,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_sales_orders__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_sales_orders__order_date_date CHECK (order_date IS date(order_date)),
  CONSTRAINT ck_sales_orders__status_enum CHECK (status IN ('pending', 'in_production', 'ready', 'delivered', 'cancelled')),
  CONSTRAINT ck_sales_orders__fulfilment_enum CHECK (fulfilment IN ('pickup', 'own_transport')),
  CONSTRAINT ck_sales_orders__delivery_charge_paisa_range CHECK (delivery_charge_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales_orders__delivery_charge_paisa_not_negative CHECK (delivery_charge_paisa >= 0),
  CONSTRAINT ck_sales_orders__delivery_charge_paisa_whole_rupees CHECK (delivery_charge_paisa % 100 = 0),
  CONSTRAINT ck_sales_orders__discount_range CHECK (discount_bps BETWEEN 0 AND 10000),
  CONSTRAINT ck_sales_orders__cancel_reason_when_cancelled CHECK (status <> 'cancelled' OR cancel_reason IS NOT NULL),
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT,
  FOREIGN KEY (address_id) REFERENCES customer_addresses (id) ON DELETE RESTRICT,
  FOREIGN KEY (cancelled_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_sales_orders__party_date ON sales_orders (customer_id, order_date);
CREATE INDEX ix_sales_orders__status_date ON sales_orders (status, order_date);
CREATE INDEX ix_sales_orders__address_id ON sales_orders (address_id);

CREATE TABLE sales_order_items (
  id TEXT NOT NULL PRIMARY KEY,
  sales_order_id TEXT NOT NULL,
  line_no INTEGER NOT NULL,
  item_id TEXT NOT NULL,
  unit_id TEXT NOT NULL,
  qty_milli INTEGER NOT NULL,
  base_qty_milli INTEGER NOT NULL,
  unit_price_paisa INTEGER NOT NULL,
  line_discount_paisa INTEGER NOT NULL,
  CONSTRAINT ck_sales_order_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_sales_order_items__qty_milli_range CHECK (qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales_order_items__qty_milli_positive CHECK (qty_milli > 0),
  CONSTRAINT ck_sales_order_items__base_qty_milli_range CHECK (base_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales_order_items__base_qty_milli_positive CHECK (base_qty_milli > 0),
  CONSTRAINT ck_sales_order_items__unit_price_paisa_range CHECK (unit_price_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales_order_items__unit_price_paisa_not_negative CHECK (unit_price_paisa >= 0),
  CONSTRAINT ck_sales_order_items__line_discount_paisa_range CHECK (line_discount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales_order_items__line_discount_paisa_not_negative CHECK (line_discount_paisa >= 0),
  CONSTRAINT ck_sales_order_items__line_discount_paisa_whole_rupees CHECK (line_discount_paisa % 100 = 0),
  FOREIGN KEY (sales_order_id) REFERENCES sales_orders (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES products (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (unit_id) REFERENCES units (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_sales_order_items__sales_order_id ON sales_order_items (sales_order_id);
CREATE INDEX ix_sales_order_items__item_id ON sales_order_items (item_id);
CREATE INDEX ix_sales_order_items__unit_id ON sales_order_items (unit_id);

CREATE TABLE sales (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  doc_year INTEGER,
  doc_seq INTEGER,
  doc_no TEXT,
  sale_type TEXT NOT NULL,
  customer_id TEXT NOT NULL,
  sales_order_id TEXT,
  replacement_for_return_id TEXT,
  sale_date TEXT NOT NULL,
  fulfilment TEXT NOT NULL,
  address_id TEXT,
  vehicle_no TEXT,
  driver_name TEXT,
  delivered_confirmed_at TEXT,
  delivered_confirmed_by TEXT,
  subtotal_paisa INTEGER NOT NULL,
  line_discount_paisa INTEGER NOT NULL,
  invoice_discount_paisa INTEGER NOT NULL,
  delivery_charge_paisa INTEGER NOT NULL,
  total_paisa INTEGER NOT NULL,
  return_adjustment_paisa INTEGER NOT NULL,
  notes TEXT,
  status TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  created_by TEXT NOT NULL,
  session_id TEXT NOT NULL,
  voided_by TEXT,
  void_approval_id TEXT,
  voided_at TEXT,
  void_reason TEXT,
  replaces_id TEXT,
  CONSTRAINT ck_sales__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_sales__sale_type_enum CHECK (sale_type IN ('delivery', 'opening_balance')),
  CONSTRAINT ck_sales__sale_date_date CHECK (sale_date IS date(sale_date)),
  CONSTRAINT ck_sales__fulfilment_enum CHECK (fulfilment IN ('pickup', 'own_transport')),
  CONSTRAINT ck_sales__delivered_confirmed_at_ts CHECK (delivered_confirmed_at IS NULL OR datetime(delivered_confirmed_at) IS NOT NULL),
  CONSTRAINT ck_sales__subtotal_paisa_range CHECK (subtotal_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales__subtotal_paisa_not_negative CHECK (subtotal_paisa >= 0),
  CONSTRAINT ck_sales__subtotal_paisa_whole_rupees CHECK (subtotal_paisa % 100 = 0),
  CONSTRAINT ck_sales__line_discount_paisa_range CHECK (line_discount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales__line_discount_paisa_not_negative CHECK (line_discount_paisa >= 0),
  CONSTRAINT ck_sales__line_discount_paisa_whole_rupees CHECK (line_discount_paisa % 100 = 0),
  CONSTRAINT ck_sales__invoice_discount_paisa_range CHECK (invoice_discount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales__invoice_discount_paisa_not_negative CHECK (invoice_discount_paisa >= 0),
  CONSTRAINT ck_sales__invoice_discount_paisa_whole_rupees CHECK (invoice_discount_paisa % 100 = 0),
  CONSTRAINT ck_sales__delivery_charge_paisa_range CHECK (delivery_charge_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales__delivery_charge_paisa_not_negative CHECK (delivery_charge_paisa >= 0),
  CONSTRAINT ck_sales__delivery_charge_paisa_whole_rupees CHECK (delivery_charge_paisa % 100 = 0),
  CONSTRAINT ck_sales__total_paisa_range CHECK (total_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales__total_paisa_not_negative CHECK (total_paisa >= 0),
  CONSTRAINT ck_sales__total_paisa_whole_rupees CHECK (total_paisa % 100 = 0),
  CONSTRAINT ck_sales__return_adjustment_paisa_range CHECK (return_adjustment_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sales__return_adjustment_paisa_whole_rupees CHECK (return_adjustment_paisa % 100 = 0),
  CONSTRAINT ck_sales__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_sales__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_sales__number_complete CHECK ((doc_year IS NULL) = (doc_seq IS NULL) AND (doc_seq IS NULL) = (doc_no IS NULL)),
  CONSTRAINT ck_sales__number_format CHECK (doc_no IS NULL OR doc_no GLOB '?*-INV-' || doc_year || '-' || printf('%06d', doc_seq)),
  CONSTRAINT ck_sales__number_positive CHECK (doc_seq IS NULL OR doc_seq >= 1),
  CONSTRAINT ck_sales__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_sales__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_sales__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_sales__delivery_has_number CHECK ((sale_type = 'delivery') = (doc_no IS NOT NULL)),
  CONSTRAINT ck_sales__total_identity CHECK (total_paisa = subtotal_paisa - line_discount_paisa - invoice_discount_paisa + delivery_charge_paisa),
  CONSTRAINT ck_sales__adjustment_only_on_replacement CHECK (return_adjustment_paisa = 0 OR replaces_id IS NOT NULL),
  CONSTRAINT ck_sales__delivery_confirmation_complete CHECK ((delivered_confirmed_at IS NULL) = (delivered_confirmed_by IS NULL)),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT,
  FOREIGN KEY (sales_order_id) REFERENCES sales_orders (id) ON DELETE RESTRICT,
  FOREIGN KEY (replacement_for_return_id) REFERENCES sale_returns (id) ON DELETE RESTRICT,
  FOREIGN KEY (address_id) REFERENCES customer_addresses (id) ON DELETE RESTRICT,
  FOREIGN KEY (delivered_confirmed_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES sales (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_sales__idempotency_key ON sales (idempotency_key);
CREATE UNIQUE INDEX ux_sales__number ON sales (location_id, doc_year, doc_seq);
CREATE UNIQUE INDEX ux_sales__doc_no ON sales (doc_no);
CREATE UNIQUE INDEX ux_sales__replaces_id ON sales (replaces_id);
CREATE INDEX ix_sales__location_date ON sales (location_id, sale_date);
CREATE INDEX ix_sales__party_date ON sales (customer_id, sale_date);
CREATE INDEX ix_sales__sales_order_id ON sales (sales_order_id);
CREATE INDEX ix_sales__replacement_for_return_id ON sales (replacement_for_return_id);
CREATE INDEX ix_sales__address_id ON sales (address_id);

CREATE TABLE sale_items (
  id TEXT NOT NULL PRIMARY KEY,
  sale_id TEXT NOT NULL,
  line_no INTEGER NOT NULL,
  sales_order_item_id TEXT,
  replaces_sale_item_id TEXT,
  supplying_location_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  item_description TEXT NOT NULL,
  entered_unit_id TEXT NOT NULL,
  entered_qty_milli INTEGER NOT NULL,
  factor_num INTEGER NOT NULL,
  factor_den INTEGER NOT NULL,
  base_qty_milli INTEGER NOT NULL,
  unit_price_paisa INTEGER NOT NULL,
  gross_paisa INTEGER NOT NULL,
  line_discount_paisa INTEGER NOT NULL,
  invoice_discount_share_paisa INTEGER NOT NULL,
  net_paisa INTEGER NOT NULL,
  CONSTRAINT ck_sale_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_sale_items__entered_qty_milli_range CHECK (entered_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_items__entered_qty_milli_positive CHECK (entered_qty_milli > 0),
  CONSTRAINT ck_sale_items__factor_num_positive CHECK (factor_num > 0),
  CONSTRAINT ck_sale_items__factor_den_positive CHECK (factor_den > 0),
  CONSTRAINT ck_sale_items__base_qty_milli_range CHECK (base_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_items__base_qty_milli_positive CHECK (base_qty_milli > 0),
  CONSTRAINT ck_sale_items__unit_price_paisa_range CHECK (unit_price_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_items__unit_price_paisa_not_negative CHECK (unit_price_paisa >= 0),
  CONSTRAINT ck_sale_items__gross_paisa_range CHECK (gross_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_items__gross_paisa_not_negative CHECK (gross_paisa >= 0),
  CONSTRAINT ck_sale_items__gross_paisa_whole_rupees CHECK (gross_paisa % 100 = 0),
  CONSTRAINT ck_sale_items__line_discount_paisa_range CHECK (line_discount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_items__line_discount_paisa_not_negative CHECK (line_discount_paisa >= 0),
  CONSTRAINT ck_sale_items__line_discount_paisa_whole_rupees CHECK (line_discount_paisa % 100 = 0),
  CONSTRAINT ck_sale_items__invoice_discount_share_paisa_range CHECK (invoice_discount_share_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_items__invoice_discount_share_paisa_not_negative CHECK (invoice_discount_share_paisa >= 0),
  CONSTRAINT ck_sale_items__invoice_discount_share_paisa_whole_rupees CHECK (invoice_discount_share_paisa % 100 = 0),
  CONSTRAINT ck_sale_items__net_paisa_range CHECK (net_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_items__net_paisa_not_negative CHECK (net_paisa >= 0),
  CONSTRAINT ck_sale_items__net_paisa_whole_rupees CHECK (net_paisa % 100 = 0),
  CONSTRAINT ck_sale_items__gross_half_up CHECK (gross_paisa = ((entered_qty_milli * unit_price_paisa + 50000) / 100000) * 100),
  CONSTRAINT ck_sale_items__net_identity CHECK (net_paisa = gross_paisa - line_discount_paisa - invoice_discount_share_paisa),
  FOREIGN KEY (sale_id) REFERENCES sales (id) ON DELETE RESTRICT,
  FOREIGN KEY (sales_order_item_id) REFERENCES sales_order_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_sale_item_id) REFERENCES sale_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (supplying_location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES products (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (entered_unit_id) REFERENCES units (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_sale_items__replaces_sale_item_id ON sale_items (replaces_sale_item_id);
CREATE UNIQUE INDEX ux_sale_items__line ON sale_items (sale_id, line_no);
CREATE INDEX ix_sale_items__sales_order_item_id ON sale_items (sales_order_item_id);
CREATE INDEX ix_sale_items__supplying_location_id ON sale_items (supplying_location_id);
CREATE INDEX ix_sale_items__item_id ON sale_items (item_id);
CREATE INDEX ix_sale_items__entered_unit_id ON sale_items (entered_unit_id);

CREATE TABLE customer_payments (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  doc_year INTEGER,
  doc_seq INTEGER,
  doc_no TEXT,
  customer_id TEXT NOT NULL,
  sales_order_id TEXT,
  sale_return_id TEXT,
  payment_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  method TEXT NOT NULL,
  cash_account_id TEXT,
  reference_no TEXT,
  acknowledged_at TEXT,
  acknowledged_by TEXT,
  unallocated_paisa INTEGER NOT NULL,
  status TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  created_by TEXT NOT NULL,
  session_id TEXT NOT NULL,
  voided_by TEXT,
  void_approval_id TEXT,
  voided_at TEXT,
  void_reason TEXT,
  replaces_id TEXT,
  CONSTRAINT ck_customer_payments__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_customer_payments__payment_date_date CHECK (payment_date IS date(payment_date)),
  CONSTRAINT ck_customer_payments__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_customer_payments__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_customer_payments__method_enum CHECK (method IN ('cash', 'bank_transfer', 'return_credit', 'opening_advance')),
  CONSTRAINT ck_customer_payments__acknowledged_at_ts CHECK (acknowledged_at IS NULL OR datetime(acknowledged_at) IS NOT NULL),
  CONSTRAINT ck_customer_payments__unallocated_paisa_range CHECK (unallocated_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_customer_payments__unallocated_paisa_not_negative CHECK (unallocated_paisa >= 0),
  CONSTRAINT ck_customer_payments__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_customer_payments__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_customer_payments__number_complete CHECK ((doc_year IS NULL) = (doc_seq IS NULL) AND (doc_seq IS NULL) = (doc_no IS NULL)),
  CONSTRAINT ck_customer_payments__number_format CHECK (doc_no IS NULL OR doc_no GLOB '?*-RCP-' || doc_year || '-' || printf('%06d', doc_seq)),
  CONSTRAINT ck_customer_payments__number_positive CHECK (doc_seq IS NULL OR doc_seq >= 1),
  CONSTRAINT ck_customer_payments__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_customer_payments__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_customer_payments__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_customer_payments__opening_has_no_number CHECK ((method = 'opening_advance') = (doc_no IS NULL)),
  CONSTRAINT ck_customer_payments__cash_account_by_method CHECK ((method IN ('cash', 'bank_transfer')) = (cash_account_id IS NOT NULL)),
  CONSTRAINT ck_customer_payments__return_by_method CHECK ((method = 'return_credit') = (sale_return_id IS NOT NULL)),
  CONSTRAINT ck_customer_payments__unallocated_range CHECK (unallocated_paisa <= amount_paisa),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT,
  FOREIGN KEY (sales_order_id) REFERENCES sales_orders (id) ON DELETE RESTRICT,
  FOREIGN KEY (sale_return_id) REFERENCES sale_returns (id) ON DELETE RESTRICT,
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (acknowledged_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES customer_payments (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_customer_payments__idempotency_key ON customer_payments (idempotency_key);
CREATE UNIQUE INDEX ux_customer_payments__number ON customer_payments (location_id, doc_year, doc_seq);
CREATE UNIQUE INDEX ux_customer_payments__doc_no ON customer_payments (doc_no);
CREATE INDEX ix_customer_payments__location_date ON customer_payments (location_id, payment_date);
CREATE INDEX ix_customer_payments__party_date ON customer_payments (customer_id, payment_date);
CREATE INDEX ix_customer_payments__sales_order_id ON customer_payments (sales_order_id);
CREATE INDEX ix_customer_payments__sale_return_id ON customer_payments (sale_return_id);
CREATE INDEX ix_customer_payments__cash_account_id ON customer_payments (cash_account_id);
CREATE INDEX ix_customer_payments__replaces_id ON customer_payments (replaces_id);

CREATE TABLE payment_allocations (
  id TEXT NOT NULL PRIMARY KEY,
  customer_payment_id TEXT NOT NULL,
  sale_id TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  status TEXT NOT NULL,
  reversal_reason TEXT,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_payment_allocations__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_payment_allocations__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_payment_allocations__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_payment_allocations__status_enum CHECK (status IN ('active', 'reversed')),
  FOREIGN KEY (customer_payment_id) REFERENCES customer_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (sale_id) REFERENCES sales (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_payment_allocations__one_active ON payment_allocations (customer_payment_id, sale_id) WHERE status = 'active';
CREATE INDEX ix_payment_allocations__customer_payment_id ON payment_allocations (customer_payment_id);
CREATE INDEX ix_payment_allocations__sale_id ON payment_allocations (sale_id);

CREATE TABLE sale_returns (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  doc_year INTEGER NOT NULL,
  doc_seq INTEGER NOT NULL,
  doc_no TEXT NOT NULL,
  sale_id TEXT NOT NULL,
  customer_id TEXT NOT NULL,
  return_date TEXT NOT NULL,
  settlement TEXT NOT NULL,
  total_paisa INTEGER NOT NULL,
  reason TEXT NOT NULL,
  status TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  created_by TEXT NOT NULL,
  session_id TEXT NOT NULL,
  voided_by TEXT,
  void_approval_id TEXT,
  voided_at TEXT,
  void_reason TEXT,
  replaces_id TEXT,
  CONSTRAINT ck_sale_returns__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_sale_returns__return_date_date CHECK (return_date IS date(return_date)),
  CONSTRAINT ck_sale_returns__settlement_enum CHECK (settlement IN ('refund', 'credit', 'replacement')),
  CONSTRAINT ck_sale_returns__total_paisa_range CHECK (total_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_returns__total_paisa_not_negative CHECK (total_paisa >= 0),
  CONSTRAINT ck_sale_returns__total_paisa_whole_rupees CHECK (total_paisa % 100 = 0),
  CONSTRAINT ck_sale_returns__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_sale_returns__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_sale_returns__number_format CHECK (doc_no IS NULL OR doc_no GLOB '?*-RET-' || doc_year || '-' || printf('%06d', doc_seq)),
  CONSTRAINT ck_sale_returns__number_positive CHECK (doc_seq IS NULL OR doc_seq >= 1),
  CONSTRAINT ck_sale_returns__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_sale_returns__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_sale_returns__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (sale_id) REFERENCES sales (id) ON DELETE RESTRICT,
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES sale_returns (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_sale_returns__idempotency_key ON sale_returns (idempotency_key);
CREATE UNIQUE INDEX ux_sale_returns__number ON sale_returns (location_id, doc_year, doc_seq);
CREATE UNIQUE INDEX ux_sale_returns__doc_no ON sale_returns (doc_no);
CREATE INDEX ix_sale_returns__location_date ON sale_returns (location_id, return_date);
CREATE INDEX ix_sale_returns__party_date ON sale_returns (customer_id, return_date);
CREATE INDEX ix_sale_returns__sale_id ON sale_returns (sale_id);
CREATE INDEX ix_sale_returns__replaces_id ON sale_returns (replaces_id);

CREATE TABLE sale_return_items (
  id TEXT NOT NULL PRIMARY KEY,
  sale_return_id TEXT NOT NULL,
  sale_item_id TEXT NOT NULL,
  base_qty_milli INTEGER NOT NULL,
  credit_paisa INTEGER NOT NULL,
  condition TEXT NOT NULL,
  CONSTRAINT ck_sale_return_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_sale_return_items__base_qty_milli_range CHECK (base_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_return_items__base_qty_milli_positive CHECK (base_qty_milli > 0),
  CONSTRAINT ck_sale_return_items__credit_paisa_range CHECK (credit_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_sale_return_items__credit_paisa_not_negative CHECK (credit_paisa >= 0),
  CONSTRAINT ck_sale_return_items__credit_paisa_whole_rupees CHECK (credit_paisa % 100 = 0),
  CONSTRAINT ck_sale_return_items__condition_enum CHECK (condition IN ('sellable', 'damaged')),
  FOREIGN KEY (sale_return_id) REFERENCES sale_returns (id) ON DELETE RESTRICT,
  FOREIGN KEY (sale_item_id) REFERENCES sale_items (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_sale_return_items__return_line ON sale_return_items (sale_return_id, sale_item_id);
CREATE INDEX ix_sale_return_items__sale_item_id ON sale_return_items (sale_item_id);

CREATE TABLE customer_refunds (
  id TEXT NOT NULL PRIMARY KEY,
  customer_id TEXT NOT NULL,
  customer_payment_id TEXT NOT NULL,
  sales_order_id TEXT,
  sale_return_id TEXT,
  cash_account_id TEXT NOT NULL,
  refund_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  method TEXT NOT NULL,
  reference_no TEXT,
  cheque_state TEXT,
  cheque_state_date TEXT,
  reason TEXT NOT NULL,
  status TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  approval_id TEXT,
  created_by TEXT NOT NULL,
  session_id TEXT NOT NULL,
  voided_by TEXT,
  void_approval_id TEXT,
  voided_at TEXT,
  void_reason TEXT,
  replaces_id TEXT,
  CONSTRAINT ck_customer_refunds__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_customer_refunds__refund_date_date CHECK (refund_date IS date(refund_date)),
  CONSTRAINT ck_customer_refunds__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_customer_refunds__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_customer_refunds__method_enum CHECK (method IN ('cash', 'bank_transfer', 'cheque')),
  CONSTRAINT ck_customer_refunds__cheque_state_enum CHECK (cheque_state IN ('pending', 'cleared', 'bounced')),
  CONSTRAINT ck_customer_refunds__cheque_state_date_date CHECK (cheque_state_date IS date(cheque_state_date)),
  CONSTRAINT ck_customer_refunds__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_customer_refunds__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_customer_refunds__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_customer_refunds__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_customer_refunds__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_customer_refunds__cheque_state_only_cheque CHECK ((method = 'cheque') = (cheque_state IS NOT NULL)),
  CONSTRAINT ck_customer_refunds__cheque_date_only_cheque CHECK (method = 'cheque' OR cheque_state_date IS NULL),
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT,
  FOREIGN KEY (customer_payment_id) REFERENCES customer_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (sales_order_id) REFERENCES sales_orders (id) ON DELETE RESTRICT,
  FOREIGN KEY (sale_return_id) REFERENCES sale_returns (id) ON DELETE RESTRICT,
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES customer_refunds (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_customer_refunds__idempotency_key ON customer_refunds (idempotency_key);
CREATE INDEX ix_customer_refunds__party_date ON customer_refunds (customer_id, refund_date);
CREATE INDEX ix_customer_refunds__customer_payment_id ON customer_refunds (customer_payment_id);
CREATE INDEX ix_customer_refunds__sales_order_id ON customer_refunds (sales_order_id);
CREATE INDEX ix_customer_refunds__sale_return_id ON customer_refunds (sale_return_id);
CREATE INDEX ix_customer_refunds__cash_account_id ON customer_refunds (cash_account_id);
CREATE INDEX ix_customer_refunds__approval_id ON customer_refunds (approval_id);
CREATE INDEX ix_customer_refunds__replaces_id ON customer_refunds (replaces_id);
