-- Migration 0001: Foundation and access.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE locations (
  id TEXT NOT NULL PRIMARY KEY,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  location_type TEXT NOT NULL,
  can_hold_stock INTEGER NOT NULL,
  can_produce INTEGER NOT NULL,
  can_hold_cash INTEGER NOT NULL,
  status TEXT NOT NULL,
  address TEXT,
  phone TEXT,
  CONSTRAINT ck_locations__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_locations__can_hold_stock_bool CHECK (can_hold_stock IN (0, 1)),
  CONSTRAINT ck_locations__can_produce_bool CHECK (can_produce IN (0, 1)),
  CONSTRAINT ck_locations__can_hold_cash_bool CHECK (can_hold_cash IN (0, 1)),
  CONSTRAINT ck_locations__status_enum CHECK (status IN ('planned', 'operational', 'closed'))
) STRICT;
CREATE UNIQUE INDEX ux_locations__code ON locations (code);

CREATE TABLE employees (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  job_title TEXT,
  is_owner INTEGER NOT NULL,
  status TEXT NOT NULL,
  CONSTRAINT ck_employees__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_employees__is_owner_bool CHECK (is_owner IN (0, 1)),
  CONSTRAINT ck_employees__status_enum CHECK (status IN ('active', 'left', 'removed'))
) STRICT;
CREATE UNIQUE INDEX ux_employees__one_owner ON employees (is_owner) WHERE is_owner = 1;

CREATE TABLE accounts (
  id TEXT NOT NULL PRIMARY KEY,
  account_type TEXT NOT NULL,
  username TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  password_algo TEXT NOT NULL,
  employee_id TEXT,
  pin_hash TEXT,
  failed_login_count INTEGER NOT NULL,
  failed_pin_count INTEGER NOT NULL,
  locked_until TEXT,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_accounts__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_accounts__account_type_enum CHECK (account_type IN ('staff', 'owner')),
  CONSTRAINT ck_accounts__failed_login_count_not_negative CHECK (failed_login_count >= 0),
  CONSTRAINT ck_accounts__failed_pin_count_not_negative CHECK (failed_pin_count >= 0),
  CONSTRAINT ck_accounts__locked_until_ts CHECK (locked_until IS NULL OR datetime(locked_until) IS NOT NULL),
  CONSTRAINT ck_accounts__is_active_bool CHECK (is_active IN (0, 1)),
  CONSTRAINT ck_accounts__staff_has_no_owner_fields CHECK (account_type = 'owner' OR (employee_id IS NULL AND pin_hash IS NULL)),
  FOREIGN KEY (employee_id) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_accounts__account_type ON accounts (account_type);
CREATE UNIQUE INDEX ux_accounts__username ON accounts (username);
CREATE INDEX ix_accounts__employee_id ON accounts (employee_id);

CREATE TABLE sessions (
  id TEXT NOT NULL PRIMARY KEY,
  account_id TEXT NOT NULL,
  employee_id TEXT,
  token_hash TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  revoked_at TEXT,
  user_agent TEXT,
  CONSTRAINT ck_sessions__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_sessions__created_at_ts CHECK (created_at IS NULL OR datetime(created_at) IS NOT NULL),
  CONSTRAINT ck_sessions__expires_at_ts CHECK (expires_at IS NULL OR datetime(expires_at) IS NOT NULL),
  CONSTRAINT ck_sessions__revoked_at_ts CHECK (revoked_at IS NULL OR datetime(revoked_at) IS NOT NULL),
  FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (employee_id) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_sessions__token_hash ON sessions (token_hash);
CREATE INDEX ix_sessions__account_id ON sessions (account_id);
CREATE INDEX ix_sessions__employee_id ON sessions (employee_id);

CREATE TABLE pin_approvals (
  id TEXT NOT NULL PRIMARY KEY,
  session_id TEXT NOT NULL,
  requested_by TEXT NOT NULL,
  action_key TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  reason TEXT NOT NULL,
  approved_at TEXT NOT NULL,
  consumed_at TEXT,
  CONSTRAINT ck_pin_approvals__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_pin_approvals__approved_at_ts CHECK (approved_at IS NULL OR datetime(approved_at) IS NOT NULL),
  CONSTRAINT ck_pin_approvals__consumed_at_ts CHECK (consumed_at IS NULL OR datetime(consumed_at) IS NOT NULL),
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (requested_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;

CREATE TABLE audit_log (
  id TEXT NOT NULL PRIMARY KEY,
  occurred_at TEXT NOT NULL,
  account_id TEXT,
  employee_id TEXT,
  session_id TEXT,
  location_id TEXT,
  pin_approval_id TEXT,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  summary TEXT NOT NULL,
  reason TEXT,
  before_json TEXT,
  after_json TEXT,
  CONSTRAINT ck_audit_log__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_audit_log__occurred_at_ts CHECK (occurred_at IS NULL OR datetime(occurred_at) IS NOT NULL),
  FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE RESTRICT,
  FOREIGN KEY (employee_id) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (pin_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_audit_log__entity ON audit_log (entity_type, entity_id);
CREATE INDEX ix_audit_log__time ON audit_log (occurred_at);
CREATE INDEX ix_audit_log__account_id ON audit_log (account_id);
CREATE INDEX ix_audit_log__employee_id ON audit_log (employee_id);
CREATE INDEX ix_audit_log__location_id ON audit_log (location_id);
CREATE INDEX ix_audit_log__pin_approval_id ON audit_log (pin_approval_id);

CREATE TABLE business_settings (
  id TEXT NOT NULL PRIMARY KEY,
  setting_key TEXT NOT NULL,
  value_json TEXT NOT NULL,
  updated_by TEXT NOT NULL,
  CONSTRAINT ck_business_settings__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_business_settings__value_is_json CHECK (json_valid(value_json)),
  FOREIGN KEY (updated_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_business_settings__setting_key ON business_settings (setting_key);

CREATE TABLE numbering_cases (
  id TEXT NOT NULL PRIMARY KEY,
  table_name TEXT NOT NULL,
  location_id TEXT NOT NULL,
  doc_year INTEGER NOT NULL,
  doc_seq INTEGER NOT NULL,
  detected_at TEXT NOT NULL,
  status TEXT NOT NULL,
  explanation TEXT,
  closed_by TEXT,
  CONSTRAINT ck_numbering_cases__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_numbering_cases__detected_at_ts CHECK (detected_at IS NULL OR datetime(detected_at) IS NOT NULL),
  CONSTRAINT ck_numbering_cases__status_enum CHECK (status IN ('open', 'closed')),
  CONSTRAINT ck_numbering_cases__explanation_to_close CHECK (status <> 'closed' OR explanation IS NOT NULL),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (closed_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_numbering_cases__location_id ON numbering_cases (location_id);
