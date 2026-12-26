-- Migration 0012: stock ledger, balances, production and adjustments.
-- Source of truth: docs/phase-1. A failed rule aborts the whole D1 batch.

CREATE TRIGGER tr_stock_movements__exact
BEFORE INSERT ON stock_movements
BEGIN
  SELECT RAISE(ABORT, 'movement_does_not_match_source')
  WHERE NEW.movement_type <> 'reversal' AND NEW.sale_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sale_items l JOIN sales d ON d.id = l.sale_id WHERE l.id = NEW.sale_item_id AND d.status = 'posted' AND l.item_id = NEW.item_id AND l.supplying_location_id = NEW.location_id AND l.base_qty_milli = abs(NEW.quantity_milli));
  SELECT RAISE(ABORT, 'movement_does_not_match_source')
  WHERE NEW.movement_type <> 'reversal' AND NEW.sale_return_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sale_return_items l JOIN sale_returns d ON d.id = l.sale_return_id JOIN sale_items s ON s.id = l.sale_item_id WHERE l.id = NEW.sale_return_item_id AND d.status = 'posted' AND l.condition = 'sellable' AND s.item_id = NEW.item_id AND d.location_id = NEW.location_id AND l.base_qty_milli = abs(NEW.quantity_milli));
  SELECT RAISE(ABORT, 'movement_does_not_match_source')
  WHERE NEW.movement_type <> 'reversal' AND NEW.purchase_receipt_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM purchase_receipt_items l JOIN purchase_receipts d ON d.id = l.purchase_receipt_id JOIN purchase_allocations a ON a.id = l.purchase_allocation_id JOIN purchase_items i ON i.id = a.purchase_item_id WHERE l.id = NEW.purchase_receipt_item_id AND d.status = 'posted' AND i.item_id = NEW.item_id AND d.location_id = NEW.location_id AND l.qty_milli = abs(NEW.quantity_milli) AND l.value_paisa IS NEW.value_paisa);
  SELECT RAISE(ABORT, 'movement_does_not_match_source')
  WHERE NEW.movement_type <> 'reversal' AND NEW.supplier_return_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_return_items l JOIN supplier_credit_notes d ON d.id = l.supplier_credit_note_id JOIN purchase_receipt_items ri ON ri.id = l.purchase_receipt_item_id JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id JOIN purchase_items i ON i.id = a.purchase_item_id WHERE l.id = NEW.supplier_return_item_id AND d.status = 'posted' AND i.item_id = NEW.item_id AND r.location_id = NEW.location_id AND l.qty_milli = abs(NEW.quantity_milli));
  SELECT RAISE(ABORT, 'movement_does_not_match_source')
  WHERE NEW.movement_type <> 'reversal' AND NEW.production_batch_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM production_batches d WHERE d.id = NEW.production_batch_id AND d.status = 'posted' AND d.product_id = NEW.item_id AND d.location_id = NEW.location_id AND d.good_qty_milli = abs(NEW.quantity_milli));
  SELECT RAISE(ABORT, 'movement_does_not_match_source')
  WHERE NEW.movement_type <> 'reversal' AND NEW.production_material_usage_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM production_material_usage l JOIN production_batches d ON d.id = l.batch_id WHERE l.id = NEW.production_material_usage_id AND d.status = 'posted' AND l.raw_material_id = NEW.item_id AND d.location_id = NEW.location_id AND abs(NEW.quantity_milli) = CASE WHEN NEW.movement_type = 'production_wastage' THEN l.wasted_qty_milli ELSE l.actual_qty_milli - l.wasted_qty_milli END);
  SELECT RAISE(ABORT, 'movement_does_not_match_source')
  WHERE NEW.movement_type <> 'reversal' AND NEW.stock_adjustment_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM stock_adjustment_items l JOIN stock_adjustments d ON d.id = l.stock_adjustment_id WHERE l.id = NEW.stock_adjustment_item_id AND d.status = 'posted' AND l.item_id = NEW.item_id AND d.location_id = NEW.location_id AND abs(l.delta_qty_milli) = abs(NEW.quantity_milli));
  SELECT RAISE(ABORT, 'movement_value_only_for_raw_materials')
  WHERE (NEW.value_paisa IS NOT NULL) <> ((SELECT item_type FROM items WHERE id = NEW.item_id) = 'raw_material');
  SELECT RAISE(ABORT, 'reversal_does_not_match_original')
  WHERE NEW.movement_type = 'reversal' AND NOT EXISTS (SELECT 1 FROM stock_movements o WHERE o.id = NEW.reverses_movement_id AND o.movement_type <> 'reversal' AND o.location_id = NEW.location_id AND o.item_id = NEW.item_id AND o.quantity_milli = -NEW.quantity_milli AND o.value_paisa IS -NEW.value_paisa AND o.sale_item_id IS NEW.sale_item_id AND o.sale_return_item_id IS NEW.sale_return_item_id AND o.purchase_receipt_item_id IS NEW.purchase_receipt_item_id AND o.supplier_return_item_id IS NEW.supplier_return_item_id AND o.production_batch_id IS NEW.production_batch_id AND o.production_material_usage_id IS NEW.production_material_usage_id AND o.stock_adjustment_item_id IS NEW.stock_adjustment_item_id);
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.movement_type = 'reversal' AND NEW.sale_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sale_items l JOIN sales d ON d.id = l.sale_id WHERE l.id = NEW.sale_item_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.movement_type = 'reversal' AND NEW.sale_return_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sale_return_items l JOIN sale_returns d ON d.id = l.sale_return_id WHERE l.id = NEW.sale_return_item_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.movement_type = 'reversal' AND NEW.purchase_receipt_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM purchase_receipt_items l JOIN purchase_receipts d ON d.id = l.purchase_receipt_id WHERE l.id = NEW.purchase_receipt_item_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.movement_type = 'reversal' AND NEW.supplier_return_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_return_items l JOIN supplier_credit_notes d ON d.id = l.supplier_credit_note_id WHERE l.id = NEW.supplier_return_item_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.movement_type = 'reversal' AND NEW.production_batch_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM production_batches d WHERE d.id = NEW.production_batch_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.movement_type = 'reversal' AND NEW.production_material_usage_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM production_material_usage l JOIN production_batches d ON d.id = l.batch_id WHERE l.id = NEW.production_material_usage_id AND d.status = 'void');
  SELECT RAISE(ABORT, 'reversal_without_void')
  WHERE NEW.movement_type = 'reversal' AND NEW.stock_adjustment_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM stock_adjustment_items l JOIN stock_adjustments d ON d.id = l.stock_adjustment_id WHERE l.id = NEW.stock_adjustment_item_id AND d.status = 'void');
END;

CREATE TRIGGER tr_stock_movements__balance
AFTER INSERT ON stock_movements
BEGIN
  INSERT INTO stock_balances (location_id, item_id, quantity_milli, value_paisa, last_movement_id, updated_at)
  SELECT NEW.location_id, NEW.item_id, 0, CASE WHEN (SELECT item_type FROM items WHERE id = NEW.item_id) = 'raw_material' THEN 0 END, NEW.id, datetime('now')
  WHERE NOT EXISTS (SELECT 1 FROM stock_balances WHERE location_id = NEW.location_id AND item_id = NEW.item_id);
  UPDATE stock_balances SET quantity_milli = quantity_milli + NEW.quantity_milli,
    value_paisa = value_paisa + NEW.value_paisa, last_movement_id = NEW.id, updated_at = datetime('now')
  WHERE location_id = NEW.location_id AND item_id = NEW.item_id;
END;

CREATE TRIGGER tr_stock_balances__insert_empty
BEFORE INSERT ON stock_balances
BEGIN
  SELECT RAISE(ABORT, 'balance_is_maintained')
  WHERE NEW.quantity_milli <> 0 OR COALESCE(NEW.value_paisa, 0) <> 0 OR NEW.last_movement_id IS NOT (SELECT m.id FROM stock_movements m WHERE m.location_id = NEW.location_id AND m.item_id = NEW.item_id ORDER BY m.seq DESC LIMIT 1);
END;

CREATE TRIGGER tr_stock_balances__only_from_ledger
BEFORE UPDATE ON stock_balances
BEGIN
  SELECT RAISE(ABORT, 'balance_is_maintained')
  WHERE NEW.location_id <> OLD.location_id OR NEW.item_id <> OLD.item_id OR NEW.last_movement_id IS NOT (SELECT m.id FROM stock_movements m WHERE m.location_id = NEW.location_id AND m.item_id = NEW.item_id ORDER BY m.seq DESC LIMIT 1)
    OR (OLD.last_movement_id = NEW.last_movement_id AND OLD.quantity_milli <> 0)
    OR NOT EXISTS (SELECT 1 FROM stock_movements m WHERE m.id = NEW.last_movement_id
      AND NEW.quantity_milli = OLD.quantity_milli + m.quantity_milli AND NEW.value_paisa IS OLD.value_paisa + m.value_paisa);
END;

CREATE TRIGGER tr_item_unit_conversions__products_insert
BEFORE INSERT ON item_unit_conversions
BEGIN
  SELECT RAISE(ABORT, 'conversions_are_for_products')
  WHERE NOT EXISTS (SELECT 1 FROM products WHERE item_id = NEW.item_id);
END;

CREATE TRIGGER tr_item_unit_conversions__products_update
BEFORE UPDATE ON item_unit_conversions
BEGIN
  SELECT RAISE(ABORT, 'conversions_are_for_products')
  WHERE NOT EXISTS (SELECT 1 FROM products WHERE item_id = NEW.item_id);
END;

CREATE TRIGGER tr_recipe_items__used_recipe_insert
BEFORE INSERT ON recipe_items
BEGIN
  SELECT RAISE(ABORT, 'recipe_already_used_make_a_new_version')
  WHERE EXISTS (SELECT 1 FROM production_batches WHERE recipe_id = NEW.recipe_id);
END;

CREATE TRIGGER tr_recipe_items__used_recipe_update
BEFORE UPDATE ON recipe_items
BEGIN
  SELECT RAISE(ABORT, 'recipe_already_used_make_a_new_version')
  WHERE EXISTS (SELECT 1 FROM production_batches WHERE recipe_id = NEW.recipe_id);
END;

CREATE TRIGGER tr_recipes__frozen_after_use
BEFORE UPDATE OF product_id, version, batch_output_milli, created_by ON recipes
BEGIN
  SELECT RAISE(ABORT, 'recipe_already_used_make_a_new_version')
  WHERE (NEW.product_id <> OLD.product_id OR NEW.version <> OLD.version OR NEW.batch_output_milli <> OLD.batch_output_milli OR NEW.created_by <> OLD.created_by) AND EXISTS (SELECT 1 FROM production_batches WHERE recipe_id = OLD.id);
END;

CREATE TRIGGER tr_recipe_items__listed_once_insert
BEFORE INSERT ON recipe_items
BEGIN
  SELECT RAISE(ABORT, 'material_listed_twice_in_recipe')
  WHERE EXISTS (SELECT 1 FROM recipe_items WHERE recipe_id = NEW.recipe_id AND raw_material_id = NEW.raw_material_id AND id <> NEW.id);
END;

CREATE TRIGGER tr_recipe_items__listed_once_update
BEFORE UPDATE ON recipe_items
BEGIN
  SELECT RAISE(ABORT, 'material_listed_twice_in_recipe')
  WHERE EXISTS (SELECT 1 FROM recipe_items WHERE recipe_id = NEW.recipe_id AND raw_material_id = NEW.raw_material_id AND id <> NEW.id);
END;

-- Actual against recipe consumption of posted batches. Reported, never blocked.
CREATE VIEW v_production_variance AS
SELECT b.id AS batch_id, b.doc_no, b.batch_date, b.location_id, b.product_id, b.recipe_id,
  u.raw_material_id, SUM(u.expected_qty_milli) AS expected_qty_milli,
  SUM(u.actual_qty_milli) AS actual_qty_milli, SUM(u.wasted_qty_milli) AS wasted_qty_milli,
  SUM(u.actual_qty_milli) - SUM(u.expected_qty_milli) AS variance_qty_milli
FROM production_batches b JOIN production_material_usage u ON u.batch_id = b.id
WHERE b.status = 'posted'
GROUP BY b.id, u.raw_material_id;


CREATE TRIGGER tr_production_batches__seal_checks
BEFORE UPDATE OF status ON production_batches
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'recipe_not_active')
  WHERE EXISTS (SELECT 1 FROM recipes WHERE id = NEW.recipe_id AND is_active = 0);
  SELECT RAISE(ABORT, 'each_recipe_material_needs_one_line')
  WHERE EXISTS (SELECT 1 FROM recipe_items ri WHERE ri.recipe_id = NEW.recipe_id AND (SELECT COUNT(*) FROM production_material_usage u WHERE u.batch_id = NEW.id AND u.raw_material_id = ri.raw_material_id) <> 1);
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM recipe_items ri WHERE ri.recipe_id = NEW.recipe_id AND 1.0 * ri.qty_per_batch_milli * (NEW.good_qty_milli + NEW.damaged_qty_milli) > 4.0e18);
  SELECT RAISE(ABORT, 'expected_quantity_mismatch')
  WHERE EXISTS (SELECT 1 FROM production_material_usage u WHERE u.batch_id = NEW.id AND u.expected_qty_milli <> COALESCE(
      (SELECT (2 * ri.qty_per_batch_milli * (NEW.good_qty_milli + NEW.damaged_qty_milli) + r.batch_output_milli) / (2 * r.batch_output_milli)
       FROM recipe_items ri JOIN recipes r ON r.id = ri.recipe_id
       WHERE ri.recipe_id = NEW.recipe_id AND ri.raw_material_id = u.raw_material_id), 0));
  SELECT RAISE(ABORT, 'location_cannot_produce')
  WHERE NOT EXISTS (SELECT 1 FROM locations l WHERE l.id = NEW.location_id AND l.can_produce = 1 AND l.can_hold_stock = 1);
  SELECT RAISE(ABORT, 'recipe_of_another_product')
  WHERE NOT EXISTS (SELECT 1 FROM recipes r WHERE r.id = NEW.recipe_id AND r.product_id = NEW.product_id);
END;

CREATE TRIGGER tr_production_batches__seal_effects
AFTER UPDATE OF status ON production_batches
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM (SELECT uid, kind, item, q, b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(q) OVER (PARTITION BY item ORDER BY uid, kind) AS cum
      FROM (SELECT id AS uid, 'production_consume' AS kind, raw_material_id AS item, actual_qty_milli - wasted_qty_milli AS q
              FROM production_material_usage WHERE batch_id = NEW.id AND actual_qty_milli > wasted_qty_milli
            UNION ALL
            SELECT id, 'production_wastage', raw_material_id, wasted_qty_milli
              FROM production_material_usage WHERE batch_id = NEW.id AND wasted_qty_milli > 0) u
      LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = u.item) WHERE 1.0 * v * cum > 4.0e18);
  SELECT RAISE(ABORT, 'not_enough_stock')
  WHERE EXISTS (SELECT 1 FROM (SELECT uid, kind, item, q, b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(q) OVER (PARTITION BY item ORDER BY uid, kind) AS cum
      FROM (SELECT id AS uid, 'production_consume' AS kind, raw_material_id AS item, actual_qty_milli - wasted_qty_milli AS q
              FROM production_material_usage WHERE batch_id = NEW.id AND actual_qty_milli > wasted_qty_milli
            UNION ALL
            SELECT id, 'production_wastage', raw_material_id, wasted_qty_milli
              FROM production_material_usage WHERE batch_id = NEW.id AND wasted_qty_milli > 0) u
      LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = u.item) WHERE COALESCE(bq, 0) < cum);
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, production_material_usage_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.location_id, item, kind, -q, -(((2 * (v * cum) + (bq)) / (2 * (bq))) - ((2 * (v * (cum - q)) + (bq)) / (2 * (bq)))), NEW.batch_date, uid, datetime('now')
  FROM (SELECT uid, kind, item, q, b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(q) OVER (PARTITION BY item ORDER BY uid, kind) AS cum
      FROM (SELECT id AS uid, 'production_consume' AS kind, raw_material_id AS item, actual_qty_milli - wasted_qty_milli AS q
              FROM production_material_usage WHERE batch_id = NEW.id AND actual_qty_milli > wasted_qty_milli
            UNION ALL
            SELECT id, 'production_wastage', raw_material_id, wasted_qty_milli
              FROM production_material_usage WHERE batch_id = NEW.id AND wasted_qty_milli > 0) u
      LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = u.item);
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, production_batch_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.location_id, NEW.product_id, 'production_output', NEW.good_qty_milli, NULL, NEW.batch_date, NEW.id, datetime('now')
  WHERE NEW.good_qty_milli > 0;
END;

CREATE TRIGGER tr_production_batches__void_effects
AFTER UPDATE OF status ON production_batches
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, reverses_movement_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), location_id, item_id, 'reversal', -quantity_milli, -value_paisa, date('now', '+5 hours'), sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, id, datetime('now')
  FROM stock_movements WHERE production_batch_id IN (NEW.id) AND reverses_movement_id IS NULL;
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, reverses_movement_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), location_id, item_id, 'reversal', -quantity_milli, -value_paisa, date('now', '+5 hours'), sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, id, datetime('now')
  FROM stock_movements WHERE production_material_usage_id IN (SELECT id FROM production_material_usage WHERE batch_id = NEW.id) AND reverses_movement_id IS NULL;
END;

CREATE TRIGGER tr_stock_adjustments__seal_checks
BEFORE UPDATE OF status ON stock_adjustments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'adjustment_needs_lines')
  WHERE NOT EXISTS (SELECT 1 FROM stock_adjustment_items WHERE stock_adjustment_id = NEW.id);
  SELECT RAISE(ABORT, 'location_cannot_hold_stock')
  WHERE NOT EXISTS (SELECT 1 FROM locations l WHERE l.id = NEW.location_id AND l.can_hold_stock = 1);
  SELECT RAISE(ABORT, 'unit_cost_required')
  WHERE EXISTS (SELECT 1 FROM stock_adjustment_items l JOIN items it ON it.id = l.item_id LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = l.item_id WHERE l.stock_adjustment_id = NEW.id AND it.item_type = 'raw_material' AND l.delta_qty_milli > 0 AND l.unit_cost_paisa IS NULL AND (NEW.adjustment_type = 'opening_balance' OR COALESCE(b.quantity_milli, 0) = 0));
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM stock_adjustment_items l JOIN items it ON it.id = l.item_id LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = l.item_id WHERE l.stock_adjustment_id = NEW.id AND (1.0 * l.delta_qty_milli * l.unit_cost_paisa > 4.0e18 OR 1.0 * b.value_paisa * abs(l.delta_qty_milli) > 4.0e18));
END;

CREATE TRIGGER tr_stock_adjustments__seal_effects
AFTER UPDATE OF status ON stock_adjustments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, stock_adjustment_item_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.location_id, l.item_id, CASE WHEN NEW.adjustment_type = 'opening_balance' THEN 'opening_balance' WHEN l.delta_qty_milli > 0 THEN 'adjustment_in' ELSE 'adjustment_out' END, l.delta_qty_milli,
    CASE WHEN it.item_type <> 'raw_material' THEN NULL
         WHEN l.unit_cost_paisa IS NOT NULL THEN ((2 * (l.delta_qty_milli * l.unit_cost_paisa) + (1000)) / (2 * (1000)))
         ELSE ((2 * (b.value_paisa * l.delta_qty_milli) + (b.quantity_milli)) / (2 * (b.quantity_milli))) END,
    NEW.adjustment_date, l.id, datetime('now')
  FROM stock_adjustment_items l JOIN items it ON it.id = l.item_id LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = l.item_id WHERE l.stock_adjustment_id = NEW.id AND l.delta_qty_milli > 0;
  SELECT RAISE(ABORT, 'not_enough_stock')
  WHERE EXISTS (SELECT 1 FROM (SELECT l.id AS lid, l.item_id AS item, -l.delta_qty_milli AS q, it.item_type AS t, b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(-l.delta_qty_milli) OVER (PARTITION BY l.item_id ORDER BY l.id) AS cum, CASE WHEN NEW.adjustment_type = 'opening_balance' THEN 'opening_balance' WHEN l.delta_qty_milli > 0 THEN 'adjustment_in' ELSE 'adjustment_out' END AS kind
      FROM stock_adjustment_items l JOIN items it ON it.id = l.item_id LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = l.item_id WHERE l.stock_adjustment_id = NEW.id AND l.delta_qty_milli < 0) WHERE COALESCE(bq, 0) < cum);
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, stock_adjustment_item_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.location_id, item, kind, -q, CASE WHEN t = 'raw_material' THEN -(((2 * (v * cum) + (bq)) / (2 * (bq))) - ((2 * (v * (cum - q)) + (bq)) / (2 * (bq)))) END, NEW.adjustment_date, lid, datetime('now')
  FROM (SELECT l.id AS lid, l.item_id AS item, -l.delta_qty_milli AS q, it.item_type AS t, b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(-l.delta_qty_milli) OVER (PARTITION BY l.item_id ORDER BY l.id) AS cum, CASE WHEN NEW.adjustment_type = 'opening_balance' THEN 'opening_balance' WHEN l.delta_qty_milli > 0 THEN 'adjustment_in' ELSE 'adjustment_out' END AS kind
      FROM stock_adjustment_items l JOIN items it ON it.id = l.item_id LEFT JOIN stock_balances b ON b.location_id = NEW.location_id AND b.item_id = l.item_id WHERE l.stock_adjustment_id = NEW.id AND l.delta_qty_milli < 0);
END;

CREATE TRIGGER tr_stock_adjustments__void_effects
AFTER UPDATE OF status ON stock_adjustments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, reverses_movement_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), location_id, item_id, 'reversal', -quantity_milli, -value_paisa, date('now', '+5 hours'), sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, id, datetime('now')
  FROM stock_movements WHERE stock_adjustment_item_id IN (SELECT id FROM stock_adjustment_items WHERE stock_adjustment_id = NEW.id) AND reverses_movement_id IS NULL;
END;
