-- Migration 0006: Recipes, production and stock adjustments.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE recipes (
  id TEXT NOT NULL PRIMARY KEY,
  product_id TEXT NOT NULL,
  version INTEGER NOT NULL,
  batch_output_milli INTEGER NOT NULL,
  is_active INTEGER NOT NULL,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_recipes__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_recipes__batch_output_milli_range CHECK (batch_output_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_recipes__batch_output_milli_positive CHECK (batch_output_milli > 0),
  CONSTRAINT ck_recipes__is_active_bool CHECK (is_active IN (0, 1)),
  FOREIGN KEY (product_id) REFERENCES products (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_recipes__one_active ON recipes (product_id) WHERE is_active = 1;
CREATE INDEX ix_recipes__product_id ON recipes (product_id);

CREATE TABLE recipe_items (
  id TEXT NOT NULL PRIMARY KEY,
  recipe_id TEXT NOT NULL,
  raw_material_id TEXT NOT NULL,
  qty_per_batch_milli INTEGER NOT NULL,
  CONSTRAINT ck_recipe_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_recipe_items__qty_per_batch_milli_range CHECK (qty_per_batch_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_recipe_items__qty_per_batch_milli_positive CHECK (qty_per_batch_milli > 0),
  FOREIGN KEY (recipe_id) REFERENCES recipes (id) ON DELETE RESTRICT,
  FOREIGN KEY (raw_material_id) REFERENCES raw_materials (item_id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_recipe_items__recipe_id ON recipe_items (recipe_id);
CREATE INDEX ix_recipe_items__raw_material_id ON recipe_items (raw_material_id);

CREATE TABLE production_batches (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  doc_year INTEGER NOT NULL,
  doc_seq INTEGER NOT NULL,
  doc_no TEXT NOT NULL,
  batch_date TEXT NOT NULL,
  product_id TEXT NOT NULL,
  recipe_id TEXT NOT NULL,
  good_qty_milli INTEGER NOT NULL,
  damaged_qty_milli INTEGER NOT NULL,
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
  CONSTRAINT ck_production_batches__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_production_batches__batch_date_date CHECK (batch_date IS date(batch_date)),
  CONSTRAINT ck_production_batches__good_qty_milli_range CHECK (good_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_production_batches__good_qty_milli_not_negative CHECK (good_qty_milli >= 0),
  CONSTRAINT ck_production_batches__damaged_qty_milli_range CHECK (damaged_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_production_batches__damaged_qty_milli_not_negative CHECK (damaged_qty_milli >= 0),
  CONSTRAINT ck_production_batches__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_production_batches__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_production_batches__number_format CHECK (doc_no IS NULL OR doc_no GLOB '?*-PRD-' || doc_year || '-' || printf('%06d', doc_seq)),
  CONSTRAINT ck_production_batches__number_positive CHECK (doc_seq IS NULL OR doc_seq >= 1),
  CONSTRAINT ck_production_batches__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_production_batches__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_production_batches__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (product_id) REFERENCES products (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (recipe_id) REFERENCES recipes (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES production_batches (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_production_batches__idempotency_key ON production_batches (idempotency_key);
CREATE UNIQUE INDEX ux_production_batches__number ON production_batches (location_id, doc_year, doc_seq);
CREATE UNIQUE INDEX ux_production_batches__doc_no ON production_batches (doc_no);
CREATE INDEX ix_production_batches__location_date ON production_batches (location_id, batch_date);
CREATE INDEX ix_production_batches__product_id ON production_batches (product_id);
CREATE INDEX ix_production_batches__recipe_id ON production_batches (recipe_id);
CREATE INDEX ix_production_batches__replaces_id ON production_batches (replaces_id);

CREATE TABLE production_material_usage (
  id TEXT NOT NULL PRIMARY KEY,
  batch_id TEXT NOT NULL,
  raw_material_id TEXT NOT NULL,
  expected_qty_milli INTEGER NOT NULL,
  actual_qty_milli INTEGER NOT NULL,
  wasted_qty_milli INTEGER NOT NULL,
  CONSTRAINT ck_production_material_usage__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_production_material_usage__expected_qty_milli_range CHECK (expected_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_production_material_usage__expected_qty_milli_not_negative CHECK (expected_qty_milli >= 0),
  CONSTRAINT ck_production_material_usage__actual_qty_milli_range CHECK (actual_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_production_material_usage__actual_qty_milli_not_negative CHECK (actual_qty_milli >= 0),
  CONSTRAINT ck_production_material_usage__wasted_qty_milli_range CHECK (wasted_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_production_material_usage__wasted_qty_milli_not_negative CHECK (wasted_qty_milli >= 0),
  CONSTRAINT ck_production_material_usage__waste_within_actual CHECK (wasted_qty_milli <= actual_qty_milli),
  FOREIGN KEY (batch_id) REFERENCES production_batches (id) ON DELETE RESTRICT,
  FOREIGN KEY (raw_material_id) REFERENCES raw_materials (item_id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_production_material_usage__batch_id ON production_material_usage (batch_id);
CREATE INDEX ix_production_material_usage__raw_material_id ON production_material_usage (raw_material_id);

CREATE TABLE stock_adjustments (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  doc_year INTEGER,
  doc_seq INTEGER,
  doc_no TEXT,
  adjustment_type TEXT NOT NULL,
  adjustment_date TEXT NOT NULL,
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
  CONSTRAINT ck_stock_adjustments__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_stock_adjustments__adjustment_type_enum CHECK (adjustment_type IN ('opening_balance', 'count_correction', 'damage', 'loss', 'found', 'other')),
  CONSTRAINT ck_stock_adjustments__adjustment_date_date CHECK (adjustment_date IS date(adjustment_date)),
  CONSTRAINT ck_stock_adjustments__status_enum CHECK (status IN ('unsealed', 'posted', 'void')),
  CONSTRAINT ck_stock_adjustments__voided_at_ts CHECK (voided_at IS NULL OR datetime(voided_at) IS NOT NULL),
  CONSTRAINT ck_stock_adjustments__number_complete CHECK ((doc_year IS NULL) = (doc_seq IS NULL) AND (doc_seq IS NULL) = (doc_no IS NULL)),
  CONSTRAINT ck_stock_adjustments__number_format CHECK (doc_no IS NULL OR doc_no GLOB '?*-ADJ-' || doc_year || '-' || printf('%06d', doc_seq)),
  CONSTRAINT ck_stock_adjustments__number_positive CHECK (doc_seq IS NULL OR doc_seq >= 1),
  CONSTRAINT ck_stock_adjustments__voided_by_when_void CHECK ((status = 'void') = (voided_by IS NOT NULL)),
  CONSTRAINT ck_stock_adjustments__voided_at_when_void CHECK ((status = 'void') = (voided_at IS NOT NULL)),
  CONSTRAINT ck_stock_adjustments__void_reason_when_void CHECK (status <> 'void' OR (void_reason IS NOT NULL AND length(trim(void_reason)) >= 5)),
  CONSTRAINT ck_stock_adjustments__opening_has_no_number CHECK ((adjustment_type = 'opening_balance') = (doc_no IS NULL)),
  CONSTRAINT ck_stock_adjustments__approval_to_post CHECK (status = 'unsealed' OR approval_id IS NOT NULL),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (session_id) REFERENCES sessions (id) ON DELETE RESTRICT,
  FOREIGN KEY (voided_by) REFERENCES employees (id) ON DELETE RESTRICT,
  FOREIGN KEY (void_approval_id) REFERENCES pin_approvals (id) ON DELETE RESTRICT,
  FOREIGN KEY (replaces_id) REFERENCES stock_adjustments (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_stock_adjustments__idempotency_key ON stock_adjustments (idempotency_key);
CREATE UNIQUE INDEX ux_stock_adjustments__number ON stock_adjustments (location_id, doc_year, doc_seq);
CREATE UNIQUE INDEX ux_stock_adjustments__doc_no ON stock_adjustments (doc_no);
CREATE INDEX ix_stock_adjustments__location_date ON stock_adjustments (location_id, adjustment_date);
CREATE INDEX ix_stock_adjustments__approval_id ON stock_adjustments (approval_id);
CREATE INDEX ix_stock_adjustments__replaces_id ON stock_adjustments (replaces_id);

CREATE TABLE stock_adjustment_items (
  id TEXT NOT NULL PRIMARY KEY,
  stock_adjustment_id TEXT NOT NULL,
  line_no INTEGER NOT NULL,
  item_id TEXT NOT NULL,
  counted_qty_milli INTEGER,
  delta_qty_milli INTEGER NOT NULL,
  unit_cost_paisa INTEGER,
  CONSTRAINT ck_stock_adjustment_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_stock_adjustment_items__counted_qty_milli_range CHECK (counted_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_stock_adjustment_items__counted_qty_milli_not_negative CHECK (counted_qty_milli >= 0),
  CONSTRAINT ck_stock_adjustment_items__delta_qty_milli_range CHECK (delta_qty_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_stock_adjustment_items__unit_cost_paisa_range CHECK (unit_cost_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_stock_adjustment_items__unit_cost_paisa_not_negative CHECK (unit_cost_paisa >= 0),
  CONSTRAINT ck_stock_adjustment_items__delta_not_zero CHECK (delta_qty_milli <> 0),
  FOREIGN KEY (stock_adjustment_id) REFERENCES stock_adjustments (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_stock_adjustment_items__stock_adjustment_id ON stock_adjustment_items (stock_adjustment_id);
CREATE INDEX ix_stock_adjustment_items__item_id ON stock_adjustment_items (item_id);
