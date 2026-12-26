-- Migration 0002: Catalog and prices.
-- Source of truth: docs/phase-1/tables.md. Tables, constraints and indexes only; triggers come later.
-- Money is whole paisa and quantity is thousandths, both INTEGER. No cascading deletes.

CREATE TABLE units (
  id TEXT NOT NULL PRIMARY KEY,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_units__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_units__is_active_bool CHECK (is_active IN (0, 1))
) STRICT;
CREATE UNIQUE INDEX ux_units__code ON units (code);

CREATE TABLE product_categories (
  id TEXT NOT NULL PRIMARY KEY,
  name TEXT NOT NULL,
  parent_id TEXT,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_product_categories__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_product_categories__is_active_bool CHECK (is_active IN (0, 1)),
  FOREIGN KEY (parent_id) REFERENCES product_categories (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_product_categories__parent_id ON product_categories (parent_id);

CREATE TABLE items (
  id TEXT NOT NULL PRIMARY KEY,
  item_type TEXT NOT NULL,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  base_unit_id TEXT NOT NULL,
  is_active INTEGER NOT NULL,
  CONSTRAINT ck_items__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_items__item_type_enum CHECK (item_type IN ('product', 'raw_material')),
  CONSTRAINT ck_items__is_active_bool CHECK (is_active IN (0, 1)),
  FOREIGN KEY (base_unit_id) REFERENCES units (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_items__code ON items (code);
CREATE INDEX ix_items__base_unit_id ON items (base_unit_id);

CREATE TABLE products (
  item_id TEXT NOT NULL PRIMARY KEY,
  category_id TEXT NOT NULL,
  design TEXT,
  shape TEXT,
  size TEXT,
  thickness_mm INTEGER,
  colour TEXT,
  description TEXT,
  FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE RESTRICT,
  FOREIGN KEY (category_id) REFERENCES product_categories (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_products__category_id ON products (category_id);

CREATE TABLE raw_materials (
  item_id TEXT NOT NULL PRIMARY KEY,
  material_group TEXT,
  description TEXT,
  FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE RESTRICT
) STRICT;

CREATE TABLE item_unit_conversions (
  id TEXT NOT NULL PRIMARY KEY,
  item_id TEXT NOT NULL,
  unit_id TEXT NOT NULL,
  factor_num INTEGER NOT NULL,
  factor_den INTEGER NOT NULL,
  CONSTRAINT ck_item_unit_conversions__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_item_unit_conversions__factor_num_positive CHECK (factor_num > 0),
  CONSTRAINT ck_item_unit_conversions__factor_den_positive CHECK (factor_den > 0),
  FOREIGN KEY (item_id) REFERENCES products (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (unit_id) REFERENCES units (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_item_unit_conversions__item_unit ON item_unit_conversions (item_id, unit_id);
CREATE INDEX ix_item_unit_conversions__unit_id ON item_unit_conversions (unit_id);

CREATE TABLE item_stock_levels (
  id TEXT NOT NULL PRIMARY KEY,
  item_id TEXT NOT NULL,
  location_id TEXT NOT NULL,
  minimum_milli INTEGER NOT NULL,
  CONSTRAINT ck_item_stock_levels__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_item_stock_levels__minimum_milli_range CHECK (minimum_milli BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_item_stock_levels__minimum_milli_not_negative CHECK (minimum_milli >= 0),
  FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE RESTRICT,
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT
) STRICT;
CREATE UNIQUE INDEX ux_item_stock_levels__item_location ON item_stock_levels (item_id, location_id);
CREATE INDEX ix_item_stock_levels__location_id ON item_stock_levels (location_id);

CREATE TABLE product_prices (
  id TEXT NOT NULL PRIMARY KEY,
  location_id TEXT NOT NULL,
  item_id TEXT NOT NULL,
  unit_id TEXT NOT NULL,
  unit_price_paisa INTEGER NOT NULL,
  effective_from TEXT NOT NULL,
  created_at TEXT NOT NULL,
  created_by TEXT NOT NULL,
  CONSTRAINT ck_product_prices__id_length CHECK (length(id) = 26),
  CONSTRAINT ck_product_prices__unit_price_paisa_range CHECK (unit_price_paisa BETWEEN -9007199254740991 AND 9007199254740991),
  CONSTRAINT ck_product_prices__unit_price_paisa_not_negative CHECK (unit_price_paisa >= 0),
  CONSTRAINT ck_product_prices__effective_from_date CHECK (effective_from IS date(effective_from)),
  CONSTRAINT ck_product_prices__created_at_ts CHECK (created_at IS NULL OR datetime(created_at) IS NOT NULL),
  FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT,
  FOREIGN KEY (item_id) REFERENCES products (item_id) ON DELETE RESTRICT,
  FOREIGN KEY (unit_id) REFERENCES units (id) ON DELETE RESTRICT,
  FOREIGN KEY (created_by) REFERENCES employees (id) ON DELETE RESTRICT
) STRICT;
CREATE INDEX ix_product_prices__price ON product_prices (location_id, item_id, effective_from);
CREATE INDEX ix_product_prices__item_id ON product_prices (item_id);
CREATE INDEX ix_product_prices__unit_id ON product_prices (unit_id);
