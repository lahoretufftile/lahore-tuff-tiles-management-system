-- Migration 0005: Purchases, receipts, supplier money, credit notes and assets.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE purchases (
  id TEXT NOT NULL PRIMARY KEY,
  supplier_id TEXT NOT NULL,
  purchase_type TEXT NOT NULL,
  purchase_date TEXT NOT NULL,
  supplier_ref TEXT,
  total_paisa INTEGER NOT NULL,
  discount_paisa INTEGER NOT NULL,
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
  CONSTRAINT ck_purchases__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_purchases__purchase_type_enum CHECK (purchase_type IN ('purchase', 'opening_balance')),
  CONSTRAINT ck_purchases__purchase_date_date CHECK (purchase_date IS date(purchase_date)),
  CONSTRAINT ck_purchases__total_paisa_range CHECK (total_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchases__total_paisa_not_negative CHECK (total_paisa >= 0),
  CONSTRAINT ck_purchases__discount_paisa_range CHECK (discount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchases__discount_paisa_not_negative CHECK (discount_paisa >= 0),
  CONSTRAINT ck_purchases__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_purchases__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_purchases__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_purchases__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_purchases__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  FOREIGN KEY (supplier_id) REFERENCES suppliers (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES purchases (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_purchases__idempotency_key ON purchases (idempotency_key);
CREATE INDEX ix_purchases__party_date ON purchases (supplier_id, purchase_date);
CREATE INDEX ix_purchases__replaces_id ON purchases (replaces_id);

CREATE TABLE purchase_items (
  id TEXT NOT NULL PRIMARY KEY,
  purchase_id TEXT NOT NULL,
  line_no INTEGER NOT NULL,
  line_kind TEXT NOT NULL,
  item_id TEXT,
  expense_category_id TEXT,
  description TEXT NOT NULL,
  unit_id TEXT,
  qty_milli INTEGER NOT NULL,
  unit_price_paisa INTEGER NOT NULL,
  line_total_paisa INTEGER NOT NULL,
  CONSTRAINT ck_purchase_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_purchase_items__line_kind_enum CHECK (line_kind IN ('material', 'supply', 'asset')),
  CONSTRAINT ck_purchase_items__qty_milli_range CHECK (qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchase_items__qty_milli_positive CHECK (qty_milli > 0),
  CONSTRAINT ck_purchase_items__unit_price_paisa_range CHECK (unit_price_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchase_items__unit_price_paisa_not_negative CHECK (unit_price_paisa >= 0),
  CONSTRAINT ck_purchase_items__line_total_paisa_range CHECK (line_total_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchase_items__line_total_paisa_not_negative CHECK (line_total_paisa >= 0),
  CONSTRAINT ck_purchase_items__columns_for_kind CHECK (CASE line_kind
      WHEN 'material' THEN item_id IS NOT NULL AND unit_id IS NOT NULL AND expense_category_id IS NULL
      WHEN 'supply' THEN item_id IS NULL AND unit_id IS NULL AND expense_category_id IS NOT NULL
      ELSE item_id IS NULL AND unit_id IS NULL AND expense_category_id IS NULL
    END),
  FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES raw_materials (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (expense_category_id) REFERENCES expense_categories (id) ON DELETE RESTRICT,
  FOREIGN KEY (unit_id) REFERENCES units (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_purchase_items__line ON purchase_items (purchase_id, line_no);
CREATE INDEX ix_purchase_items__item_id ON purchase_items (item_id);
CREATE INDEX ix_purchase_items__expense_category_id ON purchase_items (expense_category_id);
CREATE INDEX ix_purchase_items__unit_id ON purchase_items (unit_id);

CREATE TABLE purchase_allocations (
  id TEXT NOT NULL PRIMARY KEY,
  purchase_item_id TEXT NOT NULL,
  location_id TEXT NOT NULL,
  qty_milli INTEGER NOT NULL,
  status TEXT NOT NULL,
  reversal_reason TEXT,
  reversed_by TEXT,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_purchase_allocations__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_purchase_allocations__qty_milli_range CHECK (qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchase_allocations__qty_milli_positive CHECK (qty_milli > 0),
  CONSTRAINT ck_purchase_allocations__status_enum CHECK (status IN ('active', 'closed', 'reversed')),
  CONSTRAINT ck_purchase_allocations__reason_when_not_active CHECK (status = 'active' OR reversal_reason IS NOT NULL),
  FOREIGN KEY (purchase_item_id) REFERENCES purchase_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (reversed_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_purchase_allocations__purchase_item_id ON purchase_allocations (purchase_item_id);
CREATE INDEX ix_purchase_allocations__location_id ON purchase_allocations (location_id);

CREATE TABLE purchase_receipts (
  id TEXT NOT NULL PRIMARY KEY,
  purchase_id TEXT NOT NULL,
  location_id TEXT NOT NULL,
  receipt_date TEXT NOT NULL,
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
  CONSTRAINT ck_purchase_receipts__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_purchase_receipts__receipt_date_date CHECK (receipt_date IS date(receipt_date)),
  CONSTRAINT ck_purchase_receipts__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_purchase_receipts__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_purchase_receipts__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_purchase_receipts__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_purchase_receipts__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE RESTRICT,
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES purchase_receipts (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_purchase_receipts__idempotency_key ON purchase_receipts (idempotency_key);
CREATE INDEX ix_purchase_receipts__location_date ON purchase_receipts (location_id, receipt_date);
CREATE INDEX ix_purchase_receipts__purchase_id ON purchase_receipts (purchase_id);
CREATE INDEX ix_purchase_receipts__replaces_id ON purchase_receipts (replaces_id);

CREATE TABLE purchase_receipt_items (
  id TEXT NOT NULL PRIMARY KEY,
  purchase_receipt_id TEXT NOT NULL,
  purchase_allocation_id TEXT NOT NULL,
  qty_milli INTEGER NOT NULL,
  replaces_return_item_id TEXT,
  value_paisa INTEGER NOT NULL,
  CONSTRAINT ck_purchase_receipt_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_purchase_receipt_items__qty_milli_range CHECK (qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchase_receipt_items__qty_milli_positive CHECK (qty_milli > 0),
  CONSTRAINT ck_purchase_receipt_items__value_paisa_range CHECK (value_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_purchase_receipt_items__value_paisa_not_negative CHECK (value_paisa >= 0),
  FOREIGN KEY (purchase_receipt_id) REFERENCES purchase_receipts (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_allocation_id) REFERENCES purchase_allocations (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_return_item_id) REFERENCES supplier_return_items (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_purchase_receipt_items__purchase_receipt_id ON purchase_receipt_items (purchase_receipt_id);
CREATE INDEX ix_purchase_receipt_items__purchase_allocation_id ON purchase_receipt_items (purchase_allocation_id);
CREATE INDEX ix_purchase_receipt_items__replaces_return_item_id ON purchase_receipt_items (replaces_return_item_id);

CREATE TABLE supplier_payments (
  id TEXT NOT NULL PRIMARY KEY,
  supplier_id TEXT NOT NULL,
  payment_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  method TEXT NOT NULL,
  cash_account_id TEXT,
  reference_no TEXT,
  cheque_state TEXT,
  cheque_state_date TEXT,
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
  CONSTRAINT ck_supplier_payments__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_supplier_payments__payment_date_date CHECK (payment_date IS date(payment_date)),
  CONSTRAINT ck_supplier_payments__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_supplier_payments__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_supplier_payments__method_enum CHECK (method IN ('cash', 'bank_transfer', 'cheque', 'opening_advance')),
  CONSTRAINT ck_supplier_payments__cheque_state_enum CHECK (cheque_state IN ('pending', 'cleared', 'bounced')),
  CONSTRAINT ck_supplier_payments__cheque_state_date_date CHECK (cheque_state_date IS date(cheque_state_date)),
  CONSTRAINT ck_supplier_payments__unallocated_paisa_range CHECK (unallocated_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_supplier_payments__unallocated_paisa_not_negative CHECK (unallocated_paisa >= 0),
  CONSTRAINT ck_supplier_payments__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_supplier_payments__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_supplier_payments__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_supplier_payments__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_supplier_payments__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_supplier_payments__cheque_state_only_cheque CHECK ((method = 'cheque') = (cheque_state IS NOT NULL)),
  CONSTRAINT ck_supplier_payments__cheque_date_only_cheque CHECK (method = 'cheque' OR cheque_state_date IS NULL),
  CONSTRAINT ck_supplier_payments__unallocated_range CHECK (unallocated_paisa <= amount_paisa),
  CONSTRAINT ck_supplier_payments__cash_account_required CHECK (method = 'opening_advance' OR cash_account_id IS NOT NULL),
  FOREIGN KEY (supplier_id) REFERENCES suppliers (id) ON DELETE RESTRICT,
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES supplier_payments (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_supplier_payments__idempotency_key ON supplier_payments (idempotency_key);
CREATE INDEX ix_supplier_payments__party_date ON supplier_payments (supplier_id, payment_date);
CREATE INDEX ix_supplier_payments__cash_account_id ON supplier_payments (cash_account_id);
CREATE INDEX ix_supplier_payments__replaces_id ON supplier_payments (replaces_id);

CREATE TABLE supplier_payment_allocations (
  id TEXT NOT NULL PRIMARY KEY,
  supplier_payment_id TEXT NOT NULL,
  purchase_id TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  status TEXT NOT NULL,
  reversal_reason TEXT,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_supplier_payment_allocations__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_supplier_payment_allocations__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_supplier_payment_allocations__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_supplier_payment_allocations__status_enum CHECK (status IN ('active', 'reversed')),
  FOREIGN KEY (supplier_payment_id) REFERENCES supplier_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_supplier_payment_allocations__one_active ON supplier_payment_allocations (supplier_payment_id, purchase_id) WHERE status = 'active';
CREATE INDEX ix_supplier_payment_allocations__supplier_payment_id ON supplier_payment_allocations (supplier_payment_id);
CREATE INDEX ix_supplier_payment_allocations__purchase_id ON supplier_payment_allocations (purchase_id);

CREATE TABLE supplier_credit_notes (
  id TEXT NOT NULL PRIMARY KEY,
  supplier_id TEXT NOT NULL,
  purchase_id TEXT NOT NULL,
  purchase_item_id TEXT,
  kind TEXT NOT NULL,
  note_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  supplier_ref TEXT,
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
  CONSTRAINT ck_supplier_credit_notes__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_supplier_credit_notes__kind_enum CHECK (kind IN ('return', 'replacement', 'price_reduction')),
  CONSTRAINT ck_supplier_credit_notes__note_date_date CHECK (note_date IS date(note_date)),
  CONSTRAINT ck_supplier_credit_notes__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_supplier_credit_notes__amount_paisa_not_negative CHECK (amount_paisa >= 0),
  CONSTRAINT ck_supplier_credit_notes__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_supplier_credit_notes__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_supplier_credit_notes__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_supplier_credit_notes__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_supplier_credit_notes__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_supplier_credit_notes__replacement_has_no_value CHECK (kind <> 'replacement' OR amount_paisa = 0),
  CONSTRAINT ck_supplier_credit_notes__line_only_for_price_reduction CHECK ((kind = 'price_reduction') = (purchase_item_id IS NOT NULL)),
  FOREIGN KEY (supplier_id) REFERENCES suppliers (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_item_id) REFERENCES purchase_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES supplier_credit_notes (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_supplier_credit_notes__idempotency_key ON supplier_credit_notes (idempotency_key);
CREATE INDEX ix_supplier_credit_notes__party_date ON supplier_credit_notes (supplier_id, note_date);
CREATE INDEX ix_supplier_credit_notes__purchase_id ON supplier_credit_notes (purchase_id);
CREATE INDEX ix_supplier_credit_notes__purchase_item_id ON supplier_credit_notes (purchase_item_id);
CREATE INDEX ix_supplier_credit_notes__approval_id ON supplier_credit_notes (approval_id);
CREATE INDEX ix_supplier_credit_notes__replaces_id ON supplier_credit_notes (replaces_id);

CREATE TABLE supplier_return_items (
  id TEXT NOT NULL PRIMARY KEY,
  supplier_credit_note_id TEXT NOT NULL,
  purchase_receipt_item_id TEXT NOT NULL,
  qty_milli INTEGER NOT NULL,
  CONSTRAINT ck_supplier_return_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_supplier_return_items__qty_milli_range CHECK (qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_supplier_return_items__qty_milli_positive CHECK (qty_milli > 0),
  FOREIGN KEY (supplier_credit_note_id) REFERENCES supplier_credit_notes (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_receipt_item_id) REFERENCES purchase_receipt_items (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_supplier_return_items__supplier_credit_note_id ON supplier_return_items (supplier_credit_note_id);
CREATE INDEX ix_supplier_return_items__purchase_receipt_item_id ON supplier_return_items (purchase_receipt_item_id);

CREATE TABLE supplier_refunds (
  id TEXT NOT NULL PRIMARY KEY,
  supplier_id TEXT NOT NULL,
  supplier_credit_note_id TEXT,
  supplier_payment_id TEXT NOT NULL,
  purchase_id TEXT,
  cash_account_id TEXT NOT NULL,
  refund_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  method TEXT NOT NULL,
  reference_no TEXT,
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
  CONSTRAINT ck_supplier_refunds__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_supplier_refunds__refund_date_date CHECK (refund_date IS date(refund_date)),
  CONSTRAINT ck_supplier_refunds__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_supplier_refunds__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_supplier_refunds__method_enum CHECK (method IN ('cash', 'bank_transfer')),
  CONSTRAINT ck_supplier_refunds__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_supplier_refunds__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_supplier_refunds__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_supplier_refunds__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_supplier_refunds__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_supplier_refunds__note_needs_purchase CHECK (supplier_credit_note_id IS NULL OR purchase_id IS NOT NULL),
  FOREIGN KEY (supplier_id) REFERENCES suppliers (id) ON DELETE RESTRICT,
  FOREIGN KEY (supplier_credit_note_id) REFERENCES supplier_credit_notes (id) ON DELETE RESTRICT,
  FOREIGN KEY (supplier_payment_id) REFERENCES supplier_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_id) REFERENCES purchases (id) ON DELETE RESTRICT,
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES supplier_refunds (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_supplier_refunds__idempotency_key ON supplier_refunds (idempotency_key);
CREATE INDEX ix_supplier_refunds__party_date ON supplier_refunds (supplier_id, refund_date);
CREATE INDEX ix_supplier_refunds__supplier_credit_note_id ON supplier_refunds (supplier_credit_note_id);
CREATE INDEX ix_supplier_refunds__supplier_payment_id ON supplier_refunds (supplier_payment_id);
CREATE INDEX ix_supplier_refunds__purchase_id ON supplier_refunds (purchase_id);
CREATE INDEX ix_supplier_refunds__cash_account_id ON supplier_refunds (cash_account_id);
CREATE INDEX ix_supplier_refunds__approval_id ON supplier_refunds (approval_id);
CREATE INDEX ix_supplier_refunds__replaces_id ON supplier_refunds (replaces_id);

CREATE TABLE assets (
  id TEXT NOT NULL PRIMARY KEY,
  asset_type TEXT NOT NULL,
  name TEXT NOT NULL,
  location_id TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  condition TEXT,
  purchase_item_id TEXT,
  status TEXT NOT NULL,
  notes TEXT,
  CONSTRAINT ck_assets__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_assets__asset_type_enum CHECK (asset_type IN ('machinery', 'mould', 'equipment')),
  CONSTRAINT ck_assets__quantity_positive CHECK (quantity > 0),
  CONSTRAINT ck_assets__status_enum CHECK (status IN ('in_use', 'broken', 'disposed')),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_item_id) REFERENCES purchase_items (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_assets__location_id ON assets (location_id);
CREATE INDEX ix_assets__purchase_item_id ON assets (purchase_item_id);
