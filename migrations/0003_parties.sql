-- Migration 0003: Customers, suppliers, cash accounts, workers, expense categories.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE customers (
  id TEXT NOT NULL PRIMARY KEY,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  discount_bps INTEGER NOT NULL,
  is_walk_in INTEGER NOT NULL,
  notes TEXT,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_customers__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_customers__is_walk_in_bool CHECK (is_walk_in IN (0, 1)),
  CONSTRAINT ck_customers__is_active_bool CHECK (is_active IN (0, 1)),
  CONSTRAINT ck_customers__discount_range CHECK (discount_bps BETWEEN 0 AND 10000)
) STRICT;
CREATE UNIQUE INDEX ux_customers__code ON customers (code);

CREATE TABLE customer_phones (
  id TEXT NOT NULL PRIMARY KEY,
  customer_id TEXT NOT NULL,
  phone TEXT NOT NULL,
  label TEXT,
  is_primary INTEGER NOT NULL,
  CONSTRAINT ck_customer_phones__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_customer_phones__is_primary_bool CHECK (is_primary IN (0, 1)),
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_customer_phones__one_primary ON customer_phones (customer_id) WHERE is_primary = 1;
CREATE INDEX ix_customer_phones__customer_id ON customer_phones (customer_id);

CREATE TABLE customer_addresses (
  id TEXT NOT NULL PRIMARY KEY,
  customer_id TEXT NOT NULL,
  address TEXT NOT NULL,
  city TEXT,
  is_primary INTEGER NOT NULL,
  CONSTRAINT ck_customer_addresses__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_customer_addresses__is_primary_bool CHECK (is_primary IN (0, 1)),
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_customer_addresses__one_primary ON customer_addresses (customer_id) WHERE is_primary = 1;
CREATE INDEX ix_customer_addresses__customer_id ON customer_addresses (customer_id);

CREATE TABLE customer_prices (
  id TEXT NOT NULL PRIMARY KEY,
  customer_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  unit_id TEXT NOT NULL,
  unit_price_paisa INTEGER NOT NULL,
  effective_from TEXT NOT NULL,
  created_at TEXT NOT NULL,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_customer_prices__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_customer_prices__unit_price_paisa_range CHECK (unit_price_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_customer_prices__unit_price_paisa_not_negative CHECK (unit_price_paisa >= 0),
  CONSTRAINT ck_customer_prices__effective_from_date CHECK (effective_from IS date(effective_from)),
  CONSTRAINT ck_customer_prices__created_at_ts CHECK (created_at IS NULL OR datetime(created_at) IS NOT NULL),
  FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES products (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (unit_id) REFERENCES units (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_customer_prices__price ON customer_prices (customer_id, item_id, effective_from);
CREATE INDEX ix_customer_prices__item_id ON customer_prices (item_id);
CREATE INDEX ix_customer_prices__unit_id ON customer_prices (unit_id);

CREATE TABLE suppliers (
  id TEXT NOT NULL PRIMARY KEY,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  contact_person TEXT,
  phone TEXT,
  address TEXT,
  credit_limit_paisa INTEGER,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_suppliers__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_suppliers__credit_limit_paisa_range CHECK (credit_limit_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_suppliers__credit_limit_paisa_not_negative CHECK (credit_limit_paisa >= 0),
  CONSTRAINT ck_suppliers__is_active_bool CHECK (is_active IN (0, 1))
) STRICT;
CREATE UNIQUE INDEX ux_suppliers__code ON suppliers (code);

CREATE TABLE cash_accounts (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  name TEXT NOT NULL,
  account_type TEXT NOT NULL,
  account_label TEXT,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_cash_accounts__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_cash_accounts__account_type_enum CHECK (account_type IN ('cash', 'bank')),
  CONSTRAINT ck_cash_accounts__is_active_bool CHECK (is_active IN (0, 1)),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_cash_accounts__location_id ON cash_accounts (location_id);

CREATE TABLE workers (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  location_id TEXT,
  phone TEXT,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_workers__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_workers__is_active_bool CHECK (is_active IN (0, 1)),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_workers__location_id ON workers (location_id);

CREATE TABLE expense_categories (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  parent_id TEXT,
  is_production INTEGER NOT NULL,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_expense_categories__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_expense_categories__is_production_bool CHECK (is_production IN (0, 1)),
  CONSTRAINT ck_expense_categories__is_active_bool CHECK (is_active IN (0, 1)),
  FOREIGN KEY (parent_id) REFERENCES expense_categories (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_expense_categories__parent_id ON expense_categories (parent_id);
