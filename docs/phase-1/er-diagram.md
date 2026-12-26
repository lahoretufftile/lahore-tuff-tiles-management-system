# Entity-relationship diagrams

**Design approved by the owner on 26 December 2026. Not implemented. Items marked Proposed are not approved.** Generated from the same model as the
column tables in [tables.md](tables.md): 61 tables and 162 drawn relationships. The previous diagrams are in
[superseded/er-diagram.md](superseded/er-diagram.md).

`||` exactly one, `|o` zero or one, `o{` zero or many, `o|` zero or one child. Each line is labelled with the
child's column. Attribution columns (`created_by`, `session_id` and similar) are left out to keep the pictures
readable.

## 1. Foundation and access

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    employees |o--o| accounts : "employee_id"
    accounts ||--o{ sessions : "account_id"
    employees |o--o{ sessions : "employee_id"
    sessions ||--o{ pin_approvals : "session_id"
    employees ||--o{ pin_approvals : "requested_by"
    accounts |o--o{ audit_log : "account_id"
    employees |o--o{ audit_log : "employee_id"
    sessions |o--o{ audit_log : "session_id"
    locations |o--o{ audit_log : "location_id"
    pin_approvals |o--o{ audit_log : "pin_approval_id"
    locations ||--o{ numbering_cases : "location_id"
```

## 2. Catalog

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    product_categories |o--o{ product_categories : "parent_id"
    units ||--o{ items : "base_unit_id"
    items ||--o| products : "item_id"
    product_categories ||--o{ products : "category_id"
    items ||--o| raw_materials : "item_id"
    products ||--o{ item_unit_conversions : "item_id"
    units ||--o{ item_unit_conversions : "unit_id"
    items ||--o{ item_stock_levels : "item_id"
    locations ||--o{ item_stock_levels : "location_id"
    locations ||--o{ product_prices : "location_id"
    products ||--o{ product_prices : "item_id"
    units ||--o{ product_prices : "unit_id"
```

## 3. Customers

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    customers ||--o{ customer_phones : "customer_id"
    customers ||--o{ customer_addresses : "customer_id"
    customers ||--o{ customer_prices : "customer_id"
    products ||--o{ customer_prices : "item_id"
    units ||--o{ customer_prices : "unit_id"
```

## 4. Sales

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    customers ||--o{ sales_orders : "customer_id"
    customer_addresses |o--o{ sales_orders : "address_id"
    sales_orders ||--o{ sales_order_items : "sales_order_id"
    products ||--o{ sales_order_items : "item_id"
    units ||--o{ sales_order_items : "unit_id"
    locations ||--o{ sales : "location_id"
    customers ||--o{ sales : "customer_id"
    sales_orders |o--o{ sales : "sales_order_id"
    sale_returns |o--o{ sales : "replacement_for_return_id"
    customer_addresses |o--o{ sales : "address_id"
    sales |o--o{ sales : "replaces_id"
    sales ||--o{ sale_items : "sale_id"
    sales_order_items |o--o{ sale_items : "sales_order_item_id"
    sale_items |o--o{ sale_items : "replaces_sale_item_id"
    locations ||--o{ sale_items : "supplying_location_id"
    products ||--o{ sale_items : "item_id"
    units ||--o{ sale_items : "entered_unit_id"
    locations ||--o{ customer_payments : "location_id"
    customers ||--o{ customer_payments : "customer_id"
    sales_orders |o--o{ customer_payments : "sales_order_id"
    sale_returns |o--o{ customer_payments : "sale_return_id"
    cash_accounts |o--o{ customer_payments : "cash_account_id"
    customer_payments |o--o{ customer_payments : "replaces_id"
    customer_payments ||--o{ payment_allocations : "customer_payment_id"
    sales ||--o{ payment_allocations : "sale_id"
    locations ||--o{ sale_returns : "location_id"
    sales ||--o{ sale_returns : "sale_id"
    customers ||--o{ sale_returns : "customer_id"
    sale_returns |o--o{ sale_returns : "replaces_id"
    sale_returns ||--o{ sale_return_items : "sale_return_id"
    sale_items ||--o{ sale_return_items : "sale_item_id"
    customers ||--o{ customer_refunds : "customer_id"
    customer_payments ||--o{ customer_refunds : "customer_payment_id"
    sales_orders |o--o{ customer_refunds : "sales_order_id"
    sale_returns |o--o{ customer_refunds : "sale_return_id"
    cash_accounts ||--o{ customer_refunds : "cash_account_id"
    pin_approvals |o--o{ customer_refunds : "approval_id"
    customer_refunds |o--o{ customer_refunds : "replaces_id"
```

## 5. Purchasing

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    suppliers ||--o{ purchases : "supplier_id"
    purchases |o--o{ purchases : "replaces_id"
    purchases ||--o{ purchase_items : "purchase_id"
    raw_materials |o--o{ purchase_items : "item_id"
    expense_categories |o--o{ purchase_items : "expense_category_id"
    units |o--o{ purchase_items : "unit_id"
    purchase_items ||--o{ purchase_allocations : "purchase_item_id"
    locations ||--o{ purchase_allocations : "location_id"
    purchases ||--o{ purchase_receipts : "purchase_id"
    locations ||--o{ purchase_receipts : "location_id"
    purchase_receipts |o--o{ purchase_receipts : "replaces_id"
    purchase_receipts ||--o{ purchase_receipt_items : "purchase_receipt_id"
    purchase_allocations ||--o{ purchase_receipt_items : "purchase_allocation_id"
    supplier_return_items |o--o{ purchase_receipt_items : "replaces_return_item_id"
    suppliers ||--o{ supplier_payments : "supplier_id"
    cash_accounts |o--o{ supplier_payments : "cash_account_id"
    supplier_payments |o--o{ supplier_payments : "replaces_id"
    supplier_payments ||--o{ supplier_payment_allocations : "supplier_payment_id"
    purchases ||--o{ supplier_payment_allocations : "purchase_id"
    suppliers ||--o{ supplier_credit_notes : "supplier_id"
    purchases ||--o{ supplier_credit_notes : "purchase_id"
    purchase_items |o--o{ supplier_credit_notes : "purchase_item_id"
    pin_approvals |o--o{ supplier_credit_notes : "approval_id"
    supplier_credit_notes |o--o{ supplier_credit_notes : "replaces_id"
    supplier_credit_notes ||--o{ supplier_return_items : "supplier_credit_note_id"
    purchase_receipt_items ||--o{ supplier_return_items : "purchase_receipt_item_id"
    suppliers ||--o{ supplier_refunds : "supplier_id"
    supplier_credit_notes |o--o{ supplier_refunds : "supplier_credit_note_id"
    supplier_payments ||--o{ supplier_refunds : "supplier_payment_id"
    purchases |o--o{ supplier_refunds : "purchase_id"
    cash_accounts ||--o{ supplier_refunds : "cash_account_id"
    pin_approvals |o--o{ supplier_refunds : "approval_id"
    supplier_refunds |o--o{ supplier_refunds : "replaces_id"
```

## 6. Production and stock

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    products ||--o{ recipes : "product_id"
    recipes ||--o{ recipe_items : "recipe_id"
    raw_materials ||--o{ recipe_items : "raw_material_id"
    locations ||--o{ production_batches : "location_id"
    products ||--o{ production_batches : "product_id"
    recipes ||--o{ production_batches : "recipe_id"
    production_batches |o--o{ production_batches : "replaces_id"
    production_batches ||--o{ production_material_usage : "batch_id"
    raw_materials ||--o{ production_material_usage : "raw_material_id"
    locations ||--o{ stock_adjustments : "location_id"
    pin_approvals |o--o{ stock_adjustments : "approval_id"
    stock_adjustments |o--o{ stock_adjustments : "replaces_id"
    stock_adjustments ||--o{ stock_adjustment_items : "stock_adjustment_id"
    items ||--o{ stock_adjustment_items : "item_id"
    locations ||--o{ stock_movements : "location_id"
    items ||--o{ stock_movements : "item_id"
    sale_items |o--o{ stock_movements : "sale_item_id"
    sale_return_items |o--o{ stock_movements : "sale_return_item_id"
    purchase_receipt_items |o--o{ stock_movements : "purchase_receipt_item_id"
    supplier_return_items |o--o{ stock_movements : "supplier_return_item_id"
    production_batches |o--o{ stock_movements : "production_batch_id"
    production_material_usage |o--o{ stock_movements : "production_material_usage_id"
    stock_adjustment_items |o--o{ stock_movements : "stock_adjustment_item_id"
    stock_movements |o--o| stock_movements : "reverses_movement_id"
    locations ||--o{ stock_balances : "location_id"
    items ||--o{ stock_balances : "item_id"
    stock_movements ||--o| stock_balances : "last_movement_id"
```

## 7. Expenses and workers

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    expense_categories |o--o{ expense_categories : "parent_id"
    expense_categories ||--o{ expenses : "category_id"
    workers |o--o{ expenses : "worker_id"
    expenses |o--o{ expenses : "replaces_id"
    expenses ||--o{ expense_splits : "expense_id"
    locations ||--o{ expense_splits : "location_id"
    cash_accounts ||--o{ expense_payments : "cash_account_id"
    expense_payments |o--o{ expense_payments : "replaces_id"
    expense_payments ||--o{ expense_payment_allocations : "expense_payment_id"
    expenses ||--o{ expense_payment_allocations : "expense_id"
    locations |o--o{ workers : "location_id"
    workers ||--o{ worker_advance_entries : "worker_id"
    cash_accounts |o--o{ worker_advance_entries : "cash_account_id"
    expenses |o--o{ worker_advance_entries : "expense_id"
    worker_advance_entries |o--o{ worker_advance_entries : "replaces_id"
```

## 8. Cash, bank and assets

Relationships whose child table is in this group. Parents from other groups appear by name.

```mermaid
erDiagram
    locations ||--o{ cash_accounts : "location_id"
    locations ||--o{ money_transfers : "location_id"
    cash_accounts ||--o{ money_transfers : "from_account_id"
    cash_accounts ||--o{ money_transfers : "to_account_id"
    money_transfers |o--o{ money_transfers : "replaces_id"
    cash_accounts |o--o{ money_entries : "cash_account_id"
    loans |o--o{ money_entries : "loan_id"
    pin_approvals |o--o{ money_entries : "approval_id"
    money_entries |o--o{ money_entries : "replaces_id"
    cash_accounts ||--o{ cash_transactions : "cash_account_id"
    customer_payments |o--o{ cash_transactions : "customer_payment_id"
    customer_refunds |o--o{ cash_transactions : "customer_refund_id"
    supplier_payments |o--o{ cash_transactions : "supplier_payment_id"
    supplier_refunds |o--o{ cash_transactions : "supplier_refund_id"
    expense_payments |o--o{ cash_transactions : "expense_payment_id"
    worker_advance_entries |o--o{ cash_transactions : "worker_advance_entry_id"
    money_transfers |o--o{ cash_transactions : "money_transfer_id"
    money_entries |o--o{ cash_transactions : "money_entry_id"
    cash_transactions |o--o| cash_transactions : "reverses_transaction_id"
    locations ||--o{ assets : "location_id"
    purchase_items |o--o{ assets : "purchase_item_id"
```
