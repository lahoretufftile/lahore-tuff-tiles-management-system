-- Migration 0009: numbering, row protection and account rules.
-- Source of truth: docs/phase-1. A failed rule aborts the whole D1 batch.

CREATE TRIGGER tr_locations__no_delete
BEFORE DELETE ON locations
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_employees__no_delete
BEFORE DELETE ON employees
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_accounts__no_delete
BEFORE DELETE ON accounts
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_sessions__no_delete
BEFORE DELETE ON sessions
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_pin_approvals__no_delete
BEFORE DELETE ON pin_approvals
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_audit_log__no_delete
BEFORE DELETE ON audit_log
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_business_settings__no_delete
BEFORE DELETE ON business_settings
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_numbering_cases__no_delete
BEFORE DELETE ON numbering_cases
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_units__no_delete
BEFORE DELETE ON units
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_product_categories__no_delete
BEFORE DELETE ON product_categories
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_items__no_delete
BEFORE DELETE ON items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_products__no_delete
BEFORE DELETE ON products
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_raw_materials__no_delete
BEFORE DELETE ON raw_materials
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_item_unit_conversions__no_delete
BEFORE DELETE ON item_unit_conversions
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_item_stock_levels__no_delete
BEFORE DELETE ON item_stock_levels
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_product_prices__no_delete
BEFORE DELETE ON product_prices
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_customers__no_delete
BEFORE DELETE ON customers
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_customer_phones__no_delete
BEFORE DELETE ON customer_phones
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_customer_addresses__no_delete
BEFORE DELETE ON customer_addresses
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_customer_prices__no_delete
BEFORE DELETE ON customer_prices
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_sales_orders__no_delete
BEFORE DELETE ON sales_orders
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_sales_order_items__no_delete
BEFORE DELETE ON sales_order_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_sales__no_delete
BEFORE DELETE ON sales
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_sale_items__no_delete
BEFORE DELETE ON sale_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_customer_payments__no_delete
BEFORE DELETE ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_payment_allocations__no_delete
BEFORE DELETE ON payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_sale_returns__no_delete
BEFORE DELETE ON sale_returns
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_sale_return_items__no_delete
BEFORE DELETE ON sale_return_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_customer_refunds__no_delete
BEFORE DELETE ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_suppliers__no_delete
BEFORE DELETE ON suppliers
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_purchases__no_delete
BEFORE DELETE ON purchases
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_purchase_items__no_delete
BEFORE DELETE ON purchase_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_purchase_allocations__no_delete
BEFORE DELETE ON purchase_allocations
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_purchase_receipts__no_delete
BEFORE DELETE ON purchase_receipts
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_purchase_receipt_items__no_delete
BEFORE DELETE ON purchase_receipt_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_supplier_payments__no_delete
BEFORE DELETE ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_supplier_payment_allocations__no_delete
BEFORE DELETE ON supplier_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_supplier_credit_notes__no_delete
BEFORE DELETE ON supplier_credit_notes
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_supplier_return_items__no_delete
BEFORE DELETE ON supplier_return_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_supplier_refunds__no_delete
BEFORE DELETE ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_recipes__no_delete
BEFORE DELETE ON recipes
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_recipe_items__no_delete
BEFORE DELETE ON recipe_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_production_batches__no_delete
BEFORE DELETE ON production_batches
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_production_material_usage__no_delete
BEFORE DELETE ON production_material_usage
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_stock_adjustments__no_delete
BEFORE DELETE ON stock_adjustments
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_stock_adjustment_items__no_delete
BEFORE DELETE ON stock_adjustment_items
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_stock_movements__no_delete
BEFORE DELETE ON stock_movements
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_stock_balances__no_delete
BEFORE DELETE ON stock_balances
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_expense_categories__no_delete
BEFORE DELETE ON expense_categories
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_expenses__no_delete
BEFORE DELETE ON expenses
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_expense_splits__no_delete
BEFORE DELETE ON expense_splits
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_expense_payments__no_delete
BEFORE DELETE ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_expense_payment_allocations__no_delete
BEFORE DELETE ON expense_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_workers__no_delete
BEFORE DELETE ON workers
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_worker_advance_entries__no_delete
BEFORE DELETE ON worker_advance_entries
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_cash_accounts__no_delete
BEFORE DELETE ON cash_accounts
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_money_transfers__no_delete
BEFORE DELETE ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_loans__no_delete
BEFORE DELETE ON loans
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_money_entries__no_delete
BEFORE DELETE ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_cash_transactions__no_delete
BEFORE DELETE ON cash_transactions
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_assets__no_delete
BEFORE DELETE ON assets
BEGIN
  SELECT RAISE(ABORT, 'delete_forbidden');
END;

CREATE TRIGGER tr_audit_log__append_only
BEFORE UPDATE ON audit_log
BEGIN
  SELECT RAISE(ABORT, 'append_only');
END;

CREATE TRIGGER tr_stock_movements__append_only
BEFORE UPDATE ON stock_movements
BEGIN
  SELECT RAISE(ABORT, 'append_only');
END;

CREATE TRIGGER tr_cash_transactions__append_only
BEFORE UPDATE ON cash_transactions
BEGIN
  SELECT RAISE(ABORT, 'append_only');
END;

CREATE TRIGGER tr_product_prices__append_only
BEFORE UPDATE ON product_prices
BEGIN
  SELECT RAISE(ABORT, 'append_only');
END;

CREATE TRIGGER tr_customer_prices__append_only
BEFORE UPDATE ON customer_prices
BEGIN
  SELECT RAISE(ABORT, 'append_only');
END;

CREATE TRIGGER tr_locations__no_overwrite
BEFORE INSERT ON locations
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM locations WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM locations WHERE code = NEW.code);
END;

CREATE TRIGGER tr_locations__keys_fixed
BEFORE UPDATE OF id ON locations
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_employees__no_overwrite
BEFORE INSERT ON employees
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM employees WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM employees WHERE is_owner = NEW.is_owner AND is_owner = 1 AND NEW.is_owner = 1);
END;

CREATE TRIGGER tr_employees__keys_fixed
BEFORE UPDATE OF id ON employees
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_accounts__no_overwrite
BEFORE INSERT ON accounts
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM accounts WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM accounts WHERE account_type = NEW.account_type)
    OR EXISTS (SELECT 1 FROM accounts WHERE username = NEW.username);
END;

CREATE TRIGGER tr_accounts__keys_fixed
BEFORE UPDATE OF id ON accounts
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_sessions__no_overwrite
BEFORE INSERT ON sessions
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM sessions WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM sessions WHERE token_hash = NEW.token_hash);
END;

CREATE TRIGGER tr_sessions__keys_fixed
BEFORE UPDATE OF id ON sessions
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_pin_approvals__no_overwrite
BEFORE INSERT ON pin_approvals
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM pin_approvals WHERE id = NEW.id);
END;

CREATE TRIGGER tr_pin_approvals__keys_fixed
BEFORE UPDATE OF id ON pin_approvals
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_audit_log__no_overwrite
BEFORE INSERT ON audit_log
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM audit_log WHERE id = NEW.id);
END;

CREATE TRIGGER tr_audit_log__keys_fixed
BEFORE UPDATE OF id ON audit_log
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_business_settings__no_overwrite
BEFORE INSERT ON business_settings
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM business_settings WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM business_settings WHERE setting_key = NEW.setting_key);
END;

CREATE TRIGGER tr_business_settings__keys_fixed
BEFORE UPDATE OF id ON business_settings
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_numbering_cases__no_overwrite
BEFORE INSERT ON numbering_cases
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM numbering_cases WHERE id = NEW.id);
END;

CREATE TRIGGER tr_numbering_cases__keys_fixed
BEFORE UPDATE OF id ON numbering_cases
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_units__no_overwrite
BEFORE INSERT ON units
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM units WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM units WHERE code = NEW.code);
END;

CREATE TRIGGER tr_units__keys_fixed
BEFORE UPDATE OF id ON units
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_product_categories__no_overwrite
BEFORE INSERT ON product_categories
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM product_categories WHERE id = NEW.id);
END;

CREATE TRIGGER tr_product_categories__keys_fixed
BEFORE UPDATE OF id ON product_categories
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_items__no_overwrite
BEFORE INSERT ON items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM items WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM items WHERE code = NEW.code);
END;

CREATE TRIGGER tr_items__keys_fixed
BEFORE UPDATE OF id ON items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_products__no_overwrite
BEFORE INSERT ON products
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM products WHERE item_id = NEW.item_id);
END;

CREATE TRIGGER tr_raw_materials__no_overwrite
BEFORE INSERT ON raw_materials
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM raw_materials WHERE item_id = NEW.item_id);
END;

CREATE TRIGGER tr_item_unit_conversions__no_overwrite
BEFORE INSERT ON item_unit_conversions
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM item_unit_conversions WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM item_unit_conversions WHERE item_id = NEW.item_id AND unit_id = NEW.unit_id);
END;

CREATE TRIGGER tr_item_unit_conversions__keys_fixed
BEFORE UPDATE OF id ON item_unit_conversions
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_item_stock_levels__no_overwrite
BEFORE INSERT ON item_stock_levels
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM item_stock_levels WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM item_stock_levels WHERE item_id = NEW.item_id AND location_id = NEW.location_id);
END;

CREATE TRIGGER tr_item_stock_levels__keys_fixed
BEFORE UPDATE OF id ON item_stock_levels
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_product_prices__no_overwrite
BEFORE INSERT ON product_prices
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM product_prices WHERE id = NEW.id);
END;

CREATE TRIGGER tr_product_prices__keys_fixed
BEFORE UPDATE OF id ON product_prices
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_customers__no_overwrite
BEFORE INSERT ON customers
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM customers WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM customers WHERE code = NEW.code);
END;

CREATE TRIGGER tr_customers__keys_fixed
BEFORE UPDATE OF id ON customers
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_customer_phones__no_overwrite
BEFORE INSERT ON customer_phones
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM customer_phones WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM customer_phones WHERE customer_id = NEW.customer_id AND is_primary = 1 AND NEW.is_primary = 1);
END;

CREATE TRIGGER tr_customer_phones__keys_fixed
BEFORE UPDATE OF id ON customer_phones
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_customer_addresses__no_overwrite
BEFORE INSERT ON customer_addresses
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM customer_addresses WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM customer_addresses WHERE customer_id = NEW.customer_id AND is_primary = 1 AND NEW.is_primary = 1);
END;

CREATE TRIGGER tr_customer_addresses__keys_fixed
BEFORE UPDATE OF id ON customer_addresses
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_customer_prices__no_overwrite
BEFORE INSERT ON customer_prices
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM customer_prices WHERE id = NEW.id);
END;

CREATE TRIGGER tr_customer_prices__keys_fixed
BEFORE UPDATE OF id ON customer_prices
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_sales_orders__no_overwrite
BEFORE INSERT ON sales_orders
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM sales_orders WHERE id = NEW.id);
END;

CREATE TRIGGER tr_sales_orders__keys_fixed
BEFORE UPDATE OF id ON sales_orders
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_sales_order_items__no_overwrite
BEFORE INSERT ON sales_order_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM sales_order_items WHERE id = NEW.id);
END;

CREATE TRIGGER tr_sales_order_items__keys_fixed
BEFORE UPDATE OF id ON sales_order_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_sales__no_overwrite
BEFORE INSERT ON sales
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM sales WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM sales WHERE idempotency_key = NEW.idempotency_key)
    OR EXISTS (SELECT 1 FROM sales WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year AND doc_seq = NEW.doc_seq)
    OR EXISTS (SELECT 1 FROM sales WHERE doc_no = NEW.doc_no)
    OR EXISTS (SELECT 1 FROM sales WHERE replaces_id = NEW.replaces_id);
END;

CREATE TRIGGER tr_sales__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON sales
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_sale_items__no_overwrite
BEFORE INSERT ON sale_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM sale_items WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM sale_items WHERE replaces_sale_item_id = NEW.replaces_sale_item_id)
    OR EXISTS (SELECT 1 FROM sale_items WHERE sale_id = NEW.sale_id AND line_no = NEW.line_no);
END;

CREATE TRIGGER tr_sale_items__keys_fixed
BEFORE UPDATE OF id, replaces_sale_item_id ON sale_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.replaces_sale_item_id IS NOT OLD.replaces_sale_item_id;
END;

CREATE TRIGGER tr_customer_payments__no_overwrite
BEFORE INSERT ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM customer_payments WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM customer_payments WHERE idempotency_key = NEW.idempotency_key)
    OR EXISTS (SELECT 1 FROM customer_payments WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year AND doc_seq = NEW.doc_seq)
    OR EXISTS (SELECT 1 FROM customer_payments WHERE doc_no = NEW.doc_no);
END;

CREATE TRIGGER tr_customer_payments__keys_fixed
BEFORE UPDATE OF id, idempotency_key ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key;
END;

CREATE TRIGGER tr_payment_allocations__no_overwrite
BEFORE INSERT ON payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM payment_allocations WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM payment_allocations WHERE customer_payment_id = NEW.customer_payment_id AND sale_id = NEW.sale_id AND status = 'active' AND NEW.status = 'active');
END;

CREATE TRIGGER tr_payment_allocations__keys_fixed
BEFORE UPDATE OF id ON payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_sale_returns__no_overwrite
BEFORE INSERT ON sale_returns
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM sale_returns WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM sale_returns WHERE idempotency_key = NEW.idempotency_key)
    OR EXISTS (SELECT 1 FROM sale_returns WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year AND doc_seq = NEW.doc_seq)
    OR EXISTS (SELECT 1 FROM sale_returns WHERE doc_no = NEW.doc_no);
END;

CREATE TRIGGER tr_sale_returns__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON sale_returns
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_sale_return_items__no_overwrite
BEFORE INSERT ON sale_return_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM sale_return_items WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM sale_return_items WHERE sale_return_id = NEW.sale_return_id AND sale_item_id = NEW.sale_item_id);
END;

CREATE TRIGGER tr_sale_return_items__keys_fixed
BEFORE UPDATE OF id ON sale_return_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_customer_refunds__no_overwrite
BEFORE INSERT ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM customer_refunds WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM customer_refunds WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_customer_refunds__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_suppliers__no_overwrite
BEFORE INSERT ON suppliers
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM suppliers WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM suppliers WHERE code = NEW.code);
END;

CREATE TRIGGER tr_suppliers__keys_fixed
BEFORE UPDATE OF id ON suppliers
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_purchases__no_overwrite
BEFORE INSERT ON purchases
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM purchases WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM purchases WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_purchases__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON purchases
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_purchase_items__no_overwrite
BEFORE INSERT ON purchase_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM purchase_items WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM purchase_items WHERE purchase_id = NEW.purchase_id AND line_no = NEW.line_no);
END;

CREATE TRIGGER tr_purchase_items__keys_fixed
BEFORE UPDATE OF id ON purchase_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_purchase_allocations__no_overwrite
BEFORE INSERT ON purchase_allocations
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM purchase_allocations WHERE id = NEW.id);
END;

CREATE TRIGGER tr_purchase_allocations__keys_fixed
BEFORE UPDATE OF id ON purchase_allocations
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_purchase_receipts__no_overwrite
BEFORE INSERT ON purchase_receipts
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM purchase_receipts WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM purchase_receipts WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_purchase_receipts__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON purchase_receipts
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_purchase_receipt_items__no_overwrite
BEFORE INSERT ON purchase_receipt_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM purchase_receipt_items WHERE id = NEW.id);
END;

CREATE TRIGGER tr_purchase_receipt_items__keys_fixed
BEFORE UPDATE OF id ON purchase_receipt_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_supplier_payments__no_overwrite
BEFORE INSERT ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM supplier_payments WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM supplier_payments WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_supplier_payments__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_supplier_payment_allocations__no_overwrite
BEFORE INSERT ON supplier_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM supplier_payment_allocations WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM supplier_payment_allocations WHERE supplier_payment_id = NEW.supplier_payment_id AND purchase_id = NEW.purchase_id AND status = 'active' AND NEW.status = 'active');
END;

CREATE TRIGGER tr_supplier_payment_allocations__keys_fixed
BEFORE UPDATE OF id ON supplier_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_supplier_credit_notes__no_overwrite
BEFORE INSERT ON supplier_credit_notes
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM supplier_credit_notes WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM supplier_credit_notes WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_supplier_credit_notes__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON supplier_credit_notes
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_supplier_return_items__no_overwrite
BEFORE INSERT ON supplier_return_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM supplier_return_items WHERE id = NEW.id);
END;

CREATE TRIGGER tr_supplier_return_items__keys_fixed
BEFORE UPDATE OF id ON supplier_return_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_supplier_refunds__no_overwrite
BEFORE INSERT ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM supplier_refunds WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM supplier_refunds WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_supplier_refunds__keys_fixed
BEFORE UPDATE OF id, idempotency_key ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key;
END;

CREATE TRIGGER tr_recipes__no_overwrite
BEFORE INSERT ON recipes
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM recipes WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM recipes WHERE product_id = NEW.product_id AND is_active = 1 AND NEW.is_active = 1);
END;

CREATE TRIGGER tr_recipes__keys_fixed
BEFORE UPDATE OF id ON recipes
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_recipe_items__no_overwrite
BEFORE INSERT ON recipe_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM recipe_items WHERE id = NEW.id);
END;

CREATE TRIGGER tr_recipe_items__keys_fixed
BEFORE UPDATE OF id ON recipe_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_production_batches__no_overwrite
BEFORE INSERT ON production_batches
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM production_batches WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM production_batches WHERE idempotency_key = NEW.idempotency_key)
    OR EXISTS (SELECT 1 FROM production_batches WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year AND doc_seq = NEW.doc_seq)
    OR EXISTS (SELECT 1 FROM production_batches WHERE doc_no = NEW.doc_no);
END;

CREATE TRIGGER tr_production_batches__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON production_batches
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_production_material_usage__no_overwrite
BEFORE INSERT ON production_material_usage
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM production_material_usage WHERE id = NEW.id);
END;

CREATE TRIGGER tr_production_material_usage__keys_fixed
BEFORE UPDATE OF id ON production_material_usage
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_stock_adjustments__no_overwrite
BEFORE INSERT ON stock_adjustments
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM stock_adjustments WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM stock_adjustments WHERE idempotency_key = NEW.idempotency_key)
    OR EXISTS (SELECT 1 FROM stock_adjustments WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year AND doc_seq = NEW.doc_seq)
    OR EXISTS (SELECT 1 FROM stock_adjustments WHERE doc_no = NEW.doc_no);
END;

CREATE TRIGGER tr_stock_adjustments__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON stock_adjustments
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_stock_adjustment_items__no_overwrite
BEFORE INSERT ON stock_adjustment_items
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM stock_adjustment_items WHERE id = NEW.id);
END;

CREATE TRIGGER tr_stock_adjustment_items__keys_fixed
BEFORE UPDATE OF id ON stock_adjustment_items
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_stock_movements__no_overwrite
BEFORE INSERT ON stock_movements
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM stock_movements WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE seq = NEW.seq)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE reverses_movement_id = NEW.reverses_movement_id)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE sale_item_id = NEW.sale_item_id AND movement_type = NEW.movement_type AND sale_item_id IS NOT NULL AND reverses_movement_id IS NULL AND NEW.sale_item_id IS NOT NULL AND NEW.reverses_movement_id IS NULL)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE sale_return_item_id = NEW.sale_return_item_id AND movement_type = NEW.movement_type AND sale_return_item_id IS NOT NULL AND reverses_movement_id IS NULL AND NEW.sale_return_item_id IS NOT NULL AND NEW.reverses_movement_id IS NULL)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE purchase_receipt_item_id = NEW.purchase_receipt_item_id AND movement_type = NEW.movement_type AND purchase_receipt_item_id IS NOT NULL AND reverses_movement_id IS NULL AND NEW.purchase_receipt_item_id IS NOT NULL AND NEW.reverses_movement_id IS NULL)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE supplier_return_item_id = NEW.supplier_return_item_id AND movement_type = NEW.movement_type AND supplier_return_item_id IS NOT NULL AND reverses_movement_id IS NULL AND NEW.supplier_return_item_id IS NOT NULL AND NEW.reverses_movement_id IS NULL)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE production_batch_id = NEW.production_batch_id AND movement_type = NEW.movement_type AND production_batch_id IS NOT NULL AND reverses_movement_id IS NULL AND NEW.production_batch_id IS NOT NULL AND NEW.reverses_movement_id IS NULL)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE production_material_usage_id = NEW.production_material_usage_id AND movement_type = NEW.movement_type AND production_material_usage_id IS NOT NULL AND reverses_movement_id IS NULL AND NEW.production_material_usage_id IS NOT NULL AND NEW.reverses_movement_id IS NULL)
    OR EXISTS (SELECT 1 FROM stock_movements WHERE stock_adjustment_item_id = NEW.stock_adjustment_item_id AND movement_type = NEW.movement_type AND stock_adjustment_item_id IS NOT NULL AND reverses_movement_id IS NULL AND NEW.stock_adjustment_item_id IS NOT NULL AND NEW.reverses_movement_id IS NULL);
END;

CREATE TRIGGER tr_stock_movements__keys_fixed
BEFORE UPDATE OF id ON stock_movements
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_stock_balances__no_overwrite
BEFORE INSERT ON stock_balances
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM stock_balances WHERE location_id = NEW.location_id AND item_id = NEW.item_id)
    OR EXISTS (SELECT 1 FROM stock_balances WHERE last_movement_id = NEW.last_movement_id);
END;

CREATE TRIGGER tr_expense_categories__no_overwrite
BEFORE INSERT ON expense_categories
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM expense_categories WHERE id = NEW.id);
END;

CREATE TRIGGER tr_expense_categories__keys_fixed
BEFORE UPDATE OF id ON expense_categories
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_expenses__no_overwrite
BEFORE INSERT ON expenses
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM expenses WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM expenses WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_expenses__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON expenses
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_expense_splits__no_overwrite
BEFORE INSERT ON expense_splits
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM expense_splits WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM expense_splits WHERE expense_id = NEW.expense_id AND location_id = NEW.location_id);
END;

CREATE TRIGGER tr_expense_splits__keys_fixed
BEFORE UPDATE OF id ON expense_splits
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_expense_payments__no_overwrite
BEFORE INSERT ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM expense_payments WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM expense_payments WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_expense_payments__keys_fixed
BEFORE UPDATE OF id, idempotency_key, replaces_id ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.replaces_id IS NOT OLD.replaces_id;
END;

CREATE TRIGGER tr_expense_payment_allocations__no_overwrite
BEFORE INSERT ON expense_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM expense_payment_allocations WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM expense_payment_allocations WHERE expense_payment_id = NEW.expense_payment_id AND expense_id = NEW.expense_id AND status = 'active' AND NEW.status = 'active');
END;

CREATE TRIGGER tr_expense_payment_allocations__keys_fixed
BEFORE UPDATE OF id ON expense_payment_allocations
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_workers__no_overwrite
BEFORE INSERT ON workers
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM workers WHERE id = NEW.id);
END;

CREATE TRIGGER tr_workers__keys_fixed
BEFORE UPDATE OF id ON workers
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_worker_advance_entries__no_overwrite
BEFORE INSERT ON worker_advance_entries
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM worker_advance_entries WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM worker_advance_entries WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_worker_advance_entries__keys_fixed
BEFORE UPDATE OF id, idempotency_key ON worker_advance_entries
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key;
END;

CREATE TRIGGER tr_cash_accounts__no_overwrite
BEFORE INSERT ON cash_accounts
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM cash_accounts WHERE id = NEW.id);
END;

CREATE TRIGGER tr_cash_accounts__keys_fixed
BEFORE UPDATE OF id ON cash_accounts
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_money_transfers__no_overwrite
BEFORE INSERT ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM money_transfers WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM money_transfers WHERE idempotency_key = NEW.idempotency_key)
    OR EXISTS (SELECT 1 FROM money_transfers WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year AND doc_seq = NEW.doc_seq)
    OR EXISTS (SELECT 1 FROM money_transfers WHERE doc_no = NEW.doc_no);
END;

CREATE TRIGGER tr_money_transfers__keys_fixed
BEFORE UPDATE OF id, idempotency_key ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key;
END;

CREATE TRIGGER tr_loans__no_overwrite
BEFORE INSERT ON loans
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM loans WHERE id = NEW.id);
END;

CREATE TRIGGER tr_loans__keys_fixed
BEFORE UPDATE OF id ON loans
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_money_entries__no_overwrite
BEFORE INSERT ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM money_entries WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM money_entries WHERE idempotency_key = NEW.idempotency_key);
END;

CREATE TRIGGER tr_money_entries__keys_fixed
BEFORE UPDATE OF id, idempotency_key ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.idempotency_key IS NOT OLD.idempotency_key;
END;

CREATE TRIGGER tr_cash_transactions__no_overwrite
BEFORE INSERT ON cash_transactions
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM cash_transactions WHERE id = NEW.id)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE reverses_transaction_id = NEW.reverses_transaction_id)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE customer_payment_id = NEW.customer_payment_id AND customer_payment_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.customer_payment_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE customer_refund_id = NEW.customer_refund_id AND customer_refund_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.customer_refund_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE supplier_payment_id = NEW.supplier_payment_id AND supplier_payment_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.supplier_payment_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE supplier_refund_id = NEW.supplier_refund_id AND supplier_refund_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.supplier_refund_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE expense_payment_id = NEW.expense_payment_id AND expense_payment_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.expense_payment_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE worker_advance_entry_id = NEW.worker_advance_entry_id AND worker_advance_entry_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.worker_advance_entry_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE money_transfer_id = NEW.money_transfer_id AND (amount_paisa > 0) = (NEW.amount_paisa > 0) AND money_transfer_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.money_transfer_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL)
    OR EXISTS (SELECT 1 FROM cash_transactions WHERE money_entry_id = NEW.money_entry_id AND money_entry_id IS NOT NULL AND reverses_transaction_id IS NULL AND NEW.money_entry_id IS NOT NULL AND NEW.reverses_transaction_id IS NULL);
END;

CREATE TRIGGER tr_cash_transactions__keys_fixed
BEFORE UPDATE OF id ON cash_transactions
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_assets__no_overwrite
BEFORE INSERT ON assets
BEGIN
  SELECT RAISE(ABORT, 'row_already_exists')
  WHERE EXISTS (SELECT 1 FROM assets WHERE id = NEW.id);
END;

CREATE TRIGGER tr_assets__keys_fixed
BEFORE UPDATE OF id ON assets
BEGIN
  SELECT RAISE(ABORT, 'key_is_fixed')
  WHERE NEW.id IS NOT OLD.id;
END;

CREATE TRIGGER tr_sales__insert_rules
BEFORE INSERT ON sales
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_sales__frozen
BEFORE UPDATE ON sales
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.sale_type IS NOT OLD.sale_type OR NEW.customer_id IS NOT OLD.customer_id OR NEW.sales_order_id IS NOT OLD.sales_order_id OR NEW.replacement_for_return_id IS NOT OLD.replacement_for_return_id OR NEW.sale_date IS NOT OLD.sale_date OR NEW.fulfilment IS NOT OLD.fulfilment OR NEW.address_id IS NOT OLD.address_id OR NEW.vehicle_no IS NOT OLD.vehicle_no OR NEW.driver_name IS NOT OLD.driver_name OR NEW.subtotal_paisa IS NOT OLD.subtotal_paisa OR NEW.line_discount_paisa IS NOT OLD.line_discount_paisa OR NEW.invoice_discount_paisa IS NOT OLD.invoice_discount_paisa OR NEW.delivery_charge_paisa IS NOT OLD.delivery_charge_paisa OR NEW.total_paisa IS NOT OLD.total_paisa OR NEW.return_adjustment_paisa IS NOT OLD.return_adjustment_paisa OR NEW.notes IS NOT OLD.notes OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'set_only_once')
  WHERE NEW.delivered_confirmed_at IS NOT OLD.delivered_confirmed_at AND (OLD.delivered_confirmed_at IS NOT NULL OR OLD.status <> 'posted' OR NEW.status <> 'posted');
  SELECT RAISE(ABORT, 'set_only_once')
  WHERE NEW.delivered_confirmed_by IS NOT OLD.delivered_confirmed_by AND (OLD.delivered_confirmed_by IS NOT NULL OR OLD.status <> 'posted' OR NEW.status <> 'posted');
END;

CREATE TRIGGER tr_sales__replaces_void
BEFORE UPDATE OF status ON sales
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sales o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_sales__use_void_approval
AFTER UPDATE OF status ON sales
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_customer_payments__insert_rules
BEFORE INSERT ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'posted';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_customer_payments__frozen
BEFORE UPDATE ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.customer_id IS NOT OLD.customer_id OR NEW.sales_order_id IS NOT OLD.sales_order_id OR NEW.sale_return_id IS NOT OLD.sale_return_id OR NEW.payment_date IS NOT OLD.payment_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.method IS NOT OLD.method OR NEW.cash_account_id IS NOT OLD.cash_account_id OR NEW.reference_no IS NOT OLD.reference_no OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'set_only_once')
  WHERE NEW.acknowledged_at IS NOT OLD.acknowledged_at AND (OLD.acknowledged_at IS NOT NULL OR OLD.status <> 'posted' OR NEW.status <> 'posted');
  SELECT RAISE(ABORT, 'set_only_once')
  WHERE NEW.acknowledged_by IS NOT OLD.acknowledged_by AND (OLD.acknowledged_by IS NOT NULL OR OLD.status <> 'posted' OR NEW.status <> 'posted');
  SELECT RAISE(ABORT, 'cached_value_is_maintained')
  WHERE NEW.unallocated_paisa IS NOT OLD.unallocated_paisa AND NEW.unallocated_paisa IS NOT (CASE WHEN NEW.status <> 'posted' THEN 0 ELSE NEW.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM payment_allocations WHERE customer_payment_id = NEW.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM customer_refunds WHERE customer_payment_id = NEW.id AND status = 'posted' AND cheque_state IS NOT 'bounced')
    END);
  SELECT RAISE(ABORT, 'correction_link_refused')
  WHERE NEW.replaces_id IS NOT OLD.replaces_id AND NOT (
      OLD.replaces_id IS NULL AND OLD.status = 'posted' AND NEW.status = 'posted' AND NEW.replaces_id <> NEW.id
      AND EXISTS (SELECT 1 FROM customer_payments o WHERE o.id = NEW.replaces_id AND o.status = 'void')
      AND NOT EXISTS (SELECT 1 FROM customer_payments o WHERE o.replaces_id = NEW.replaces_id));
END;

CREATE TRIGGER tr_customer_payments__replaces_void
BEFORE INSERT ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM customer_payments o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_customer_payments__use_void_approval
AFTER UPDATE OF status ON customer_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_sale_returns__insert_rules
BEFORE INSERT ON sale_returns
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_sale_returns__frozen
BEFORE UPDATE ON sale_returns
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.sale_id IS NOT OLD.sale_id OR NEW.customer_id IS NOT OLD.customer_id OR NEW.return_date IS NOT OLD.return_date OR NEW.settlement IS NOT OLD.settlement OR NEW.total_paisa IS NOT OLD.total_paisa OR NEW.reason IS NOT OLD.reason OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
END;

CREATE TRIGGER tr_sale_returns__replaces_void
BEFORE UPDATE OF status ON sale_returns
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM sale_returns o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_sale_returns__use_void_approval
AFTER UPDATE OF status ON sale_returns
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_customer_refunds__insert_rules
BEFORE INSERT ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'posted';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_customer_refunds__frozen
BEFORE UPDATE ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.customer_id IS NOT OLD.customer_id OR NEW.customer_payment_id IS NOT OLD.customer_payment_id OR NEW.sales_order_id IS NOT OLD.sales_order_id OR NEW.sale_return_id IS NOT OLD.sale_return_id OR NEW.cash_account_id IS NOT OLD.cash_account_id OR NEW.refund_date IS NOT OLD.refund_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.method IS NOT OLD.method OR NEW.reference_no IS NOT OLD.reference_no OR NEW.reason IS NOT OLD.reason OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.approval_id IS NOT OLD.approval_id OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'invalid_cheque_change')
  WHERE OLD.status <> 'unsealed' AND (NEW.cheque_state IS NOT OLD.cheque_state OR NEW.cheque_state_date IS NOT OLD.cheque_state_date) AND NOT (OLD.status = 'posted' AND NEW.status = 'posted' AND OLD.cheque_state IS 'pending' AND NEW.cheque_state IN ('cleared', 'bounced') AND NEW.cheque_state_date IS NOT NULL);
END;

CREATE TRIGGER tr_customer_refunds__replaces_void
BEFORE INSERT ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM customer_refunds o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_customer_refunds__use_approval
AFTER INSERT ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.approval_id;
END;

CREATE TRIGGER tr_customer_refunds__use_void_approval
AFTER UPDATE OF status ON customer_refunds
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_purchases__insert_rules
BEFORE INSERT ON purchases
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_purchases__frozen
BEFORE UPDATE ON purchases
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.supplier_id IS NOT OLD.supplier_id OR NEW.purchase_type IS NOT OLD.purchase_type OR NEW.purchase_date IS NOT OLD.purchase_date OR NEW.supplier_ref IS NOT OLD.supplier_ref OR NEW.total_paisa IS NOT OLD.total_paisa OR NEW.discount_paisa IS NOT OLD.discount_paisa OR NEW.notes IS NOT OLD.notes OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
END;

CREATE TRIGGER tr_purchases__replaces_void
BEFORE UPDATE OF status ON purchases
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM purchases o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_purchases__use_void_approval
AFTER UPDATE OF status ON purchases
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_purchase_receipts__insert_rules
BEFORE INSERT ON purchase_receipts
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_purchase_receipts__frozen
BEFORE UPDATE ON purchase_receipts
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.purchase_id IS NOT OLD.purchase_id OR NEW.location_id IS NOT OLD.location_id OR NEW.receipt_date IS NOT OLD.receipt_date OR NEW.notes IS NOT OLD.notes OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
END;

CREATE TRIGGER tr_purchase_receipts__replaces_void
BEFORE UPDATE OF status ON purchase_receipts
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM purchase_receipts o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_purchase_receipts__use_void_approval
AFTER UPDATE OF status ON purchase_receipts
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_supplier_payments__insert_rules
BEFORE INSERT ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'posted';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_supplier_payments__frozen
BEFORE UPDATE ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.supplier_id IS NOT OLD.supplier_id OR NEW.payment_date IS NOT OLD.payment_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.method IS NOT OLD.method OR NEW.cash_account_id IS NOT OLD.cash_account_id OR NEW.reference_no IS NOT OLD.reference_no OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'invalid_cheque_change')
  WHERE OLD.status <> 'unsealed' AND (NEW.cheque_state IS NOT OLD.cheque_state OR NEW.cheque_state_date IS NOT OLD.cheque_state_date) AND NOT (OLD.status = 'posted' AND NEW.status = 'posted' AND OLD.cheque_state IS 'pending' AND NEW.cheque_state IN ('cleared', 'bounced') AND NEW.cheque_state_date IS NOT NULL);
  SELECT RAISE(ABORT, 'cached_value_is_maintained')
  WHERE NEW.unallocated_paisa IS NOT OLD.unallocated_paisa AND NEW.unallocated_paisa IS NOT (CASE WHEN NEW.status <> 'posted' OR NEW.cheque_state IS 'bounced' THEN 0 ELSE NEW.amount_paisa
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_payment_allocations WHERE supplier_payment_id = NEW.id AND status = 'active')
      - (SELECT COALESCE(SUM(amount_paisa), 0) FROM supplier_refunds WHERE supplier_payment_id = NEW.id AND status = 'posted')
    END);
END;

CREATE TRIGGER tr_supplier_payments__replaces_void
BEFORE INSERT ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_payments o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_supplier_payments__use_void_approval
AFTER UPDATE OF status ON supplier_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_supplier_credit_notes__insert_rules
BEFORE INSERT ON supplier_credit_notes
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_supplier_credit_notes__frozen
BEFORE UPDATE ON supplier_credit_notes
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.supplier_id IS NOT OLD.supplier_id OR NEW.purchase_id IS NOT OLD.purchase_id OR NEW.purchase_item_id IS NOT OLD.purchase_item_id OR NEW.kind IS NOT OLD.kind OR NEW.note_date IS NOT OLD.note_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.supplier_ref IS NOT OLD.supplier_ref OR NEW.reason IS NOT OLD.reason OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.approval_id IS NOT OLD.approval_id OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
END;

CREATE TRIGGER tr_supplier_credit_notes__replaces_void
BEFORE UPDATE OF status ON supplier_credit_notes
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_credit_notes o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_supplier_credit_notes__use_approval
AFTER UPDATE OF status ON supplier_credit_notes
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.approval_id;
END;

CREATE TRIGGER tr_supplier_credit_notes__use_void_approval
AFTER UPDATE OF status ON supplier_credit_notes
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_supplier_refunds__insert_rules
BEFORE INSERT ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'posted';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_supplier_refunds__frozen
BEFORE UPDATE ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.supplier_id IS NOT OLD.supplier_id OR NEW.supplier_credit_note_id IS NOT OLD.supplier_credit_note_id OR NEW.supplier_payment_id IS NOT OLD.supplier_payment_id OR NEW.purchase_id IS NOT OLD.purchase_id OR NEW.cash_account_id IS NOT OLD.cash_account_id OR NEW.refund_date IS NOT OLD.refund_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.method IS NOT OLD.method OR NEW.reference_no IS NOT OLD.reference_no OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.approval_id IS NOT OLD.approval_id OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'correction_link_refused')
  WHERE NEW.replaces_id IS NOT OLD.replaces_id AND NOT (
      OLD.replaces_id IS NULL AND OLD.status = 'posted' AND NEW.status = 'posted' AND NEW.replaces_id <> NEW.id
      AND EXISTS (SELECT 1 FROM supplier_refunds o WHERE o.id = NEW.replaces_id AND o.status = 'void')
      AND NOT EXISTS (SELECT 1 FROM supplier_refunds o WHERE o.replaces_id = NEW.replaces_id));
END;

CREATE TRIGGER tr_supplier_refunds__replaces_void
BEFORE INSERT ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier_refunds o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_supplier_refunds__use_approval
AFTER INSERT ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.approval_id;
END;

CREATE TRIGGER tr_supplier_refunds__use_void_approval
AFTER UPDATE OF status ON supplier_refunds
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_production_batches__insert_rules
BEFORE INSERT ON production_batches
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_production_batches__frozen
BEFORE UPDATE ON production_batches
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.batch_date IS NOT OLD.batch_date OR NEW.product_id IS NOT OLD.product_id OR NEW.recipe_id IS NOT OLD.recipe_id OR NEW.good_qty_milli IS NOT OLD.good_qty_milli OR NEW.damaged_qty_milli IS NOT OLD.damaged_qty_milli OR NEW.notes IS NOT OLD.notes OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
END;

CREATE TRIGGER tr_production_batches__replaces_void
BEFORE UPDATE OF status ON production_batches
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM production_batches o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_production_batches__use_void_approval
AFTER UPDATE OF status ON production_batches
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_stock_adjustments__insert_rules
BEFORE INSERT ON stock_adjustments
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_stock_adjustments__frozen
BEFORE UPDATE ON stock_adjustments
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.adjustment_type IS NOT OLD.adjustment_type OR NEW.adjustment_date IS NOT OLD.adjustment_date OR NEW.reason IS NOT OLD.reason OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.approval_id IS NOT OLD.approval_id OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
END;

CREATE TRIGGER tr_stock_adjustments__replaces_void
BEFORE UPDATE OF status ON stock_adjustments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM stock_adjustments o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_stock_adjustments__use_approval
AFTER UPDATE OF status ON stock_adjustments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.approval_id;
END;

CREATE TRIGGER tr_stock_adjustments__use_void_approval
AFTER UPDATE OF status ON stock_adjustments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_expenses__insert_rules
BEFORE INSERT ON expenses
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_expenses__frozen
BEFORE UPDATE ON expenses
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.category_id IS NOT OLD.category_id OR NEW.expense_date IS NOT OLD.expense_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.payee IS NOT OLD.payee OR NEW.worker_id IS NOT OLD.worker_id OR NEW.description IS NOT OLD.description OR NEW.receipt_ref IS NOT OLD.receipt_ref OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
END;

CREATE TRIGGER tr_expenses__replaces_void
BEFORE UPDATE OF status ON expenses
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM expenses o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_expenses__use_void_approval
AFTER UPDATE OF status ON expenses
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_expense_payments__insert_rules
BEFORE INSERT ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'unsealed';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_expense_payments__frozen
BEFORE UPDATE ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.cash_account_id IS NOT OLD.cash_account_id OR NEW.payment_date IS NOT OLD.payment_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.method IS NOT OLD.method OR NEW.reference_no IS NOT OLD.reference_no OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id OR NEW.replaces_id IS NOT OLD.replaces_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'invalid_cheque_change')
  WHERE OLD.status <> 'unsealed' AND (NEW.cheque_state IS NOT OLD.cheque_state OR NEW.cheque_state_date IS NOT OLD.cheque_state_date) AND NOT (OLD.status = 'posted' AND NEW.status = 'posted' AND OLD.cheque_state IS 'pending' AND NEW.cheque_state IN ('cleared', 'bounced') AND NEW.cheque_state_date IS NOT NULL);
END;

CREATE TRIGGER tr_expense_payments__replaces_void
BEFORE UPDATE OF status ON expense_payments
WHEN OLD.status = 'unsealed' AND NEW.status = 'posted'
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM expense_payments o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_expense_payments__use_void_approval
AFTER UPDATE OF status ON expense_payments
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_worker_advance_entries__insert_rules
BEFORE INSERT ON worker_advance_entries
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'posted';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_worker_advance_entries__frozen
BEFORE UPDATE ON worker_advance_entries
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.worker_id IS NOT OLD.worker_id OR NEW.entry_date IS NOT OLD.entry_date OR NEW.entry_type IS NOT OLD.entry_type OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.cash_account_id IS NOT OLD.cash_account_id OR NEW.expense_id IS NOT OLD.expense_id OR NEW.notes IS NOT OLD.notes OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'correction_link_refused')
  WHERE NEW.replaces_id IS NOT OLD.replaces_id AND NOT (
      OLD.replaces_id IS NULL AND OLD.status = 'posted' AND NEW.status = 'posted' AND NEW.replaces_id <> NEW.id
      AND EXISTS (SELECT 1 FROM worker_advance_entries o WHERE o.id = NEW.replaces_id AND o.status = 'void')
      AND NOT EXISTS (SELECT 1 FROM worker_advance_entries o WHERE o.replaces_id = NEW.replaces_id));
END;

CREATE TRIGGER tr_worker_advance_entries__replaces_void
BEFORE INSERT ON worker_advance_entries
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM worker_advance_entries o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_worker_advance_entries__use_void_approval
AFTER UPDATE OF status ON worker_advance_entries
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_money_transfers__insert_rules
BEFORE INSERT ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'posted';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_money_transfers__frozen
BEFORE UPDATE ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.from_account_id IS NOT OLD.from_account_id OR NEW.to_account_id IS NOT OLD.to_account_id OR NEW.transfer_date IS NOT OLD.transfer_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.reference_no IS NOT OLD.reference_no OR NEW.notes IS NOT OLD.notes OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'correction_link_refused')
  WHERE NEW.replaces_id IS NOT OLD.replaces_id AND NOT (
      OLD.replaces_id IS NULL AND OLD.status = 'posted' AND NEW.status = 'posted' AND NEW.replaces_id <> NEW.id
      AND EXISTS (SELECT 1 FROM money_transfers o WHERE o.id = NEW.replaces_id AND o.status = 'void')
      AND NOT EXISTS (SELECT 1 FROM money_transfers o WHERE o.replaces_id = NEW.replaces_id));
END;

CREATE TRIGGER tr_money_transfers__replaces_void
BEFORE INSERT ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM money_transfers o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_money_transfers__use_void_approval
AFTER UPDATE OF status ON money_transfers
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_money_entries__insert_rules
BEFORE INSERT ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'wrong_initial_status')
  WHERE NEW.status <> 'posted';
  SELECT RAISE(ABORT, 'employee_not_selected')
  WHERE NOT EXISTS (SELECT 1 FROM sessions s WHERE s.id = NEW.session_id AND s.employee_id = NEW.created_by AND s.revoked_at IS NULL);
END;

CREATE TRIGGER tr_money_entries__frozen
BEFORE UPDATE ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'invalid_status_change')
  WHERE NOT (NEW.status = OLD.status OR (OLD.status = 'unsealed' AND NEW.status = 'posted') OR (OLD.status = 'posted' AND NEW.status = 'void'));
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND (NEW.id IS NOT OLD.id OR NEW.cash_account_id IS NOT OLD.cash_account_id OR NEW.entry_type IS NOT OLD.entry_type OR NEW.loan_id IS NOT OLD.loan_id OR NEW.entry_date IS NOT OLD.entry_date OR NEW.amount_paisa IS NOT OLD.amount_paisa OR NEW.reason IS NOT OLD.reason OR NEW.idempotency_key IS NOT OLD.idempotency_key OR NEW.approval_id IS NOT OLD.approval_id OR NEW.created_by IS NOT OLD.created_by OR NEW.session_id IS NOT OLD.session_id);
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE OLD.status <> 'unsealed' AND NOT (OLD.status = 'posted' AND NEW.status = 'void') AND (NEW.voided_by IS NOT OLD.voided_by OR NEW.void_approval_id IS NOT OLD.void_approval_id OR NEW.voided_at IS NOT OLD.voided_at OR NEW.void_reason IS NOT OLD.void_reason);
  SELECT RAISE(ABORT, 'correction_link_refused')
  WHERE NEW.replaces_id IS NOT OLD.replaces_id AND NOT (
      OLD.replaces_id IS NULL AND OLD.status = 'posted' AND NEW.status = 'posted' AND NEW.replaces_id <> NEW.id
      AND EXISTS (SELECT 1 FROM money_entries o WHERE o.id = NEW.replaces_id AND o.status = 'void')
      AND NOT EXISTS (SELECT 1 FROM money_entries o WHERE o.replaces_id = NEW.replaces_id));
END;

CREATE TRIGGER tr_money_entries__replaces_void
BEFORE INSERT ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'replaced_record_not_void')
  WHERE NEW.replaces_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM money_entries o WHERE o.id = NEW.replaces_id AND o.status = 'void');
END;

CREATE TRIGGER tr_money_entries__use_approval
AFTER INSERT ON money_entries
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.approval_id;
END;

CREATE TRIGGER tr_money_entries__use_void_approval
AFTER UPDATE OF status ON money_entries
WHEN OLD.status = 'posted' AND NEW.status = 'void'
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used_or_for_another_record')
  WHERE NEW.void_approval_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM pin_approvals a WHERE a.id = NEW.void_approval_id AND a.consumed_at IS NULL AND a.entity_id = NEW.id);
  UPDATE pin_approvals SET consumed_at = datetime('now') WHERE id = NEW.void_approval_id;
END;

CREATE TRIGGER tr_sale_items__parent_open_insert
BEFORE INSERT ON sale_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM sales WHERE id = NEW.sale_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_sale_items__parent_open_update
BEFORE UPDATE ON sale_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM sales WHERE id = OLD.sale_id) IS NOT 'unsealed' OR (SELECT status FROM sales WHERE id = NEW.sale_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_sale_return_items__parent_open_insert
BEFORE INSERT ON sale_return_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM sale_returns WHERE id = NEW.sale_return_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_sale_return_items__parent_open_update
BEFORE UPDATE ON sale_return_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM sale_returns WHERE id = OLD.sale_return_id) IS NOT 'unsealed' OR (SELECT status FROM sale_returns WHERE id = NEW.sale_return_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_purchase_items__parent_open_insert
BEFORE INSERT ON purchase_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM purchases WHERE id = NEW.purchase_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_purchase_items__parent_open_update
BEFORE UPDATE ON purchase_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM purchases WHERE id = OLD.purchase_id) IS NOT 'unsealed' OR (SELECT status FROM purchases WHERE id = NEW.purchase_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_purchase_receipt_items__parent_open_insert
BEFORE INSERT ON purchase_receipt_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM purchase_receipts WHERE id = NEW.purchase_receipt_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_purchase_receipt_items__parent_open_update
BEFORE UPDATE ON purchase_receipt_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM purchase_receipts WHERE id = OLD.purchase_receipt_id) IS NOT 'unsealed' OR (SELECT status FROM purchase_receipts WHERE id = NEW.purchase_receipt_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_supplier_return_items__parent_open_insert
BEFORE INSERT ON supplier_return_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM supplier_credit_notes WHERE id = NEW.supplier_credit_note_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_supplier_return_items__parent_open_update
BEFORE UPDATE ON supplier_return_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM supplier_credit_notes WHERE id = OLD.supplier_credit_note_id) IS NOT 'unsealed' OR (SELECT status FROM supplier_credit_notes WHERE id = NEW.supplier_credit_note_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_production_material_usage__parent_open_insert
BEFORE INSERT ON production_material_usage
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM production_batches WHERE id = NEW.batch_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_production_material_usage__parent_open_update
BEFORE UPDATE ON production_material_usage
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM production_batches WHERE id = OLD.batch_id) IS NOT 'unsealed' OR (SELECT status FROM production_batches WHERE id = NEW.batch_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_stock_adjustment_items__parent_open_insert
BEFORE INSERT ON stock_adjustment_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM stock_adjustments WHERE id = NEW.stock_adjustment_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_stock_adjustment_items__parent_open_update
BEFORE UPDATE ON stock_adjustment_items
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM stock_adjustments WHERE id = OLD.stock_adjustment_id) IS NOT 'unsealed' OR (SELECT status FROM stock_adjustments WHERE id = NEW.stock_adjustment_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_expense_splits__parent_open_insert
BEFORE INSERT ON expense_splits
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM expenses WHERE id = NEW.expense_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_expense_splits__parent_open_update
BEFORE UPDATE ON expense_splits
BEGIN
  SELECT RAISE(ABORT, 'posted_row_is_frozen')
  WHERE (SELECT status FROM expenses WHERE id = OLD.expense_id) IS NOT 'unsealed' OR (SELECT status FROM expenses WHERE id = NEW.expense_id) IS NOT 'unsealed';
END;

CREATE TRIGGER tr_sales__numbering
BEFORE INSERT ON sales
WHEN NEW.doc_no IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'number_out_of_order')
  WHERE NEW.doc_seq <> (SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM sales WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year);
  SELECT RAISE(ABORT, 'number_year_differs_from_date')
  WHERE NEW.doc_year <> CAST(strftime('%Y', NEW.sale_date) AS INTEGER);
  SELECT RAISE(ABORT, 'number_wrong_location_code')
  WHERE NEW.doc_no <> (SELECT code FROM locations WHERE id = NEW.location_id) || '-INV-' || NEW.doc_year || '-' || printf('%06d', NEW.doc_seq);
  SELECT RAISE(ABORT, 'date_outside_three_days')
  WHERE NEW.sale_date > date('now', '+5 hours') OR NEW.sale_date < date(date('now', '+5 hours'), '-3 days');
END;

CREATE TRIGGER tr_sales__number_frozen
BEFORE UPDATE OF location_id, doc_year, doc_seq, doc_no, sale_date ON sales
BEGIN
  SELECT RAISE(ABORT, 'number_is_fixed')
  WHERE NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.sale_date IS NOT OLD.sale_date;
END;

CREATE TRIGGER tr_customer_payments__numbering
BEFORE INSERT ON customer_payments
WHEN NEW.doc_no IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'number_out_of_order')
  WHERE NEW.doc_seq <> (SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM customer_payments WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year);
  SELECT RAISE(ABORT, 'number_year_differs_from_date')
  WHERE NEW.doc_year <> CAST(strftime('%Y', NEW.payment_date) AS INTEGER);
  SELECT RAISE(ABORT, 'number_wrong_location_code')
  WHERE NEW.doc_no <> (SELECT code FROM locations WHERE id = NEW.location_id) || '-RCP-' || NEW.doc_year || '-' || printf('%06d', NEW.doc_seq);
  SELECT RAISE(ABORT, 'date_outside_three_days')
  WHERE NEW.payment_date > date('now', '+5 hours') OR NEW.payment_date < date(date('now', '+5 hours'), '-3 days');
END;

CREATE TRIGGER tr_customer_payments__number_frozen
BEFORE UPDATE OF location_id, doc_year, doc_seq, doc_no, payment_date ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'number_is_fixed')
  WHERE NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.payment_date IS NOT OLD.payment_date;
END;

CREATE TRIGGER tr_sale_returns__numbering
BEFORE INSERT ON sale_returns
WHEN NEW.doc_no IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'number_out_of_order')
  WHERE NEW.doc_seq <> (SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM sale_returns WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year);
  SELECT RAISE(ABORT, 'number_year_differs_from_date')
  WHERE NEW.doc_year <> CAST(strftime('%Y', NEW.return_date) AS INTEGER);
  SELECT RAISE(ABORT, 'number_wrong_location_code')
  WHERE NEW.doc_no <> (SELECT code FROM locations WHERE id = NEW.location_id) || '-RET-' || NEW.doc_year || '-' || printf('%06d', NEW.doc_seq);
  SELECT RAISE(ABORT, 'date_outside_three_days')
  WHERE NEW.return_date > date('now', '+5 hours') OR NEW.return_date < date(date('now', '+5 hours'), '-3 days');
END;

CREATE TRIGGER tr_sale_returns__number_frozen
BEFORE UPDATE OF location_id, doc_year, doc_seq, doc_no, return_date ON sale_returns
BEGIN
  SELECT RAISE(ABORT, 'number_is_fixed')
  WHERE NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.return_date IS NOT OLD.return_date;
END;

CREATE TRIGGER tr_production_batches__numbering
BEFORE INSERT ON production_batches
WHEN NEW.doc_no IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'number_out_of_order')
  WHERE NEW.doc_seq <> (SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM production_batches WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year);
  SELECT RAISE(ABORT, 'number_year_differs_from_date')
  WHERE NEW.doc_year <> CAST(strftime('%Y', NEW.batch_date) AS INTEGER);
  SELECT RAISE(ABORT, 'number_wrong_location_code')
  WHERE NEW.doc_no <> (SELECT code FROM locations WHERE id = NEW.location_id) || '-PRD-' || NEW.doc_year || '-' || printf('%06d', NEW.doc_seq);
  SELECT RAISE(ABORT, 'date_outside_three_days')
  WHERE NEW.batch_date > date('now', '+5 hours') OR NEW.batch_date < date(date('now', '+5 hours'), '-3 days');
END;

CREATE TRIGGER tr_production_batches__number_frozen
BEFORE UPDATE OF location_id, doc_year, doc_seq, doc_no, batch_date ON production_batches
BEGIN
  SELECT RAISE(ABORT, 'number_is_fixed')
  WHERE NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.batch_date IS NOT OLD.batch_date;
END;

CREATE TRIGGER tr_stock_adjustments__numbering
BEFORE INSERT ON stock_adjustments
WHEN NEW.doc_no IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'number_out_of_order')
  WHERE NEW.doc_seq <> (SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM stock_adjustments WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year);
  SELECT RAISE(ABORT, 'number_year_differs_from_date')
  WHERE NEW.doc_year <> CAST(strftime('%Y', NEW.adjustment_date) AS INTEGER);
  SELECT RAISE(ABORT, 'number_wrong_location_code')
  WHERE NEW.doc_no <> (SELECT code FROM locations WHERE id = NEW.location_id) || '-ADJ-' || NEW.doc_year || '-' || printf('%06d', NEW.doc_seq);
  SELECT RAISE(ABORT, 'date_outside_three_days')
  WHERE NEW.adjustment_date > date('now', '+5 hours') OR NEW.adjustment_date < date(date('now', '+5 hours'), '-3 days');
END;

CREATE TRIGGER tr_stock_adjustments__number_frozen
BEFORE UPDATE OF location_id, doc_year, doc_seq, doc_no, adjustment_date ON stock_adjustments
BEGIN
  SELECT RAISE(ABORT, 'number_is_fixed')
  WHERE NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.adjustment_date IS NOT OLD.adjustment_date;
END;

CREATE TRIGGER tr_money_transfers__numbering
BEFORE INSERT ON money_transfers
WHEN NEW.doc_no IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'number_out_of_order')
  WHERE NEW.doc_seq <> (SELECT COALESCE(MAX(doc_seq), 0) + 1 FROM money_transfers WHERE location_id = NEW.location_id AND doc_year = NEW.doc_year);
  SELECT RAISE(ABORT, 'number_year_differs_from_date')
  WHERE NEW.doc_year <> CAST(strftime('%Y', NEW.transfer_date) AS INTEGER);
  SELECT RAISE(ABORT, 'number_wrong_location_code')
  WHERE NEW.doc_no <> (SELECT code FROM locations WHERE id = NEW.location_id) || '-COL-' || NEW.doc_year || '-' || printf('%06d', NEW.doc_seq);
  SELECT RAISE(ABORT, 'date_outside_three_days')
  WHERE NEW.transfer_date > date('now', '+5 hours') OR NEW.transfer_date < date(date('now', '+5 hours'), '-3 days');
END;

CREATE TRIGGER tr_money_transfers__number_frozen
BEFORE UPDATE OF location_id, doc_year, doc_seq, doc_no, transfer_date ON money_transfers
BEGIN
  SELECT RAISE(ABORT, 'number_is_fixed')
  WHERE NEW.location_id IS NOT OLD.location_id OR NEW.doc_year IS NOT OLD.doc_year OR NEW.doc_seq IS NOT OLD.doc_seq OR NEW.doc_no IS NOT OLD.doc_no OR NEW.transfer_date IS NOT OLD.transfer_date;
END;

CREATE TRIGGER tr_locations__code_frozen
BEFORE UPDATE OF code ON locations
BEGIN
  SELECT RAISE(ABORT, 'location_code_in_use')
  WHERE NEW.code <> OLD.code AND (EXISTS (SELECT 1 FROM sales WHERE location_id = OLD.id) OR EXISTS (SELECT 1 FROM customer_payments WHERE location_id = OLD.id) OR EXISTS (SELECT 1 FROM sale_returns WHERE location_id = OLD.id) OR EXISTS (SELECT 1 FROM production_batches WHERE location_id = OLD.id) OR EXISTS (SELECT 1 FROM stock_adjustments WHERE location_id = OLD.id) OR EXISTS (SELECT 1 FROM money_transfers WHERE location_id = OLD.id) OR EXISTS (SELECT 1 FROM cash_accounts WHERE location_id = OLD.id));
END;

CREATE TRIGGER tr_items__frozen_after_movement
BEFORE UPDATE OF base_unit_id, item_type ON items
BEGIN
  SELECT RAISE(ABORT, 'item_already_moved')
  WHERE (NEW.base_unit_id <> OLD.base_unit_id OR NEW.item_type <> OLD.item_type) AND EXISTS (SELECT 1 FROM stock_movements WHERE item_id = OLD.id);
END;

CREATE TRIGGER tr_products__item_type_insert
BEFORE INSERT ON products
BEGIN
  SELECT RAISE(ABORT, 'wrong_item_type')
  WHERE NOT EXISTS (SELECT 1 FROM items i WHERE i.id = NEW.item_id AND i.item_type = 'product');
END;

CREATE TRIGGER tr_products__item_type_update
BEFORE UPDATE ON products
BEGIN
  SELECT RAISE(ABORT, 'wrong_item_type')
  WHERE NOT EXISTS (SELECT 1 FROM items i WHERE i.id = NEW.item_id AND i.item_type = 'product');
END;

CREATE TRIGGER tr_raw_materials__item_type_insert
BEFORE INSERT ON raw_materials
BEGIN
  SELECT RAISE(ABORT, 'wrong_item_type')
  WHERE NOT EXISTS (SELECT 1 FROM items i WHERE i.id = NEW.item_id AND i.item_type = 'raw_material');
END;

CREATE TRIGGER tr_raw_materials__item_type_update
BEFORE UPDATE ON raw_materials
BEGIN
  SELECT RAISE(ABORT, 'wrong_item_type')
  WHERE NOT EXISTS (SELECT 1 FROM items i WHERE i.id = NEW.item_id AND i.item_type = 'raw_material');
END;

CREATE TRIGGER tr_sessions__owner_insert
BEFORE INSERT ON sessions
BEGIN
  SELECT RAISE(ABORT, 'owner_session_must_be_owner')
  WHERE NEW.employee_id IS NOT NULL AND EXISTS (SELECT 1 FROM accounts a WHERE a.id = NEW.account_id AND a.account_type = 'owner') AND NOT EXISTS (SELECT 1 FROM employees e WHERE e.id = NEW.employee_id AND e.is_owner = 1);
END;

CREATE TRIGGER tr_sessions__owner_update
BEFORE UPDATE ON sessions
BEGIN
  SELECT RAISE(ABORT, 'owner_session_must_be_owner')
  WHERE NEW.employee_id IS NOT NULL AND EXISTS (SELECT 1 FROM accounts a WHERE a.id = NEW.account_id AND a.account_type = 'owner') AND NOT EXISTS (SELECT 1 FROM employees e WHERE e.id = NEW.employee_id AND e.is_owner = 1);
END;

CREATE TRIGGER tr_sessions__identity_frozen
BEFORE UPDATE OF account_id, employee_id ON sessions
BEGIN
  SELECT RAISE(ABORT, 'session_identity_is_fixed')
  WHERE NEW.account_id <> OLD.account_id OR (OLD.employee_id IS NOT NULL AND NEW.employee_id IS NOT OLD.employee_id);
END;

CREATE TRIGGER tr_pin_approvals__frozen
BEFORE UPDATE ON pin_approvals
BEGIN
  SELECT RAISE(ABORT, 'approval_is_fixed')
  WHERE NEW.id IS NOT OLD.id OR NEW.session_id IS NOT OLD.session_id OR NEW.requested_by IS NOT OLD.requested_by OR NEW.action_key IS NOT OLD.action_key OR NEW.entity_type IS NOT OLD.entity_type OR NEW.entity_id IS NOT OLD.entity_id OR NEW.reason IS NOT OLD.reason OR NEW.approved_at IS NOT OLD.approved_at OR (OLD.consumed_at IS NOT NULL AND NEW.consumed_at IS NOT OLD.consumed_at);
END;

CREATE TRIGGER tr_pin_approvals__new_unused
BEFORE INSERT ON pin_approvals
BEGIN
  SELECT RAISE(ABORT, 'approval_already_used')
  WHERE NEW.consumed_at IS NOT NULL;
END;

CREATE TRIGGER tr_cash_accounts__rules_insert
BEFORE INSERT ON cash_accounts
BEGIN
  SELECT RAISE(ABORT, 'bank_account_only_at_head_office')
  WHERE NEW.account_type = 'bank' AND NEW.location_id IS NOT (SELECT id FROM locations WHERE code = 'HO');
  SELECT RAISE(ABORT, 'location_cannot_hold_cash')
  WHERE NOT EXISTS (SELECT 1 FROM locations l WHERE l.id = NEW.location_id AND l.can_hold_cash = 1);
END;

CREATE TRIGGER tr_cash_accounts__rules_update
BEFORE UPDATE ON cash_accounts
BEGIN
  SELECT RAISE(ABORT, 'bank_account_only_at_head_office')
  WHERE NEW.account_type = 'bank' AND NEW.location_id IS NOT (SELECT id FROM locations WHERE code = 'HO');
  SELECT RAISE(ABORT, 'location_cannot_hold_cash')
  WHERE NOT EXISTS (SELECT 1 FROM locations l WHERE l.id = NEW.location_id AND l.can_hold_cash = 1);
END;

CREATE TRIGGER tr_cash_accounts__fixed
BEFORE UPDATE OF location_id, account_type ON cash_accounts
BEGIN
  SELECT RAISE(ABORT, 'cash_account_identity_is_fixed')
  WHERE NEW.location_id <> OLD.location_id OR NEW.account_type <> OLD.account_type;
END;

CREATE TRIGGER tr_customer_payments__account_type_insert
BEFORE INSERT ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_customer_payments__account_type_update
BEFORE UPDATE OF cash_account_id, method ON customer_payments
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_customer_refunds__account_type_insert
BEFORE INSERT ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_customer_refunds__account_type_update
BEFORE UPDATE OF cash_account_id, method ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_supplier_payments__account_type_insert
BEFORE INSERT ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_supplier_payments__account_type_update
BEFORE UPDATE OF cash_account_id, method ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_supplier_refunds__account_type_insert
BEFORE INSERT ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_supplier_refunds__account_type_update
BEFORE UPDATE OF cash_account_id, method ON supplier_refunds
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_expense_payments__account_type_insert
BEFORE INSERT ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_expense_payments__account_type_update
BEFORE UPDATE OF cash_account_id, method ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'account_type_does_not_match_method')
  WHERE NEW.cash_account_id IS NOT NULL AND NEW.method IN ('cash', 'bank_transfer') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = CASE NEW.method WHEN 'cash' THEN 'cash' ELSE 'bank' END);
END;

CREATE TRIGGER tr_customer_refunds__cheque_account_insert
BEFORE INSERT ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'cheque_needs_head_office_bank_account')
  WHERE NEW.method = 'cheque' AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = 'bank' AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;

CREATE TRIGGER tr_customer_refunds__cheque_account_update
BEFORE UPDATE OF cash_account_id, method ON customer_refunds
BEGIN
  SELECT RAISE(ABORT, 'cheque_needs_head_office_bank_account')
  WHERE NEW.method = 'cheque' AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = 'bank' AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;

CREATE TRIGGER tr_supplier_payments__cheque_account_insert
BEFORE INSERT ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'cheque_needs_head_office_bank_account')
  WHERE NEW.method = 'cheque' AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = 'bank' AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;

CREATE TRIGGER tr_supplier_payments__cheque_account_update
BEFORE UPDATE OF cash_account_id, method ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'cheque_needs_head_office_bank_account')
  WHERE NEW.method = 'cheque' AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = 'bank' AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;

CREATE TRIGGER tr_expense_payments__cheque_account_insert
BEFORE INSERT ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'cheque_needs_head_office_bank_account')
  WHERE NEW.method = 'cheque' AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = 'bank' AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;

CREATE TRIGGER tr_expense_payments__cheque_account_update
BEFORE UPDATE OF cash_account_id, method ON expense_payments
BEGIN
  SELECT RAISE(ABORT, 'cheque_needs_head_office_bank_account')
  WHERE NEW.method = 'cheque' AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.account_type = 'bank' AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;

CREATE TRIGGER tr_supplier_payments__ho_account_insert
BEFORE INSERT ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'supplier_payment_needs_head_office_account')
  WHERE NEW.method NOT IN ('opening_advance', 'cheque') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;

CREATE TRIGGER tr_supplier_payments__ho_account_update
BEFORE UPDATE OF cash_account_id ON supplier_payments
BEGIN
  SELECT RAISE(ABORT, 'supplier_payment_needs_head_office_account')
  WHERE NEW.method NOT IN ('opening_advance', 'cheque') AND NOT EXISTS (SELECT 1 FROM cash_accounts a WHERE a.id = NEW.cash_account_id AND a.location_id = (SELECT id FROM locations WHERE code = 'HO'));
END;
