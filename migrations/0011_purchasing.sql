-- Migration 0011: purchases, receipts, supplier money, credit notes and refunds.
-- Source of truth: docs/phase-1. A failed rule aborts the whole D1 batch.

CREATE TRIGGER tr_purchase_items__unit
BEFORE INSERT ON purchase_items
BEGIN
  SELECT RAISE(ABORT, 'wrong_unit_for_material')
  WHERE NEW.line_kind = 'material' AND NOT EXISTS (SELECT 1 FROM items i WHERE i.id = NEW.item_id AND i.base_unit_id = NEW.unit_id);
END;

CREATE TRIGGER tr_purchases__seal_checks
BEFORE UPDATE OF status ON purchases
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'purchase_needs_lines')
  WHERE NEW.purchase_type = 'purchase' AND NOT EXISTS (SELECT 1 FROM purchase_items WHERE purchase_id = NEW.id);
  SELECT RAISE(ABORT, 'opening_balance_has_lines')
  WHERE NEW.purchase_type = 'opening_balance' AND EXISTS (SELECT 1 FROM purchase_items WHERE purchase_id = NEW.id);
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM purchase_items WHERE purchase_id = NEW.id AND 1.0 * qty_milli * unit_price_paisa > 9.0e18);
  SELECT RAISE(ABORT, 'total_mismatch')
  WHERE NEW.purchase_type = 'purchase' AND (NEW.total_paisa <> (SELECT SUM(line_total_paisa) FROM purchase_items WHERE purchase_id = NEW.id) OR NEW.total_paisa + NEW.discount_paisa <> (SELECT SUM((qty_milli * unit_price_paisa + 500) / 1000) FROM purchase_items WHERE purchase_id = NEW.id));
  SELECT RAISE(ABORT, 'line_total_above_quantity_times_price')
  WHERE EXISTS (SELECT 1 FROM purchase_items WHERE purchase_id = NEW.id AND line_total_paisa > (qty_milli * unit_price_paisa + 500) / 1000);
  SELECT RAISE(ABORT, 'allocations_do_not_add_up')
  WHERE EXISTS (SELECT 1 FROM purchase_items i WHERE i.purchase_id = NEW.id AND i.qty_milli <> (SELECT COALESCE(SUM(CASE a.status WHEN 'active' THEN a.qty_milli WHEN 'closed' THEN (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.purchase_allocation_id = a.id AND y.status = 'posted' AND x.replaces_return_item_id IS NULL) ELSE 0 END), 0) FROM purchase_allocations a WHERE a.purchase_item_id = i.id));
END;

CREATE TRIGGER tr_purchases__void_checks
BEFORE UPDATE OF status ON purchases
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'void_receipts_first')
  WHERE EXISTS (SELECT 1 FROM purchase_receipts WHERE purchase_id = OLD.id AND status = 'posted');
  SELECT RAISE(ABORT, 'reverse_allocations_first')
  WHERE EXISTS (SELECT 1 FROM supplier_payment_allocations WHERE purchase_id = OLD.id AND status = 'active');
  SELECT RAISE(ABORT, 'void_credit_notes_first')
  WHERE EXISTS (SELECT 1 FROM supplier_credit_notes WHERE purchase_id = OLD.id AND status = 'posted');
END;

CREATE TRIGGER tr_purchase_allocations__insert_checks
BEFORE INSERT ON purchase_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_must_start_active')
  WHERE NEW.status <> 'active';
  SELECT RAISE(ABORT, 'purchase_is_void')
  WHERE EXISTS (SELECT 1 FROM purchase_items i JOIN purchases p ON p.id = i.purchase_id WHERE i.id = NEW.purchase_item_id AND p.status = 'void');
  SELECT RAISE(ABORT, 'location_cannot_hold_stock')
  WHERE EXISTS (SELECT 1 FROM purchase_items i, locations l WHERE i.id = NEW.purchase_item_id AND i.line_kind = 'material' AND l.id = NEW.location_id AND l.can_hold_stock = 0);
  SELECT RAISE(ABORT, 'over_allocation_of_purchase_line')
  WHERE NEW.qty_milli + (SELECT COALESCE(SUM(CASE a.status WHEN 'active' THEN a.qty_milli WHEN 'closed' THEN (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.purchase_allocation_id = a.id AND y.status = 'posted' AND x.replaces_return_item_id IS NULL) ELSE 0 END), 0) FROM purchase_allocations a WHERE a.purchase_item_id = NEW.purchase_item_id) > (SELECT qty_milli FROM purchase_items WHERE id = NEW.purchase_item_id);
END;

CREATE TRIGGER tr_purchase_allocations__change
BEFORE UPDATE ON purchase_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_is_never_edited')
  WHERE NOT (OLD.status = 'active' AND NEW.status IN ('closed', 'reversed') AND NEW.reversed_by IS NOT NULL) OR NEW.id <> OLD.id OR NEW.purchase_item_id <> OLD.purchase_item_id OR NEW.location_id <> OLD.location_id OR NEW.qty_milli <> OLD.qty_milli OR NEW.created_by <> OLD.created_by;
  SELECT RAISE(ABORT, 'allocation_has_receipts')
  WHERE NEW.status = 'reversed' AND (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.purchase_allocation_id = OLD.id AND y.status = 'posted' AND x.replaces_return_item_id IS NULL) > 0;
  SELECT RAISE(ABORT, 'nothing_received_to_close')
  WHERE NEW.status = 'closed' AND (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.purchase_allocation_id = OLD.id AND y.status = 'posted' AND x.replaces_return_item_id IS NULL) = 0;
END;

CREATE TRIGGER tr_purchase_receipts__seal_checks
BEFORE UPDATE OF status ON purchase_receipts
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'receipt_needs_lines')
  WHERE NOT EXISTS (SELECT 1 FROM purchase_receipt_items ri WHERE ri.purchase_receipt_id = NEW.id);
  SELECT RAISE(ABORT, 'purchase_not_posted')
  WHERE NOT EXISTS (SELECT 1 FROM purchases WHERE id = NEW.purchase_id AND status = 'posted');
  SELECT RAISE(ABORT, 'allocation_of_another_purchase_or_unit')
  WHERE EXISTS (SELECT 1 FROM purchase_receipt_items ri
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      WHERE ri.purchase_receipt_id = NEW.id AND (i.purchase_id <> NEW.purchase_id OR a.location_id <> NEW.location_id));
  SELECT RAISE(ABORT, 'allocation_not_active')
  WHERE EXISTS (SELECT 1 FROM purchase_receipt_items ri
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      WHERE ri.purchase_receipt_id = NEW.id AND ri.replaces_return_item_id IS NULL AND a.status <> 'active');
  SELECT RAISE(ABORT, 'over_receipt')
  WHERE EXISTS (SELECT 1 FROM purchase_receipt_items ri
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      WHERE ri.purchase_receipt_id = NEW.id AND ri.replaces_return_item_id IS NULL AND (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.purchase_allocation_id = a.id AND y.status = 'posted' AND x.replaces_return_item_id IS NULL) + (SELECT SUM(z.qty_milli) FROM purchase_receipt_items z WHERE z.purchase_receipt_id = NEW.id AND z.purchase_allocation_id = a.id AND z.replaces_return_item_id IS NULL) > a.qty_milli);
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM purchase_receipt_items ri
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      WHERE ri.purchase_receipt_id = NEW.id AND 1.0 * i.line_total_paisa * i.qty_milli > 4.0e18);
  SELECT RAISE(ABORT, 'receipt_value_mismatch')
  WHERE EXISTS (SELECT 1 FROM (
      SELECT i.line_total_paisa AS total, i.qty_milli AS bought,
        SUM(ri.qty_milli) OVER w AS qty_here, SUM(ri.value_paisa) OVER w AS value_here,
        (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id
          JOIN purchase_allocations b ON b.id = x.purchase_allocation_id
          WHERE b.purchase_item_id = i.id AND y.status = 'posted' AND y.id <> NEW.id AND x.replaces_return_item_id IS NULL) AS qty_before,
        (SELECT COALESCE(SUM(x.value_paisa), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id
          JOIN purchase_allocations b ON b.id = x.purchase_allocation_id
          WHERE b.purchase_item_id = i.id AND y.status = 'posted' AND y.id <> NEW.id AND x.replaces_return_item_id IS NULL) AS value_before
      FROM purchase_receipt_items ri
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      WHERE ri.purchase_receipt_id = NEW.id AND ri.replaces_return_item_id IS NULL
      WINDOW w AS (PARTITION BY i.id ORDER BY ri.id)
    ) WHERE value_before + value_here <> ((2 * (total * (qty_before + qty_here)) + (bought)) / (2 * (bought))));
  SELECT RAISE(ABORT, 'replacement_does_not_match_return')
  WHERE EXISTS (SELECT 1 FROM purchase_receipt_items ri
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      WHERE ri.purchase_receipt_id = NEW.id AND ri.replaces_return_item_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM supplier_return_items sr JOIN supplier_credit_notes n ON n.id = sr.supplier_credit_note_id
        JOIN purchase_receipt_items o ON o.id = sr.purchase_receipt_item_id
        JOIN purchase_allocations oa ON oa.id = o.purchase_allocation_id
        WHERE sr.id = ri.replaces_return_item_id AND n.kind = 'replacement' AND n.status = 'posted'
          AND n.purchase_id = NEW.purchase_id AND oa.purchase_item_id = i.id));
  SELECT RAISE(ABORT, 'replacement_above_returned_quantity')
  WHERE EXISTS (SELECT 1 FROM purchase_receipt_items ri JOIN supplier_return_items sr ON sr.id = ri.replaces_return_item_id WHERE ri.purchase_receipt_id = NEW.id AND (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.replaces_return_item_id = sr.id AND y.status = 'posted') + (SELECT SUM(z.qty_milli) FROM purchase_receipt_items z WHERE z.purchase_receipt_id = NEW.id AND z.replaces_return_item_id = sr.id) > sr.qty_milli);
  SELECT RAISE(ABORT, 'replacement_value_mismatch')
  WHERE EXISTS (SELECT 1 FROM (
      SELECT sr.qty_milli AS returned, (SELECT COALESCE(-SUM(value_paisa), 0) FROM stock_movements WHERE supplier_return_item_id = sr.id AND reverses_movement_id IS NULL) AS out_value,
        SUM(ri.qty_milli) OVER w AS qty_here, SUM(ri.value_paisa) OVER w AS value_here,
        (SELECT COALESCE(SUM(x.qty_milli), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.replaces_return_item_id = sr.id AND y.status = 'posted') AS qty_before, (SELECT COALESCE(SUM(x.value_paisa), 0) FROM purchase_receipt_items x JOIN purchase_receipts y ON y.id = x.purchase_receipt_id WHERE x.replaces_return_item_id = sr.id AND y.status = 'posted') AS value_before
      FROM purchase_receipt_items ri JOIN supplier_return_items sr ON sr.id = ri.replaces_return_item_id
      WHERE ri.purchase_receipt_id = NEW.id
      WINDOW w AS (PARTITION BY sr.id ORDER BY ri.id)
    ) WHERE value_before + value_here <> ((2 * (out_value * (qty_before + qty_here)) + (returned)) / (2 * (returned))));
END;

CREATE TRIGGER tr_purchase_receipts__seal_effects
AFTER UPDATE OF status ON purchase_receipts
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, purchase_receipt_item_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.location_id, i.item_id, 'purchase_receipt', ri.qty_milli, ri.value_paisa, NEW.receipt_date, ri.id, datetime('now')
  FROM purchase_receipt_items ri
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      WHERE ri.purchase_receipt_id = NEW.id AND i.line_kind = 'material';
END;

CREATE TRIGGER tr_purchase_receipts__void_checks
BEFORE UPDATE OF status ON purchase_receipts
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'void_the_return_note_first')
  WHERE EXISTS (SELECT 1 FROM supplier_return_items sr JOIN supplier_credit_notes n ON n.id = sr.supplier_credit_note_id JOIN purchase_receipt_items ri ON ri.id = sr.purchase_receipt_item_id WHERE ri.purchase_receipt_id = OLD.id AND n.status = 'posted');
  SELECT RAISE(ABORT, 'credits_would_exceed_received_value')
  WHERE (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_credit_notes WHERE purchase_id = OLD.purchase_id AND status = 'posted') > (SELECT CASE WHEN pu.purchase_type = 'opening_balance' THEN pu.total_paisa ELSE
      (SELECT COALESCE(SUM(ri.value_paisa), 0) FROM purchase_receipt_items ri JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id
       WHERE r.purchase_id = pu.id AND r.status = 'posted' AND ri.replaces_return_item_id IS NULL) END
    FROM purchases pu WHERE pu.id = OLD.purchase_id) - (SELECT COALESCE(SUM(value_paisa), 0) FROM purchase_receipt_items WHERE purchase_receipt_id = OLD.id AND replaces_return_item_id IS NULL);
END;

CREATE TRIGGER tr_purchase_receipts__void_effects
AFTER UPDATE OF status ON purchase_receipts
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, reverses_movement_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), location_id, item_id, 'reversal', -quantity_milli, -value_paisa, date('now', '+5 hours'), sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, id, datetime('now')
  FROM stock_movements WHERE purchase_receipt_item_id IN (SELECT id FROM purchase_receipt_items WHERE purchase_receipt_id = NEW.id) AND reverses_movement_id IS NULL;
END;

CREATE TRIGGER tr_supplier_credit_notes__seal_checks
BEFORE UPDATE OF status ON supplier_credit_notes
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'note_does_not_match_purchase')
  WHERE NOT EXISTS (SELECT 1 FROM purchases p WHERE p.id = NEW.purchase_id AND p.supplier_id = NEW.supplier_id AND p.status = 'posted');
  SELECT RAISE(ABORT, 'return_needs_lines')
  WHERE NEW.kind IN ('return', 'replacement') AND NOT EXISTS (SELECT 1 FROM supplier_return_items sr WHERE sr.supplier_credit_note_id = NEW.id);
  SELECT RAISE(ABORT, 'price_reduction_has_return_lines')
  WHERE NEW.kind = 'price_reduction' AND EXISTS (SELECT 1 FROM supplier_return_items sr WHERE sr.supplier_credit_note_id = NEW.id);
  SELECT RAISE(ABORT, 'line_of_another_purchase')
  WHERE NEW.purchase_item_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM purchase_items WHERE id = NEW.purchase_item_id AND purchase_id = NEW.purchase_id);
  SELECT RAISE(ABORT, 'returned_goods_not_received_on_this_purchase')
  WHERE EXISTS (SELECT 1 FROM supplier_return_items sr JOIN purchase_receipt_items ri ON ri.id = sr.purchase_receipt_item_id JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id WHERE sr.supplier_credit_note_id = NEW.id AND (r.purchase_id <> NEW.purchase_id OR r.status <> 'posted'));
  SELECT RAISE(ABORT, 'over_return_to_supplier')
  WHERE EXISTS (SELECT 1 FROM supplier_return_items sr JOIN purchase_receipt_items ri ON ri.id = sr.purchase_receipt_item_id
      WHERE sr.supplier_credit_note_id = NEW.id AND ri.qty_milli < (SELECT SUM(x.qty_milli) FROM supplier_return_items x
        JOIN supplier_credit_notes n ON n.id = x.supplier_credit_note_id
        WHERE x.purchase_receipt_item_id = ri.id AND (n.status = 'posted' OR n.id = NEW.id)));
  SELECT RAISE(ABORT, 'credit_above_received_value')
  WHERE NEW.amount_paisa + (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_credit_notes WHERE purchase_id = NEW.purchase_id AND status = 'posted') > (SELECT CASE WHEN pu.purchase_type = 'opening_balance' THEN pu.total_paisa ELSE
      (SELECT COALESCE(SUM(ri.value_paisa), 0) FROM purchase_receipt_items ri JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id
       WHERE r.purchase_id = pu.id AND r.status = 'posted' AND ri.replaces_return_item_id IS NULL) END
    FROM purchases pu WHERE pu.id = NEW.purchase_id);
  SELECT RAISE(ABORT, 'price_reduction_above_line_value')
  WHERE NEW.kind = 'price_reduction' AND NEW.amount_paisa
      + (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_credit_notes WHERE purchase_item_id = NEW.purchase_item_id AND status = 'posted')
      > (SELECT COALESCE(SUM(ri.value_paisa), 0) FROM purchase_receipt_items ri JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id
         JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
         WHERE a.purchase_item_id = NEW.purchase_item_id AND r.status = 'posted' AND ri.replaces_return_item_id IS NULL);
END;

CREATE TRIGGER tr_supplier_credit_notes__seal_effects
AFTER UPDATE OF status ON supplier_credit_notes
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM (SELECT sr.id AS sid, r.location_id AS loc, i.item_id AS item, sr.qty_milli AS q,
        b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(sr.qty_milli) OVER (PARTITION BY r.location_id, i.item_id ORDER BY sr.id) AS cum
      FROM supplier_return_items sr
      JOIN purchase_receipt_items ri ON ri.id = sr.purchase_receipt_item_id
      JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      LEFT JOIN stock_balances b ON b.location_id = r.location_id AND b.item_id = i.item_id
      WHERE sr.supplier_credit_note_id = NEW.id AND i.line_kind = 'material') WHERE 1.0 * v * cum > 4.0e18);
  SELECT RAISE(ABORT, 'not_enough_stock')
  WHERE EXISTS (SELECT 1 FROM (SELECT sr.id AS sid, r.location_id AS loc, i.item_id AS item, sr.qty_milli AS q,
        b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(sr.qty_milli) OVER (PARTITION BY r.location_id, i.item_id ORDER BY sr.id) AS cum
      FROM supplier_return_items sr
      JOIN purchase_receipt_items ri ON ri.id = sr.purchase_receipt_item_id
      JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      LEFT JOIN stock_balances b ON b.location_id = r.location_id AND b.item_id = i.item_id
      WHERE sr.supplier_credit_note_id = NEW.id AND i.line_kind = 'material') WHERE COALESCE(bq, 0) < cum);
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, supplier_return_item_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), loc, item, 'supplier_return', -q, -(((2 * (v * cum) + (bq)) / (2 * (bq))) - ((2 * (v * (cum - q)) + (bq)) / (2 * (bq)))), NEW.note_date, sid, datetime('now')
  FROM (SELECT sr.id AS sid, r.location_id AS loc, i.item_id AS item, sr.qty_milli AS q,
        b.quantity_milli AS bq, b.value_paisa AS v,
        SUM(sr.qty_milli) OVER (PARTITION BY r.location_id, i.item_id ORDER BY sr.id) AS cum
      FROM supplier_return_items sr
      JOIN purchase_receipt_items ri ON ri.id = sr.purchase_receipt_item_id
      JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id
      JOIN purchase_allocations a ON a.id = ri.purchase_allocation_id
      JOIN purchase_items i ON i.id = a.purchase_item_id
      LEFT JOIN stock_balances b ON b.location_id = r.location_id AND b.item_id = i.item_id
      WHERE sr.supplier_credit_note_id = NEW.id AND i.line_kind = 'material');
END;

CREATE TRIGGER tr_supplier_credit_notes__void_checks
BEFORE UPDATE OF status ON supplier_credit_notes
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'void_the_replacement_receipt_first')
  WHERE EXISTS (SELECT 1 FROM supplier_return_items sr JOIN purchase_receipt_items ri ON ri.replaces_return_item_id = sr.id JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id WHERE sr.supplier_credit_note_id = OLD.id AND r.status = 'posted');
  SELECT RAISE(ABORT, 'void_the_refund_first')
  WHERE EXISTS (SELECT 1 FROM supplier_refunds WHERE supplier_credit_note_id = OLD.id AND status = 'posted');
END;

CREATE TRIGGER tr_supplier_credit_notes__void_effects
AFTER UPDATE OF status ON supplier_credit_notes
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, reverses_movement_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), location_id, item_id, 'reversal', -quantity_milli, -value_paisa, date('now', '+5 hours'), sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, id, datetime('now')
  FROM stock_movements WHERE supplier_return_item_id IN (SELECT id FROM supplier_return_items WHERE supplier_credit_note_id = NEW.id) AND reverses_movement_id IS NULL;
END;

CREATE TRIGGER tr_supplier_payments__insert_checks
BEFORE INSERT ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'unallocated_must_equal_amount')
  WHERE NEW.unallocated_paisa <> NEW.amount_paisa;
  SELECT RAISE(ABORT, 'cheque_starts_pending')
  WHERE NEW.method = 'cheque' AND NEW.cheque_state IS NOT 'pending';
END;

CREATE TRIGGER tr_supplier_payments__cash
AFTER INSERT ON supplier_payments
WHEN NEW.method IN ('cash', 'bank_transfer')
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, supplier_payment_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, -NEW.amount_paisa, NEW.payment_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_supplier_payments__cleared
AFTER UPDATE OF cheque_state ON supplier_payments
WHEN OLD.cheque_state IS 'pending' AND NEW.cheque_state = 'cleared'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, supplier_payment_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, -NEW.amount_paisa, NEW.cheque_state_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_supplier_payments__bounced
AFTER UPDATE OF cheque_state ON supplier_payments
WHEN OLD.cheque_state IS 'pending' AND NEW.cheque_state = 'bounced'
BEGIN
  UPDATE supplier_payment_allocations SET status = 'reversed', reversal_reason = 'cheque bounced'
  WHERE supplier_payment_id = NEW.id AND status = 'active';
  UPDATE supplier_payments SET unallocated_paisa = CASE WHEN supplier_payments.status <> 'posted' OR supplier_payments.cheque_state IS 'bounced' THEN 0 ELSE supplier_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = supplier_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = supplier_payments.id AND status = 'posted')
    END
  WHERE id = NEW.id;
END;

CREATE TRIGGER tr_supplier_payments__void_checks
BEFORE UPDATE OF status ON supplier_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'reverse_allocations_first')
  WHERE EXISTS (SELECT 1 FROM supplier_payment_allocations WHERE supplier_payment_id = OLD.id AND status = 'active');
  SELECT RAISE(ABORT, 'void_refunds_first')
  WHERE EXISTS (SELECT 1 FROM supplier_refunds WHERE supplier_payment_id = OLD.id AND status = 'posted');
END;

CREATE TRIGGER tr_supplier_payments__void_effects
AFTER UPDATE OF status ON supplier_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE supplier_payment_id = NEW.id AND reverses_transaction_id IS NULL;
  UPDATE supplier_payments SET unallocated_paisa = CASE WHEN supplier_payments.status <> 'posted' OR supplier_payments.cheque_state IS 'bounced' THEN 0 ELSE supplier_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = supplier_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = supplier_payments.id AND status = 'posted')
    END
  WHERE id = NEW.id;
END;

CREATE TRIGGER tr_supplier_payment_allocations__insert_checks
BEFORE INSERT ON supplier_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_must_start_active')
  WHERE NEW.status <> 'active';
  SELECT RAISE(ABORT, 'payment_and_purchase_do_not_match')
  WHERE NOT EXISTS (SELECT 1 FROM supplier_payments p JOIN purchases u ON u.supplier_id = p.supplier_id WHERE p.id = NEW.supplier_payment_id AND u.id = NEW.purchase_id AND p.status = 'posted' AND p.cheque_state IS NOT 'bounced' AND u.status = 'posted');
  SELECT RAISE(ABORT, 'over_allocation_of_payment')
  WHERE NEW.amount_paisa > (SELECT unallocated_paisa FROM supplier_payments WHERE id = NEW.supplier_payment_id);
  SELECT RAISE(ABORT, 'over_allocation_of_purchase')
  WHERE NEW.amount_paisa + (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE purchase_id = NEW.purchase_id AND status = 'active') > (SELECT total_paisa FROM purchases WHERE id = NEW.purchase_id) - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_credit_notes WHERE purchase_id = NEW.purchase_id AND status = 'posted') AND NEW.amount_paisa > (SELECT COALESCE(MAX(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = NEW.supplier_payment_id AND purchase_id = NEW.purchase_id AND status = 'reversed' AND reversal_reason = 'supplier_refund');
END;

CREATE TRIGGER tr_supplier_payment_allocations__only_reversal
BEFORE UPDATE ON supplier_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_can_only_be_reversed')
  WHERE NOT (OLD.status = 'active' AND NEW.status = 'reversed' AND NEW.reversal_reason IS NOT NULL) OR NEW.id IS NOT OLD.id OR NEW.supplier_payment_id IS NOT OLD.supplier_payment_id OR NEW.purchase_id IS NOT OLD.purchase_id OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.created_by IS NOT OLD.created_by;
END;

CREATE TRIGGER tr_supplier_payment_allocations__cache_insert
AFTER INSERT ON supplier_payment_allocations
BEGIN
  UPDATE supplier_payments SET unallocated_paisa = CASE WHEN supplier_payments.status <> 'posted' OR supplier_payments.cheque_state IS 'bounced' THEN 0 ELSE supplier_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = supplier_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = supplier_payments.id AND status = 'posted')
    END
  WHERE id = NEW.supplier_payment_id;
END;

CREATE TRIGGER tr_supplier_payment_allocations__cache_update
AFTER UPDATE ON supplier_payment_allocations
BEGIN
  UPDATE supplier_payments SET unallocated_paisa = CASE WHEN supplier_payments.status <> 'posted' OR supplier_payments.cheque_state IS 'bounced' THEN 0 ELSE supplier_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = supplier_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = supplier_payments.id AND status = 'posted')
    END
  WHERE id = NEW.supplier_payment_id;
END;

CREATE TRIGGER tr_supplier_refunds__insert_checks
BEFORE INSERT ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'refund_does_not_match_payment')
  WHERE NOT EXISTS (SELECT 1 FROM supplier_payments p WHERE p.id = NEW.supplier_payment_id AND p.supplier_id = NEW.supplier_id AND p.status = 'posted');
  SELECT RAISE(ABORT, 'cheque_not_cleared')
  WHERE EXISTS (SELECT 1 FROM supplier_payments WHERE id = NEW.supplier_payment_id AND method = 'cheque' AND cheque_state IS NOT 'cleared');
  SELECT RAISE(ABORT, 'refund_does_not_match_note')
  WHERE NEW.supplier_credit_note_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_credit_notes n WHERE n.id = NEW.supplier_credit_note_id AND n.status = 'posted' AND n.supplier_id = NEW.supplier_id AND n.purchase_id = NEW.purchase_id);
  SELECT RAISE(ABORT, 'refund_does_not_match_purchase')
  WHERE NEW.purchase_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM purchases u WHERE u.id = NEW.purchase_id AND u.supplier_id = NEW.supplier_id);
  SELECT RAISE(ABORT, 'refund_above_unused_money')
  WHERE NEW.amount_paisa > (SELECT unallocated_paisa FROM supplier_payments WHERE id = NEW.supplier_payment_id);
  SELECT RAISE(ABORT, 'refund_would_uncover_received_goods')
  WHERE NEW.purchase_id IS NOT NULL AND (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE purchase_id = NEW.purchase_id AND status = 'active') < (SELECT CASE WHEN pu.purchase_type = 'opening_balance' THEN pu.total_paisa ELSE
      (SELECT COALESCE(SUM(ri.value_paisa), 0) FROM purchase_receipt_items ri JOIN purchase_receipts r ON r.id = ri.purchase_receipt_id
       WHERE r.purchase_id = pu.id AND r.status = 'posted' AND ri.replaces_return_item_id IS NULL) END
    FROM purchases pu WHERE pu.id = NEW.purchase_id) - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_credit_notes WHERE purchase_id = NEW.purchase_id AND status = 'posted');
  SELECT RAISE(ABORT, 'released_money_needs_its_purchase')
  WHERE NEW.purchase_id IS NULL AND NEW.amount_paisa > (SELECT unallocated_paisa FROM supplier_payments WHERE id = NEW.supplier_payment_id) - (SELECT COALESCE(SUM(MAX(0, m.top
        - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = NEW.supplier_payment_id AND purchase_id = m.purchase_id AND status = 'active')
        - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = NEW.supplier_payment_id AND purchase_id = m.purchase_id AND status = 'posted'))), 0)
      FROM (SELECT purchase_id, MAX(amount_paisa) AS top FROM supplier_payment_allocations
            WHERE supplier_payment_id = NEW.supplier_payment_id AND status = 'reversed' AND reversal_reason = 'supplier_refund'
            GROUP BY purchase_id) m);
  SELECT RAISE(ABORT, 'refund_above_credit_note')
  WHERE NEW.supplier_credit_note_id IS NOT NULL AND NEW.amount_paisa + (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_credit_note_id = NEW.supplier_credit_note_id AND status = 'posted') > (SELECT amount_paisa FROM supplier_credit_notes WHERE id = NEW.supplier_credit_note_id);
END;

CREATE TRIGGER tr_supplier_refunds__effects
AFTER INSERT ON supplier_refunds
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, supplier_refund_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, NEW.amount_paisa, NEW.refund_date, NEW.id, datetime('now'));
  UPDATE supplier_payments SET unallocated_paisa = CASE WHEN supplier_payments.status <> 'posted' OR supplier_payments.cheque_state IS 'bounced' THEN 0 ELSE supplier_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = supplier_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = supplier_payments.id AND status = 'posted')
    END
  WHERE id = NEW.supplier_payment_id;
END;

CREATE TRIGGER tr_supplier_refunds__void_effects
AFTER UPDATE OF status ON supplier_refunds
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE supplier_refund_id = NEW.id AND reverses_transaction_id IS NULL;
  UPDATE supplier_payments SET unallocated_paisa = CASE WHEN supplier_payments.status <> 'posted' OR supplier_payments.cheque_state IS 'bounced' THEN 0 ELSE supplier_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = supplier_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = supplier_payments.id AND status = 'posted')
    END
  WHERE id = NEW.supplier_payment_id;
END;
