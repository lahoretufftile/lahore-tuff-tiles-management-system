-- Migration 0007: Expenses, worker advances, loans, money entries and transfers.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE expenses (
  id TEXT NOT NULL PRIMARY KEY,
  category_id TEXT NOT NULL,
  expense_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  payee TEXT,
  worker_id TEXT,
  description TEXT NOT NULL,
  receipt_ref TEXT,
  status TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  created_by TEXT NOT NULL,
  session_id TEXT NOT NULL,
  voided_by TEXT,
  void_approval_id TEXT,
  voided_at TEXT,
  void_reason TEXT,
  replaces_id TEXT,
  CONSTRAINT ck_expenses__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_expenses__expense_date_date CHECK (expense_date IS date(expense_date)),
  CONSTRAINT ck_expenses__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_expenses__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_expenses__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_expenses__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_expenses__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_expenses__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_expenses__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  FOREIGN KEY (category_id) REFERENCES expense_categories (id) ON DELETE RESTRICT,
  FOREIGN KEY (worker_id) REFERENCES workers (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES expenses (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_expenses__idempotency_key ON expenses (idempotency_key);
CREATE INDEX ix_expenses__date ON expenses (expense_date);
CREATE INDEX ix_expenses__category_id ON expenses (category_id);
CREATE INDEX ix_expenses__worker_id ON expenses (worker_id);
CREATE INDEX ix_expenses__replaces_id ON expenses (replaces_id);

CREATE TABLE expense_splits (
  id TEXT NOT NULL PRIMARY KEY,
  expense_id TEXT NOT NULL,
  location_id TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  CONSTRAINT ck_expense_splits__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_expense_splits__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_expense_splits__amount_paisa_positive CHECK (amount_paisa > 0),
  FOREIGN KEY (expense_id) REFERENCES expenses (id) ON DELETE RESTRICT,
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_expense_splits__expense_location ON expense_splits (expense_id, location_id);
CREATE INDEX ix_expense_splits__location_id ON expense_splits (location_id);

CREATE TABLE expense_payments (
  id TEXT NOT NULL PRIMARY KEY,
  cash_account_id TEXT NOT NULL,
  payment_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  method TEXT NOT NULL,
  reference_no TEXT,
  cheque_state TEXT,
  cheque_state_date TEXT,
  status TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  created_by TEXT NOT NULL,
  session_id TEXT NOT NULL,
  voided_by TEXT,
  void_approval_id TEXT,
  voided_at TEXT,
  void_reason TEXT,
  replaces_id TEXT,
  CONSTRAINT ck_expense_payments__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_expense_payments__payment_date_date CHECK (payment_date IS date(payment_date)),
  CONSTRAINT ck_expense_payments__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_expense_payments__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_expense_payments__method_enum CHECK (method IN ('cash', 'bank_transfer', 'cheque')),
  CONSTRAINT ck_expense_payments__cheque_state_enum CHECK (cheque_state IN ('pending', 'cleared', 'bounced')),
  CONSTRAINT ck_expense_payments__cheque_state_date_date CHECK (cheque_state_date IS date(cheque_state_date)),
  CONSTRAINT ck_expense_payments__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_expense_payments__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_expense_payments__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_expense_payments__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_expense_payments__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_expense_payments__cheque_state_only_cheque CHECK ((method = 'cheque') = (cheque_state IS NOT NULL)),
  CONSTRAINT ck_expense_payments__cheque_date_only_cheque CHECK (method = 'cheque' OR cheque_state_date IS NULL),
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES expense_payments (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_expense_payments__idempotency_key ON expense_payments (idempotency_key);
CREATE INDEX ix_expense_payments__cash_account_id ON expense_payments (cash_account_id);
CREATE INDEX ix_expense_payments__replaces_id ON expense_payments (replaces_id);

CREATE TABLE expense_payment_allocations (
  id TEXT NOT NULL PRIMARY KEY,
  expense_payment_id TEXT NOT NULL,
  expense_id TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  status TEXT NOT NULL,
  reversal_reason TEXT,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_expense_payment_allocations__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_expense_payment_allocations__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_expense_payment_allocations__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_expense_payment_allocations__status_enum CHECK (status IN ('active', 'reversed')),
  FOREIGN KEY (expense_payment_id) REFERENCES expense_payments (id) ON DELETE RESTRICT,
  FOREIGN KEY (expense_id) REFERENCES expenses (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_expense_payment_allocations__one_active ON expense_payment_allocations (expense_payment_id, expense_id) WHERE status = 'active';
CREATE INDEX ix_expense_payment_allocations__expense_payment_id ON expense_payment_allocations (expense_payment_id);
CREATE INDEX ix_expense_payment_allocations__expense_id ON expense_payment_allocations (expense_id);

CREATE TABLE worker_advance_entries (
  id TEXT NOT NULL PRIMARY KEY,
  worker_id TEXT NOT NULL,
  entry_date TEXT NOT NULL,
  entry_type TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  cash_account_id TEXT,
  expense_id TEXT,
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
  CONSTRAINT ck_worker_advance_entries__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_worker_advance_entries__entry_date_date CHECK (entry_date IS date(entry_date)),
  CONSTRAINT ck_worker_advance_entries__entry_type_enum CHECK (entry_type IN ('opening', 'given', 'repaid', 'deducted_from_wages')),
  CONSTRAINT ck_worker_advance_entries__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_worker_advance_entries__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_worker_advance_entries__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_worker_advance_entries__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_worker_advance_entries__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_worker_advance_entries__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_worker_advance_entries__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_worker_advance_entries__cash_account_by_type CHECK ((entry_type IN ('given', 'repaid')) = (cash_account_id IS NOT NULL)),
  CONSTRAINT ck_worker_advance_entries__expense_only_for_deduction CHECK (entry_type = 'deducted_from_wages' OR expense_id IS NULL),
  FOREIGN KEY (worker_id) REFERENCES workers (id) ON DELETE RESTRICT,
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (expense_id) REFERENCES expenses (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES worker_advance_entries (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_worker_advance_entries__idempotency_key ON worker_advance_entries (idempotency_key);
CREATE INDEX ix_worker_advance_entries__party_date ON worker_advance_entries (worker_id, entry_date);
CREATE INDEX ix_worker_advance_entries__cash_account_id ON worker_advance_entries (cash_account_id);
CREATE INDEX ix_worker_advance_entries__expense_id ON worker_advance_entries (expense_id);
CREATE INDEX ix_worker_advance_entries__replaces_id ON worker_advance_entries (replaces_id);

CREATE TABLE loans (
  id TEXT NOT NULL PRIMARY KEY,
  direction TEXT NOT NULL,
  party_name TEXT NOT NULL,
  notes TEXT,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_loans__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_loans__direction_enum CHECK (direction IN ('received', 'given')),
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;

CREATE TABLE money_entries (
  id TEXT NOT NULL PRIMARY KEY,
  cash_account_id TEXT,
  entry_type TEXT NOT NULL,
  loan_id TEXT,
  entry_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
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
  CONSTRAINT ck_money_entries__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_money_entries__entry_type_enum CHECK (entry_type IN ('opening_balance', 'owner_withdrawal', 'owner_deposit', 'loan_received', 'loan_repaid', 'loan_given', 'loan_returned', 'opening_loan')),
  CONSTRAINT ck_money_entries__entry_date_date CHECK (entry_date IS date(entry_date)),
  CONSTRAINT ck_money_entries__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_money_entries__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_money_entries__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_money_entries__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_money_entries__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_money_entries__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_money_entries__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_money_entries__cash_account_unless_opening_loan CHECK (entry_type = 'opening_loan' OR cash_account_id IS NOT NULL),
  CONSTRAINT ck_money_entries__loan_for_loan_types CHECK ((entry_type IN ('loan_received', 'loan_repaid', 'loan_given', 'loan_returned', 'opening_loan')) = (loan_id IS NOT NULL)),
  FOREIGN KEY (cash_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (loan_id) REFERENCES loans (id) ON DELETE RESTRICT,
  FOREIGN KEY (approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES money_entries (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_money_entries__idempotency_key ON money_entries (idempotency_key);
CREATE INDEX ix_money_entries__account_date ON money_entries (cash_account_id, entry_date);
CREATE INDEX ix_money_entries__loan_id ON money_entries (loan_id);
CREATE INDEX ix_money_entries__approval_id ON money_entries (approval_id);
CREATE INDEX ix_money_entries__replaces_id ON money_entries (replaces_id);

CREATE TABLE money_transfers (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  doc_year INTEGER,
  doc_seq INTEGER,
  doc_no TEXT,
  from_account_id TEXT NOT NULL,
  to_account_id TEXT NOT NULL,
  transfer_date TEXT NOT NULL,
  amount_paisa INTEGER NOT NULL,
  reference_no TEXT,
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
  CONSTRAINT ck_money_transfers__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_money_transfers__transfer_date_date CHECK (transfer_date IS date(transfer_date)),
  CONSTRAINT ck_money_transfers__amount_paisa_range CHECK (amount_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_money_transfers__amount_paisa_positive CHECK (amount_paisa > 0),
  CONSTRAINT ck_money_transfers__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_money_transfers__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_money_transfers__number_complete CHECK ((doc_year IS NULL) = (doc_seq IS NULL) AND (doc_seq IS NULL) = (doc_no IS NULL)),
  CONSTRAINT ck_money_transfers__number_format CHECK (doc_no IS NULL OR doc_no GLOB '?*-COL-' || doc_year || '-' || printf('%06d', doc_seq)),
  CONSTRAINT ck_money_transfers__number_positive CHECK (doc_seq IS NULL OR doc_seq >= 1),
  CONSTRAINT ck_money_transfers__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_money_transfers__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_money_transfers__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_money_transfers__accounts_differ CHECK (from_account_id <> to_account_id),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (from_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (to_account_id) REFERENCES cash_accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES money_transfers (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_money_transfers__idempotency_key ON money_transfers (idempotency_key);
CREATE UNIQUE INDEX ux_money_transfers__number ON money_transfers (location_id, doc_year, doc_seq);
CREATE UNIQUE INDEX ux_money_transfers__doc_no ON money_transfers (doc_no);
CREATE INDEX ix_money_transfers__location_date ON money_transfers (location_id, transfer_date);
CREATE INDEX ix_money_transfers__from_account_id ON money_transfers (from_account_id);
CREATE INDEX ix_money_transfers__to_account_id ON money_transfers (to_account_id);
CREATE INDEX ix_money_transfers__replaces_id ON money_transfers (replaces_id);
