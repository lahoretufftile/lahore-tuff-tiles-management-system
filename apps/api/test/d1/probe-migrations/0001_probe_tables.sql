-- THROWAWAY PROBE TABLES for the Stage A go/no-go checks.
-- They are NOT the Lahore Tuff Tiles schema and must never be applied to a real database.
-- The text "a; b" and END inside this comment must not split statements.

CREATE TABLE p_location (id TEXT PRIMARY KEY, code TEXT NOT NULL UNIQUE);

-- A circle like sales <-> sale_returns: p_sale refers to a table created after it.
CREATE TABLE p_sale (
  id TEXT PRIMARY KEY,
  replacement_for_return_id TEXT REFERENCES p_return (id) ON DELETE RESTRICT,
  replaces_id TEXT UNIQUE REFERENCES p_sale (id) ON DELETE RESTRICT
);

CREATE TABLE p_return (
  id TEXT PRIMARY KEY,
  sale_id TEXT NOT NULL REFERENCES p_sale (id) ON DELETE RESTRICT
);

-- A sealed, numbered document.
CREATE TABLE p_doc (
  id TEXT PRIMARY KEY,
  location_id TEXT NOT NULL REFERENCES p_location (id) ON DELETE RESTRICT,
  doc_year INTEGER NOT NULL,
  doc_seq INTEGER NOT NULL,
  total_paisa INTEGER NOT NULL
    CHECK (typeof(total_paisa) = 'integer' AND total_paisa >= 0 AND total_paisa % 100 = 0),
  status TEXT NOT NULL DEFAULT 'unsealed' CHECK (status IN ('unsealed', 'posted', 'void')),
  note TEXT NOT NULL DEFAULT 'a; b END',
  idempotency_key TEXT NOT NULL UNIQUE,
  UNIQUE (location_id, doc_year, doc_seq)
);

CREATE TABLE p_line (
  id TEXT PRIMARY KEY,
  doc_id TEXT NOT NULL REFERENCES p_doc (id) ON DELETE RESTRICT,
  item TEXT NOT NULL,
  qty INTEGER NOT NULL CHECK (qty > 0),
  amount_paisa INTEGER NOT NULL CHECK (amount_paisa >= 0)
);

CREATE TABLE p_balance (item TEXT PRIMARY KEY, qty INTEGER NOT NULL CHECK (qty >= 0));

CREATE TABLE p_movement (
  seq INTEGER PRIMARY KEY,
  item TEXT NOT NULL,
  qty INTEGER NOT NULL CHECK (qty <> 0),
  line_id TEXT UNIQUE REFERENCES p_line (id) ON DELETE RESTRICT
);

CREATE TABLE p_audit (seq INTEGER PRIMARY KEY, entity_id TEXT NOT NULL, action TEXT NOT NULL);

CREATE TABLE p_alloc (
  id TEXT PRIMARY KEY,
  payment TEXT NOT NULL,
  target TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('active', 'reversed'))
);

CREATE UNIQUE INDEX p_alloc_one_active ON p_alloc (payment, target) WHERE status = 'active';
