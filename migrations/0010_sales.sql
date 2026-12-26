-- Migration 0010: invoices, customer money, returns and corrections of invoices.
-- Source of truth: docs/phase-1. A failed rule aborts the whole D1 batch.

-- Every earlier invoice line that a replacement line corrects, directly or indirectly.
CREATE VIEW v_sale_line_chain AS
WITH RECURSIVE chain (line_id, earlier_id) AS (
  SELECT id, replaces_sale_item_id FROM sale_items WHERE replaces_sale_item_id IS NOT NULL
  UNION ALL
  SELECT c.line_id, s.replaces_sale_item_id FROM chain c JOIN sale_items s ON s.id = c.earlier_id
  WHERE s.replaces_sale_item_id IS NOT NULL
)
SELECT line_id, earlier_id FROM chain;


-- Posted returns, one row per returned line.
CREATE VIEW v_posted_returns AS
SELECT ri.sale_item_id, ri.base_qty_milli, ri.credit_paisa, ri.sale_return_id
FROM sale_return_items ri JOIN sale_returns r ON r.id = ri.sale_return_id
WHERE r.status = 'posted';


CREATE TRIGGER tr_sales__seal_checks
BEFORE UPDATE OF status ON sales
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'delivery_needs_lines')
  WHERE NEW.sale_type = 'delivery' AND NOT EXISTS (SELECT 1 FROM sale_items WHERE sale_id = NEW.id);
  SELECT RAISE(ABORT, 'opening_balance_has_lines')
  WHERE NEW.sale_type = 'opening_balance' AND EXISTS (SELECT 1 FROM sale_items WHERE sale_id = NEW.id);
  SELECT RAISE(ABORT, 'total_mismatch')
  WHERE NEW.sale_type = 'delivery' AND (NEW.subtotal_paisa <> (SELECT SUM(gross_paisa) FROM sale_items WHERE sale_id = NEW.id) OR NEW.line_discount_paisa <> (SELECT SUM(line_discount_paisa) FROM sale_items WHERE sale_id = NEW.id) OR NEW.invoice_discount_paisa <> (SELECT SUM(invoice_discount_share_paisa) FROM sale_items WHERE sale_id = NEW.id));
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM sale_items WHERE sale_id = NEW.id AND 1.0 * entered_qty_milli * unit_price_paisa > 9.0e18);
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE 1.0 * NEW.invoice_discount_paisa * (SELECT SUM(gross_paisa - line_discount_paisa) FROM sale_items WHERE sale_id = NEW.id) > 4.0e18;
  SELECT RAISE(ABORT, 'discount_share_mismatch')
  WHERE EXISTS (SELECT 1 FROM (
      SELECT invoice_discount_share_paisa AS share, gross_paisa - line_discount_paisa AS v,
        SUM(gross_paisa - line_discount_paisa) OVER (ORDER BY line_no) AS cum,
        SUM(gross_paisa - line_discount_paisa) OVER () AS total
      FROM sale_items WHERE sale_id = NEW.id
    ) WHERE share <> CASE WHEN total = 0 THEN 0 ELSE ((2 * (NEW.invoice_discount_paisa * cum) + 100 * (total)) / (200 * (total))) * 100 - ((2 * (NEW.invoice_discount_paisa * (cum - v)) + 100 * (total)) / (200 * (total))) * 100 END);
  SELECT RAISE(ABORT, 'supplying_location_cannot_hold_stock')
  WHERE EXISTS (SELECT 1 FROM sale_items i JOIN locations l ON l.id = i.supplying_location_id WHERE i.sale_id = NEW.id AND l.can_hold_stock = 0);
  SELECT RAISE(ABORT, 'wrong_number_location')
  WHERE NEW.sale_type = 'delivery' AND NEW.location_id IS NOT (SELECT CASE WHEN COUNT(DISTINCT supplying_location_id) = 1 THEN MIN(supplying_location_id) ELSE (SELECT id FROM locations WHERE code = 'HO') END FROM sale_items WHERE sale_id = NEW.id);
  SELECT RAISE(ABORT, 'quantity_conversion_mismatch')
  WHERE EXISTS (SELECT 1 FROM sale_items i JOIN items it ON it.id = i.item_id WHERE i.sale_id = NEW.id AND (
      abs(i.base_qty_milli * i.factor_den - i.entered_qty_milli * i.factor_num) * 2 > i.factor_den
      OR (i.entered_unit_id = it.base_unit_id AND i.factor_num <> i.factor_den)
      OR (i.entered_unit_id <> it.base_unit_id AND NOT EXISTS (SELECT 1 FROM item_unit_conversions c
          WHERE c.item_id = i.item_id AND c.unit_id = i.entered_unit_id AND c.factor_num = i.factor_num AND c.factor_den = i.factor_den))));
  SELECT RAISE(ABORT, 'order_does_not_match')
  WHERE NEW.sales_order_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sales_orders o WHERE o.id = NEW.sales_order_id AND o.customer_id = NEW.customer_id AND o.status <> 'cancelled');
  SELECT RAISE(ABORT, 'order_line_does_not_match')
  WHERE EXISTS (SELECT 1 FROM sale_items i JOIN sales_order_items o ON o.id = i.sales_order_item_id WHERE i.sale_id = NEW.id AND (o.sales_order_id IS NOT NEW.sales_order_id OR o.item_id <> i.item_id));
  SELECT RAISE(ABORT, 'order_line_required')
  WHERE NEW.sales_order_id IS NOT NULL AND EXISTS (SELECT 1 FROM sale_items WHERE sale_id = NEW.id AND sales_order_item_id IS NULL);
  SELECT RAISE(ABORT, 'over_dispatch')
  WHERE EXISTS (SELECT 1 FROM sales_order_items o
      WHERE o.id IN (SELECT sales_order_item_id FROM sale_items WHERE sale_id = NEW.id)
        AND o.base_qty_milli < (SELECT SUM(i.base_qty_milli) FROM sale_items i JOIN sales s ON s.id = i.sale_id
          WHERE i.sales_order_item_id = o.id AND (s.status = 'posted' OR s.id = NEW.id)));
  SELECT RAISE(ABORT, 'replacement_is_not_an_order_delivery')
  WHERE NEW.replacement_for_return_id IS NOT NULL AND NEW.sales_order_id IS NOT NULL;
  SELECT RAISE(ABORT, 'return_is_not_for_replacement')
  WHERE EXISTS (SELECT 1 FROM sale_returns WHERE id = NEW.replacement_for_return_id AND settlement <> 'replacement');
  SELECT RAISE(ABORT, 'correction_must_keep_the_return_link')
  WHERE EXISTS (SELECT 1 FROM sales o WHERE o.id = NEW.replaces_id AND o.replacement_for_return_id IS NOT NULL AND o.replacement_for_return_id IS NOT NEW.replacement_for_return_id);
  SELECT RAISE(ABORT, 'over_replacement')
  WHERE NEW.replacement_for_return_id IS NOT NULL AND EXISTS (SELECT 1 FROM (SELECT DISTINCT item_id FROM sale_items WHERE sale_id = NEW.id) line WHERE
      (SELECT SUM(i.base_qty_milli) FROM sale_items i JOIN sales s ON s.id = i.sale_id
        WHERE s.replacement_for_return_id = NEW.replacement_for_return_id AND i.item_id = line.item_id AND (s.status = 'posted' OR s.id = NEW.id))
      > (SELECT COALESCE(SUM(ri.base_qty_milli), 0) FROM sale_return_items ri JOIN sale_items sold ON sold.id = ri.sale_item_id
        WHERE ri.sale_return_id = NEW.replacement_for_return_id AND sold.item_id = line.item_id));
  SELECT RAISE(ABORT, 'order_price_differs')
  WHERE NEW.replaces_id IS NULL AND EXISTS (SELECT 1 FROM sale_items i JOIN sales_order_items o ON o.id = i.sales_order_item_id WHERE i.sale_id = NEW.id AND i.entered_unit_id = o.unit_id AND i.unit_price_paisa <> o.unit_price_paisa);
  SELECT RAISE(ABORT, 'replacement_return_does_not_match')
  WHERE NEW.replacement_for_return_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sale_returns r WHERE r.id = NEW.replacement_for_return_id AND r.status = 'posted' AND r.customer_id = NEW.customer_id);
  SELECT RAISE(ABORT, 'replaced_line_not_on_replaced_invoice')
  WHERE EXISTS (SELECT 1 FROM sale_items i JOIN sale_items o ON o.id = i.replaces_sale_item_id WHERE i.sale_id = NEW.id AND o.sale_id IS NOT NEW.replaces_id);
  SELECT RAISE(ABORT, 'customer_cannot_change_after_return')
  WHERE NEW.replaces_id IS NOT NULL AND NEW.customer_id <> (SELECT customer_id FROM sales WHERE id = NEW.replaces_id) AND EXISTS (SELECT 1 FROM sale_items o WHERE o.sale_id = NEW.replaces_id AND (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id = o.id) + (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = o.id)) > 0);
  SELECT RAISE(ABORT, 'returned_line_not_carried')
  WHERE NEW.replaces_id IS NOT NULL AND EXISTS (SELECT 1 FROM sale_items o WHERE o.sale_id = NEW.replaces_id AND (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id = o.id) + (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = o.id)) > 0 AND NOT EXISTS (SELECT 1 FROM sale_items n WHERE n.sale_id = NEW.id AND n.replaces_sale_item_id = o.id AND n.item_id = o.item_id AND n.base_qty_milli >= (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id = o.id) + (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = o.id))));
  SELECT RAISE(ABORT, 'return_adjustment_mismatch')
  WHERE NEW.replaces_id IS NOT NULL AND NEW.return_adjustment_paisa <> (
      SELECT COALESCE(SUM(credit - CASE WHEN qty = 0 THEN 0 ELSE ((2 * (net * qty) + 100 * (sold)) / (200 * (sold))) * 100 END), 0) FROM (
        SELECT n.net_paisa AS net, n.base_qty_milli AS sold,
          (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = n.id)) AS qty, (SELECT COALESCE(SUM(p.credit_paisa), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = n.id)) AS credit
        FROM sale_items n WHERE n.sale_id = NEW.id));
END;

CREATE TRIGGER tr_sales__seal_effects
AFTER UPDATE OF status ON sales
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), supplying_location_id, item_id, 'sale_issue', -base_qty_milli, NULL, NEW.sale_date, id, datetime('now')
  FROM sale_items WHERE sale_id = NEW.id;
  -- An order's unused advance is applied to the delivery, up to the amount due.
  INSERT INTO payment_allocations (id, customer_payment_id, sale_id, amount_paisa, status, created_by)
  SELECT substr(hex(randomblob(13)), 1, 26), pid, NEW.id, MIN(free, due - prior), 'active', NEW.created_by
  FROM (SELECT id AS pid, unallocated_paisa AS free,
          COALESCE(SUM(unallocated_paisa) OVER (ORDER BY payment_date, id ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) AS prior
        FROM customer_payments
        WHERE sales_order_id = NEW.sales_order_id AND customer_id = NEW.customer_id AND status = 'posted' AND unallocated_paisa > 0),
       (SELECT NEW.total_paisa + NEW.return_adjustment_paisa AS due)
  WHERE prior < due;
END;

CREATE TRIGGER tr_sales__void_checks
BEFORE UPDATE OF status ON sales
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'owner_only')
  WHERE NOT EXISTS (SELECT 1 FROM employees e WHERE e.id = NEW.voided_by AND e.is_owner = 1);
  SELECT RAISE(ABORT, 'reverse_allocations_first')
  WHERE EXISTS (SELECT 1 FROM payment_allocations WHERE sale_id = OLD.id AND status = 'active');
  SELECT RAISE(ABORT, 'invoice_has_return_and_no_replacement')
  WHERE EXISTS (SELECT 1 FROM sale_items o WHERE o.sale_id = OLD.id AND (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id = o.id) + (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = o.id)) > 0) AND NOT EXISTS (SELECT 1 FROM sales n WHERE n.replaces_id = OLD.id);
END;

CREATE TRIGGER tr_sales__void_effects
AFTER UPDATE OF status ON sales
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, reverses_movement_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), location_id, item_id, 'reversal', -quantity_milli, -value_paisa, date('now', '+5 hours'), sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, id, datetime('now')
  FROM stock_movements WHERE sale_item_id IN (SELECT id FROM sale_items WHERE sale_id = NEW.id) AND reverses_movement_id IS NULL;
END;

CREATE TRIGGER tr_payment_allocations__insert_checks
BEFORE INSERT ON payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_must_start_active')
  WHERE NEW.status <> 'active';
  SELECT RAISE(ABORT, 'payment_and_invoice_do_not_match')
  WHERE NOT EXISTS (SELECT 1 FROM customer_payments p JOIN sales s ON s.customer_id = p.customer_id WHERE p.id = NEW.customer_payment_id AND s.id = NEW.sale_id AND p.status = 'posted' AND s.status = 'posted');
  SELECT RAISE(ABORT, 'over_allocation_of_payment')
  WHERE NEW.amount_paisa > (SELECT unallocated_paisa FROM customer_payments WHERE id = NEW.customer_payment_id);
  SELECT RAISE(ABORT, 'over_allocation_of_invoice')
  WHERE NEW.amount_paisa + (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE sale_id = NEW.sale_id AND status = 'active') > (SELECT total_paisa + return_adjustment_paisa FROM sales WHERE id = NEW.sale_id);
END;

CREATE TRIGGER tr_payment_allocations__only_reversal
BEFORE UPDATE ON payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'allocation_can_only_be_reversed')
  WHERE NOT (OLD.status = 'active' AND NEW.status = 'reversed' AND NEW.reversal_reason IS NOT NULL) OR NEW.id IS NOT OLD.id OR NEW.customer_payment_id IS NOT OLD.customer_payment_id OR NEW.sale_id IS NOT OLD.sale_id OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.created_by IS NOT OLD.created_by;
END;

CREATE TRIGGER tr_payment_allocations__cache_insert
AFTER INSERT ON payment_allocations
BEGIN
  UPDATE customer_payments SET unallocated_paisa = CASE WHEN customer_payments.status <> 'posted' THEN 0 ELSE customer_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE customer_payment_id = customer_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE customer_payment_id = customer_payments.id AND status = 'posted' AND cheque_state IS NOT 'bounced')
    END
  WHERE id = NEW.customer_payment_id;
END;

CREATE TRIGGER tr_payment_allocations__cache_update
AFTER UPDATE ON payment_allocations
BEGIN
  UPDATE customer_payments SET unallocated_paisa = CASE WHEN customer_payments.status <> 'posted' THEN 0 ELSE customer_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE customer_payment_id = customer_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE customer_payment_id = customer_payments.id AND status = 'posted' AND cheque_state IS NOT 'bounced')
    END
  WHERE id = NEW.customer_payment_id;
END;

CREATE TRIGGER tr_customer_payments__insert_checks
BEFORE INSERT ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'unallocated_must_equal_amount')
  WHERE NEW.unallocated_paisa <> NEW.amount_paisa;
  SELECT RAISE(ABORT, 'order_does_not_match')
  WHERE NEW.sales_order_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sales_orders o WHERE o.id = NEW.sales_order_id AND o.customer_id = NEW.customer_id);
  SELECT RAISE(ABORT, 'cash_box_of_another_location')
  WHERE NEW.method = 'cash' AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.location_id = NEW.location_id);
  SELECT RAISE(ABORT, 'return_credit_does_not_match')
  WHERE NEW.method = 'return_credit' AND (NOT EXISTS (SELECT 1 FROM sale_returns r WHERE r.id = NEW.sale_return_id AND r.status = 'posted' AND r.customer_id = NEW.customer_id AND r.total_paisa = NEW.amount_paisa) OR EXISTS (SELECT 1 FROM customer_payments c WHERE c.sale_return_id = NEW.sale_return_id AND c.status = 'posted'));
END;

CREATE TRIGGER tr_customer_payments__cash
AFTER INSERT ON customer_payments
WHEN NEW.method IN ('cash', 'bank_transfer')
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, NEW.amount_paisa, NEW.payment_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_customer_payments__ack_cash_only
BEFORE UPDATE OF acknowledged_at, acknowledged_by ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'only_cash_is_acknowledged')
  WHERE NEW.acknowledged_at IS NOT NULL AND (NEW.method <> 'cash' OR NEW.acknowledged_by IS NULL);
END;

CREATE TRIGGER tr_customer_payments__void_checks
BEFORE UPDATE OF status ON customer_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'reverse_allocations_first')
  WHERE EXISTS (SELECT 1 FROM payment_allocations WHERE customer_payment_id = OLD.id AND status = 'active');
  SELECT RAISE(ABORT, 'void_refunds_first')
  WHERE EXISTS (SELECT 1 FROM customer_refunds WHERE customer_payment_id = OLD.id AND status = 'posted');
  SELECT RAISE(ABORT, 'void_the_return_instead')
  WHERE OLD.method = 'return_credit' AND EXISTS (SELECT 1 FROM sale_returns WHERE id = OLD.sale_return_id AND status = 'posted');
END;

CREATE TRIGGER tr_customer_payments__void_effects
AFTER UPDATE OF status ON customer_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE customer_payment_id = NEW.id AND reverses_transaction_id IS NULL;
  UPDATE customer_payments SET unallocated_paisa = CASE WHEN customer_payments.status <> 'posted' THEN 0 ELSE customer_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE customer_payment_id = customer_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE customer_payment_id = customer_payments.id AND status = 'posted' AND cheque_state IS NOT 'bounced')
    END
  WHERE id = NEW.id;
END;

CREATE TRIGGER tr_customer_refunds__insert_checks
BEFORE INSERT ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'refund_does_not_match_payment')
  WHERE NOT EXISTS (SELECT 1 FROM customer_payments p WHERE p.id = NEW.customer_payment_id AND p.status = 'posted' AND p.customer_id = NEW.customer_id AND (NEW.sales_order_id IS NULL OR p.sales_order_id IS NEW.sales_order_id) AND (NEW.sale_return_id IS NULL OR p.sale_return_id IS NEW.sale_return_id));
  SELECT RAISE(ABORT, 'refund_above_unused_money')
  WHERE NEW.amount_paisa > (SELECT unallocated_paisa FROM customer_payments WHERE id = NEW.customer_payment_id);
  SELECT RAISE(ABORT, 'cheque_starts_pending')
  WHERE NEW.method = 'cheque' AND NEW.cheque_state IS NOT 'pending';
END;

CREATE TRIGGER tr_customer_refunds__effects
AFTER INSERT ON customer_refunds
BEGIN
  UPDATE customer_payments SET unallocated_paisa = CASE WHEN customer_payments.status <> 'posted' THEN 0 ELSE customer_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE customer_payment_id = customer_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE customer_payment_id = customer_payments.id AND status = 'posted' AND cheque_state IS NOT 'bounced')
    END
  WHERE id = NEW.customer_payment_id;
END;

CREATE TRIGGER tr_customer_refunds__cash
AFTER INSERT ON customer_refunds
WHEN NEW.method <> 'cheque'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_refund_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, -NEW.amount_paisa, NEW.refund_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_customer_refunds__cleared
AFTER UPDATE OF cheque_state ON customer_refunds
WHEN OLD.cheque_state IS 'pending' AND NEW.cheque_state = 'cleared'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_refund_id, created_at)
  VALUES (substr(hex(randomblob(13)), 1, 26), NEW.cash_account_id, -NEW.amount_paisa, NEW.cheque_state_date, NEW.id, datetime('now'));
END;

CREATE TRIGGER tr_customer_refunds__bounced
AFTER UPDATE OF cheque_state ON customer_refunds
WHEN OLD.cheque_state IS 'pending' AND NEW.cheque_state = 'bounced'
BEGIN
  UPDATE customer_payments SET unallocated_paisa = CASE WHEN customer_payments.status <> 'posted' THEN 0 ELSE customer_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE customer_payment_id = customer_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE customer_payment_id = customer_payments.id AND status = 'posted' AND cheque_state IS NOT 'bounced')
    END
  WHERE id = NEW.customer_payment_id;
END;

CREATE TRIGGER tr_customer_refunds__void_effects
AFTER UPDATE OF status ON customer_refunds
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO cash_transactions (id, cash_account_id, amount_paisa, txn_date, customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, reverses_transaction_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), cash_account_id, -amount_paisa, date('now', '+5 hours'), customer_payment_id, customer_refund_id, supplier_payment_id, supplier_refund_id, expense_payment_id, worker_advance_entry_id, money_transfer_id, money_entry_id, id, datetime('now')
  FROM cash_transactions WHERE customer_refund_id = NEW.id AND reverses_transaction_id IS NULL;
  UPDATE customer_payments SET unallocated_paisa = CASE WHEN customer_payments.status <> 'posted' THEN 0 ELSE customer_payments.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE customer_payment_id = customer_payments.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE customer_payment_id = customer_payments.id AND status = 'posted' AND cheque_state IS NOT 'bounced')
    END
  WHERE id = NEW.customer_payment_id;
END;

CREATE TRIGGER tr_sale_returns__seal_checks
BEFORE UPDATE OF status ON sale_returns
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'return_needs_lines')
  WHERE NOT EXISTS (SELECT 1 FROM sale_return_items ri WHERE ri.sale_return_id = NEW.id);
  SELECT RAISE(ABORT, 'return_does_not_match_invoice')
  WHERE NOT EXISTS (SELECT 1 FROM sales s WHERE s.id = NEW.sale_id AND s.status = 'posted' AND s.sale_type = 'delivery' AND s.customer_id = NEW.customer_id);
  SELECT RAISE(ABORT, 'location_cannot_hold_stock')
  WHERE NOT EXISTS (SELECT 1 FROM locations l WHERE l.id = NEW.location_id AND l.can_hold_stock = 1);
  SELECT RAISE(ABORT, 'line_not_on_invoice')
  WHERE EXISTS (SELECT 1 FROM sale_return_items ri JOIN sale_items i ON i.id = ri.sale_item_id WHERE ri.sale_return_id = NEW.id AND i.sale_id <> NEW.sale_id);
  SELECT RAISE(ABORT, 'over_return')
  WHERE EXISTS (SELECT 1 FROM sale_return_items ri JOIN sale_items i ON i.id = ri.sale_item_id WHERE ri.sale_return_id = NEW.id AND ri.base_qty_milli + (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id = i.id) + (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = i.id)) > i.base_qty_milli);
  SELECT RAISE(ABORT, 'amount_too_large')
  WHERE EXISTS (SELECT 1 FROM sale_return_items ri JOIN sale_items i ON i.id = ri.sale_item_id WHERE ri.sale_return_id = NEW.id AND 1.0 * i.net_paisa * i.base_qty_milli > 4.0e18);
  SELECT RAISE(ABORT, 'return_credit_mismatch')
  WHERE EXISTS (SELECT 1 FROM (
      SELECT ri.credit_paisa AS credit, i.net_paisa AS net, i.base_qty_milli AS sold, ri.base_qty_milli AS qty,
        (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id IN (SELECT earlier_id FROM v_sale_line_chain WHERE line_id = i.id)) AS earlier_qty,
        (SELECT COALESCE(SUM(p.base_qty_milli), 0) FROM v_posted_returns p WHERE p.sale_item_id = i.id) AS own_qty, (SELECT COALESCE(SUM(p.credit_paisa), 0) FROM v_posted_returns p WHERE p.sale_item_id = i.id) AS own_credit
      FROM sale_return_items ri JOIN sale_items i ON i.id = ri.sale_item_id WHERE ri.sale_return_id = NEW.id
    ) WHERE credit <> MAX(0, ((2 * (net * (earlier_qty + own_qty + qty)) + 100 * (sold)) / (200 * (sold))) * 100
        - CASE WHEN earlier_qty = 0 THEN 0 ELSE ((2 * (net * earlier_qty) + 100 * (sold)) / (200 * (sold))) * 100 END - own_credit));
  SELECT RAISE(ABORT, 'total_mismatch')
  WHERE NEW.total_paisa <> (SELECT SUM(credit_paisa) FROM sale_return_items ri WHERE ri.sale_return_id = NEW.id);
END;

CREATE TRIGGER tr_sale_returns__seal_effects
AFTER UPDATE OF status ON sale_returns
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_return_item_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.location_id, i.item_id, 'sale_return_restock', ri.base_qty_milli, NULL, NEW.return_date, ri.id, datetime('now')
  FROM sale_return_items ri JOIN sale_items i ON i.id = ri.sale_item_id
  WHERE ri.sale_return_id = NEW.id AND ri.condition = 'sellable';
  -- The return credit, numbered at the receiving unit.
  INSERT INTO customer_payments (id, location_id, doc_year, doc_seq, doc_no, customer_id, sale_return_id,
    payment_date, amount_paisa, method, unallocated_paisa, status, idempotency_key, created_by, session_id)
  SELECT substr(hex(randomblob(13)), 1, 26), NEW.location_id, NEW.doc_year, n.seq,
    (SELECT code FROM locations WHERE id = NEW.location_id) || '-RCP-' || NEW.doc_year || '-' || printf('%06d', n.seq),
    NEW.customer_id, NEW.id, NEW.return_date, NEW.total_paisa, 'return_credit', NEW.total_paisa, 'posted',
    'return-credit:' || NEW.id, NEW.created_by, NEW.session_id
  FROM (SELECT COALESCE(MAX(doc_seq), 0) + 1 AS seq FROM customer_payments
        WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year) n
  WHERE NEW.total_paisa > 0;
  -- Applied to the unpaid part of the same invoice first.
  INSERT INTO payment_allocations (id, customer_payment_id, sale_id, amount_paisa, status, created_by)
  SELECT substr(hex(randomblob(13)), 1, 26), p.id, s.id, MIN(p.amount_paisa, d.due), 'active', NEW.created_by
  FROM customer_payments p, sales s,
    (SELECT s2.total_paisa + s2.return_adjustment_paisa - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations
       WHERE sale_id = s2.id AND status = 'active') AS due FROM sales s2 WHERE s2.id = NEW.sale_id) d
  WHERE p.sale_return_id = NEW.id AND p.status = 'posted' AND s.id = NEW.sale_id AND d.due > 0;
END;

CREATE TRIGGER tr_sale_returns__void_checks
BEFORE UPDATE OF status ON sale_returns
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'void_refunds_first')
  WHERE EXISTS (SELECT 1 FROM customer_refunds f JOIN customer_payments p ON p.id = f.customer_payment_id WHERE p.sale_return_id = OLD.id AND f.status = 'posted');
  SELECT RAISE(ABORT, 'reverse_allocations_first')
  WHERE EXISTS (SELECT 1 FROM payment_allocations a JOIN customer_payments p ON p.id = a.customer_payment_id WHERE p.sale_return_id = OLD.id AND a.status = 'active');
  SELECT RAISE(ABORT, 'replacement_delivery_exists')
  WHERE EXISTS (SELECT 1 FROM sales WHERE replacement_for_return_id = OLD.id AND status = 'posted');
  SELECT RAISE(ABORT, 'correct_the_replacement_invoice_too')
  WHERE EXISTS (SELECT 1 FROM sales n JOIN sale_items i ON i.sale_id = n.id JOIN v_sale_line_chain c ON c.line_id = i.id JOIN sale_return_items ri ON ri.sale_item_id = c.earlier_id WHERE ri.sale_return_id = OLD.id AND n.status = 'posted');
END;

CREATE TRIGGER tr_sale_returns__void_effects
AFTER UPDATE OF status ON sale_returns
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  INSERT INTO stock_movements (id, location_id, item_id, movement_type, quantity_milli, value_paisa, movement_date, sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, reverses_movement_id, created_at)
  SELECT substr(hex(randomblob(13)), 1, 26), location_id, item_id, 'reversal', -quantity_milli, -value_paisa, date('now', '+5 hours'), sale_item_id, sale_return_item_id, purchase_receipt_item_id, supplier_return_item_id, production_batch_id, production_material_usage_id, stock_adjustment_item_id, id, datetime('now')
  FROM stock_movements WHERE sale_return_item_id IN (SELECT id FROM sale_return_items WHERE sale_return_id = NEW.id) AND reverses_movement_id IS NULL;
  UPDATE customer_payments SET status = 'void', voided_by = NEW.voided_by, voided_at = NEW.voided_at,
    void_reason = 'return voided: ' || NEW.void_reason
  WHERE sale_return_id = NEW.id AND method = 'return_credit' AND status = 'posted';
END;

CREATE TRIGGER tr_sales_order_items__not_below_dispatched
BEFORE UPDATE ON sales_order_items
BEGIN
  SELECT RAISE(ABORT, 'below_dispatched_quantity')
  WHERE (NEW.base_qty_milli < (SELECT COALESCE(SUM(i.base_qty_milli), 0) FROM sale_items i JOIN sales s ON s.id = i.sale_id WHERE i.sales_order_item_id = OLD.id AND s.status = 'posted')) OR ((NEW.item_id <> OLD.item_id OR NEW.sales_order_id <> OLD.sales_order_id) AND EXISTS (SELECT 1 FROM sale_items WHERE sales_order_item_id = OLD.id));
END;
