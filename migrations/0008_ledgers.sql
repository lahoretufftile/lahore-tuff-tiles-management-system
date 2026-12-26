-- Migration 0008: Stock movements, stock balances and the cash ledger.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE stock_movements (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL UNIQUE,
  location_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  movement_type TEXT NOT NULL,
  quantity_milli INTEGER NOT NULL,
  value_paisa INTEGER,
  movement_date TEXT NOT NULL,
  sale_item_id TEXT,
  sale_return_item_id TEXT,
  purchase_receipt_item_id TEXT,
  supplier_return_item_id TEXT,
  production_batch_id TEXT,
  production_material_usage_id TEXT,
  stock_adjustment_item_id TEXT,
  reverses_movement_id TEXT,
  created_at TEXT NOT NULL,
  CONSTRAINT ck_stock_movements__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_stock_movements__movement_type_enum CHECK (movement_type IN ('purchase_receipt', 'supplier_return', 'production_consume', 'production_wastage', 'production_output', 'sale_issue', 'sale_return_restock', 'adjustment_in', 'adjustment_out', 'opening_balance', 'reversal')),
  CONSTRAINT ck_stock_movements__quantity_milli_range CHECK (quantity_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_stock_movements__value_paisa_range CHECK (value_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_stock_movements__movement_date_date CHECK (movement_date IS date(movement_date)),
  CONSTRAINT ck_stock_movements__created_at_ts CHECK (created_at IS NULL OR datetime(created_at) IS NOT NULL),
  CONSTRAINT ck_stock_movements__exactly_one_source CHECK ((sale_item_id IS NOT NULL) + (sale_return_item_id IS NOT NULL) + (purchase_receipt_item_id IS NOT NULL) + (supplier_return_item_id IS NOT NULL) + (production_batch_id IS NOT NULL) + (production_material_usage_id IS NOT NULL) + (stock_adjustment_item_id IS NOT NULL) = 1),
  CONSTRAINT ck_stock_movements__source_matches_type CHECK (CASE
      WHEN movement_type = 'purchase_receipt' THEN purchase_receipt_item_id IS NOT NULL
      WHEN movement_type = 'supplier_return' THEN supplier_return_item_id IS NOT NULL
      WHEN movement_type IN ('production_consume', 'production_wastage') THEN production_material_usage_id IS NOT NULL
      WHEN movement_type = 'production_output' THEN production_batch_id IS NOT NULL
      WHEN movement_type = 'sale_issue' THEN sale_item_id IS NOT NULL
      WHEN movement_type = 'sale_return_restock' THEN sale_return_item_id IS NOT NULL
      WHEN movement_type IN ('adjustment_in', 'adjustment_out', 'opening_balance') THEN stock_adjustment_item_id IS NOT NULL
      ELSE 1
    END),
  CONSTRAINT ck_stock_movements__quantity_not_zero CHECK (quantity_milli <> 0),
  CONSTRAINT ck_stock_movements__quantity_sign CHECK (CASE
      WHEN movement_type IN ('purchase_receipt', 'production_output', 'sale_return_restock', 'adjustment_in') THEN quantity_milli > 0
      WHEN movement_type IN ('supplier_return', 'production_consume', 'production_wastage', 'sale_issue', 'adjustment_out') THEN quantity_milli < 0
      ELSE 1
    END),
  CONSTRAINT ck_stock_movements__reversal_has_original CHECK ((movement_type = 'reversal') = (reverses_movement_id IS NOT NULL)),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE RESTRICT,
  FOREIGN KEY (sale_item_id) REFERENCES sale_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (sale_return_item_id) REFERENCES sale_return_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (purchase_receipt_item_id) REFERENCES purchase_receipt_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (supplier_return_item_id) REFERENCES supplier_return_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (production_batch_id) REFERENCES production_batches (id) ON DELETE RESTRICT,
  FOREIGN KEY (production_material_usage_id) REFERENCES production_material_usage (id) ON DELETE RESTRICT,
  FOREIGN KEY (stock_adjustment_item_id) REFERENCES stock_adjustment_items (id) ON DELETE RESTRICT,
  FOREIGN KEY (reverses_movement_id) REFERENCES stock_movements (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_stock_movements__reverses_movement_id ON stock_movements (reverses_movement_id);
CREATE UNIQUE INDEX ux_stock_movements__sale_item ON stock_movements (sale_item_id, movement_type) WHERE sale_item_id IS NOT NULL AND reverses_movement_id IS NULL;
CREATE UNIQUE INDEX ux_stock_movements__sale_return_item ON stock_movements (sale_return_item_id, movement_type) WHERE sale_return_item_id IS NOT NULL AND reverses_movement_id IS NULL;
CREATE UNIQUE INDEX ux_stock_movements__purchase_receipt_item ON stock_movements (purchase_receipt_item_id, movement_type) WHERE purchase_receipt_item_id IS NOT NULL AND reverses_movement_id IS NULL;
CREATE UNIQUE INDEX ux_stock_movements__supplier_return_item ON stock_movements (supplier_return_item_id, movement_type) WHERE supplier_return_item_id IS NOT NULL AND reverses_movement_id IS NULL;
CREATE UNIQUE INDEX ux_stock_movements__production_batch ON stock_movements (production_batch_id, movement_type) WHERE production_batch_id IS NOT NULL AND reverses_movement_id IS NULL;
CREATE UNIQUE INDEX ux_stock_movements__production_material_usage ON stock_movements (production_material_usage_id, movement_type) WHERE production_material_usage_id IS NOT NULL AND reverses_movement_id IS NULL;
CREATE UNIQUE INDEX ux_stock_movements__stock_adjustment_item ON stock_movements (stock_adjustment_item_id, movement_type) WHERE stock_adjustment_item_id IS NOT NULL AND reverses_movement_id IS NULL;
CREATE INDEX ix_stock_movements__location_item ON stock_movements (location_id, item_id, seq);
CREATE INDEX ix_stock_movements__location_date ON stock_movements (location_id, movement_date);
CREATE INDEX ix_stock_movements__item_id ON stock_movements (item_id);
CREATE INDEX ix_stock_movements__sale_item_id ON stock_movements (sale_item_id);
CREATE INDEX ix_stock_movements__sale_return_item_id ON stock_movements (sale_return_item_id);
CREATE INDEX ix_stock_movements__purchase_receipt_item_id ON stock_movements (purchase_receipt_item_id);
CREATE INDEX ix_stock_movements__supplier_return_item_id ON stock_movements (supplier_return_item_id);
CREATE INDEX ix_stock_movements__production_batch_id ON stock_movements (production_batch_id);
CREATE INDEX ix_stock_movements__production_material_usage_id ON stock_movements (production_material_usage_id);
CREATE INDEX ix_stock_movements__stock_adjustment_item_id ON stock_movements (stock_adjustment_item_id);

CREATE TABLE stock_balances (
  location_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  quantity_milli INTEGER NOT NULL,
  value_paisa INTEGER,
  last_movement_id TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (location_id, item_id),
  CONSTRAINT ck_stock_balances__quantity_milli_range CHECK (quantity_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_stock_balances__quantity_milli_not_negative CHECK (quantity_milli >= 0),
  CONSTRAINT ck_stock_balances__value_paisa_range CHECK (value_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_stock_balances__value_paisa_not_negative CHECK (value_paisa >= 0),
  CONSTRAINT ck_stock_balances__updated_at_ts CHECK (updated_at IS NULL OR datetime(updated_at) IS NOT NULL),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE RESTRICT,
  FOREIGN KEY (last_movement_id) REFERENCES stock_movements (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_stock_balances__last_movement_id ON stock_balances (last_movement_id);
CREATE INDEX ix_stock_balances__item_id ON stock_balances (item_id);

CREATE TABLE cash_transactions (
  id TEXT NOT NULL PRIMARY KEY,
  cash_account_id TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  txn_date TEXT NOT NULL,
  customer_payment_id TEXT,
  customer_refund_id TEXT,
  supplier_payment_id TEXT,
  supplier_refund_id TEXT,
  expense_payment_id TEXT,
  worker_advance_entry_id TEXT,
  money_transfer_id TEXT,
  money_entry_id TEXT,
  reverses_transaction_id TEXT,
  created_at TEXT NOT NULL,
  CONSTRAINT ck_cash_transactions__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_cash_transactions__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_cash_transactions__txn_date_date CHECK (txn_date IS date(txn_date)),
  CONSTRAINT ck_cash_transactions__created_at_ts CHECK (created_at IS NULL OR datetime(created_at) IS NOT NULL),
  CONSTRAINT ck_cash_transactions__exactly_one_source CHECK ((customer_payment_id IS NOT NULL) + (customer_refund_id IS NOT NULL) + (supplier_payment_id IS NOT NULL) + (supplier_refund_id IS NOT NULL) + (expense_payment_id IS NOT NULL) + (worker_advance_entry_id IS NOT NULL) + (money_transfer_id IS NOT NULL) + (money_entry_id IS NOT NULL) = 1),
  CONSTRAINT ck_cash_transactions__amount_not_zero CHECK (amount_paisa <> 0),
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (customer_payment_id) REFERENCES customer_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (customer_refund_id) REFERENCES customer_refunds (id) ON DELETE RESTRICT,
  FOREIGN KEY (supplier_payment_id) REFERENCES supplier_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (supplier_refund_id) REFERENCES supplier_refunds (id) ON DELETE RESTRICT,
  FOREIGN KEY (expense_payment_id) REFERENCES expense_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (worker_advance_entry_id) REFERENCES worker_advance_entries (id) ON DELETE RESTRICT,
  FOREIGN KEY (money_transfer_id) REFERENCES money_transfers (id) ON DELETE RESTRICT,
  FOREIGN KEY (money_entry_id) REFERENCES money_entries (id) ON DELETE RESTRICT,
  FOREIGN KEY (reverses_transaction_id) REFERENCES cash_transactions (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_cash_transactions__reverses_transaction_id ON cash_transactions (reverses_transaction_id);
CREATE UNIQUE INDEX ux_cash_transactions__customer_payment ON cash_transactions (customer_payment_id) WHERE customer_payment_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE UNIQUE INDEX ux_cash_transactions__customer_refund ON cash_transactions (customer_refund_id) WHERE customer_refund_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE UNIQUE INDEX ux_cash_transactions__supplier_payment ON cash_transactions (supplier_payment_id) WHERE supplier_payment_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE UNIQUE INDEX ux_cash_transactions__supplier_refund ON cash_transactions (supplier_refund_id) WHERE supplier_refund_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE UNIQUE INDEX ux_cash_transactions__expense_payment ON cash_transactions (expense_payment_id) WHERE expense_payment_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE UNIQUE INDEX ux_cash_transactions__worker_advance_entry ON cash_transactions (worker_advance_entry_id) WHERE worker_advance_entry_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE UNIQUE INDEX ux_cash_transactions__money_transfer ON cash_transactions (money_transfer_id, (amount_paisa > 0)) WHERE money_transfer_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE UNIQUE INDEX ux_cash_transactions__money_entry ON cash_transactions (money_entry_id) WHERE money_entry_id IS NOT NULL AND reverses_transaction_id IS NULL;
CREATE INDEX ix_cash_transactions__account_date ON cash_transactions (cash_account_id, txn_date);
CREATE INDEX ix_cash_transactions__customer_payment_id ON cash_transactions (customer_payment_id);
CREATE INDEX ix_cash_transactions__customer_refund_id ON cash_transactions (customer_refund_id);
CREATE INDEX ix_cash_transactions__supplier_payment_id ON cash_transactions (supplier_payment_id);
CREATE INDEX ix_cash_transactions__supplier_refund_id ON cash_transactions (supplier_refund_id);
CREATE INDEX ix_cash_transactions__expense_payment_id ON cash_transactions (expense_payment_id);
CREATE INDEX ix_cash_transactions__worker_advance_entry_id ON cash_transactions (worker_advance_entry_id);
CREATE INDEX ix_cash_transactions__money_transfer_id ON cash_transactions (money_transfer_id);
CREATE INDEX ix_cash_transactions__money_entry_id ON cash_transactions (money_entry_id);
