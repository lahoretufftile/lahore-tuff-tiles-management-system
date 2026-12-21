# Entity-relationship diagrams

**PROPOSAL — not implemented.** Diagrams are Mermaid and render on GitHub. Column-level detail is in
[tables.md](tables.md). Crow's-foot notation: `||` exactly one, `o|` zero or one, `o{` zero or many,
`|{` one or many.

## 1. Overview — all 45 tables

```mermaid
erDiagram
    locations ||--o{ user_locations : "staffed by"
    users ||--o{ user_locations : "assigned to"
    roles ||--o{ users : "has role"
    roles ||--o{ role_permissions : grants
    permissions ||--o{ role_permissions : "granted in"
    users ||--o{ user_permission_overrides : "has overrides"
    permissions ||--o{ user_permission_overrides : "overridden in"
    users ||--o{ sessions : "opens"
    users ||--o{ audit_log : "acts in"
    locations |o--o{ business_settings : "scopes"
    locations |o--o{ document_sequences : "scopes"

    units ||--o{ items : "base unit of"
    items ||--o| products : "is a"
    items ||--o| raw_materials : "is a"
    items ||--o{ item_unit_conversions : "convertible"
    units ||--o{ item_unit_conversions : "alt unit"
    product_categories ||--o{ products : "groups"
    product_categories |o--o{ product_categories : "parent of"
    products ||--o{ product_prices : "priced by"
    locations |o--o{ product_prices : "local price"

    locations ||--o{ cash_accounts : "holds"

    suppliers ||--o{ purchases : "supplies"
    locations ||--o{ purchases : "receives"
    purchases ||--o{ purchase_items : "has lines"
    raw_materials ||--o{ purchase_items : "bought as"
    suppliers ||--o{ supplier_payments : "is paid"
    locations ||--o{ supplier_payments : "pays out"
    cash_accounts ||--o{ supplier_payments : "pays from"
    supplier_payments ||--o{ supplier_payment_allocations : "settles"
    purchases ||--o{ supplier_payment_allocations : "settled by"

    products ||--o{ recipes : "made by"
    recipes ||--|{ recipe_items : "needs"
    raw_materials ||--o{ recipe_items : "ingredient"
    recipes ||--o{ production_batches : "followed by"
    locations ||--o{ production_batches : "produces"
    products ||--o{ production_batches : "output"
    production_batches ||--|{ production_material_usage : "consumes"
    raw_materials ||--o{ production_material_usage : "used"

    customers |o--o{ sales : "buys"
    locations ||--o{ sales : "sells"
    sales ||--|{ sale_items : "has lines"
    products ||--o{ sale_items : "sold as"
    customers |o--o{ customer_payments : "pays"
    locations ||--o{ customer_payments : "receives money"
    cash_accounts |o--o{ customer_payments : "banked into"
    customer_payments ||--o{ payment_allocations : "allocated"
    sales ||--o{ payment_allocations : "settled by"
    sales ||--o{ sale_returns : "returned in"
    locations ||--o{ sale_returns : "takes back"
    sale_returns ||--|{ sale_return_items : "has lines"
    sale_items ||--o{ sale_return_items : "returned from"
    sale_returns |o--o| customer_payments : "return credit"

    locations ||--o{ stock_adjustments : "adjusts"
    stock_adjustments ||--|{ stock_adjustment_items : "has lines"
    locations ||--o{ stock_transfers : "sends (from)"
    locations ||--o{ stock_transfers : "receives (to)"
    stock_transfers ||--|{ stock_transfer_items : "has lines"

    expense_categories ||--o{ expenses : "classifies"
    expense_categories |o--o{ expense_categories : "parent of"
    locations ||--o{ expenses : "incurs"
    cash_accounts ||--o{ expenses : "paid from"

    locations ||--o{ stock_movements : "owns"
    items ||--o{ stock_movements : "moves"
    stock_movements |o--o| stock_movements : "reversed by"
    sale_items ||--o{ stock_movements : "issues"
    sale_return_items ||--o{ stock_movements : "restocks"
    purchase_items ||--o{ stock_movements : "receives"
    production_batches ||--o{ stock_movements : "outputs"
    production_material_usage ||--o{ stock_movements : "consumes"
    stock_transfer_items ||--o{ stock_movements : "moves"
    stock_adjustment_items ||--o{ stock_movements : "adjusts"
    stock_movements ||--o{ stock_balances : "applied to"
    locations ||--o{ stock_balances : "holds"
    items ||--o{ stock_balances : "counted"

    cash_accounts ||--o{ cash_transactions : "ledger"
    locations ||--o{ cash_transactions : "owns"
    customer_payments |o--o{ cash_transactions : "receipt"
    supplier_payments |o--o{ cash_transactions : "payout"
    expenses |o--o{ cash_transactions : "spend"
    sale_returns |o--o{ cash_transactions : "refund"
    cash_transactions |o--o| cash_transactions : "reversed by"
```

`batch_guard` is a technical table with no relationships. Every table also references `users` through
`created_by` (and `updated_by` where mutable); those links are omitted to keep the diagram readable.

## 2. Sales, payments and cross-location settlement

An invoice belongs to the **selling** location. A payment belongs to the **receiving** location. The two
are joined only through `payment_allocations`, so they may be different locations.

```mermaid
erDiagram
    locations ||--o{ sales : "selling location"
    locations ||--o{ customer_payments : "receiving location"
    customers |o--o{ sales : "buys"
    customers |o--o{ customer_payments : "pays"
    sales ||--|{ sale_items : "has lines"
    sales ||--o{ payment_allocations : "settled by"
    customer_payments ||--o{ payment_allocations : "allocated to"
    sales ||--o{ sale_returns : "returned in"
    sale_returns |o--o| customer_payments : "return credit"
    customer_payments |o--o{ cash_transactions : "cash in"
    cash_accounts ||--o{ cash_transactions : "ledger"

    sales {
        text id PK
        text location_id FK
        text doc_no UK
        text customer_id FK "null = walk-in"
        int total_paisa
        int paid_paisa "trigger-maintained"
        int credited_paisa "trigger-maintained"
        text status "posted or void"
    }
    customer_payments {
        text id PK
        text location_id FK "where money landed"
        text customer_id FK
        int amount_paisa
        int unallocated_paisa "customer credit"
        text method
        text cash_account_id FK
    }
    payment_allocations {
        text id PK
        text customer_payment_id FK
        text sale_id FK
        int amount_paisa
        text allocation_mode
        text status "active or reversed"
    }
    cash_transactions {
        text id PK
        text location_id FK
        text cash_account_id FK
        int amount_paisa "signed"
        text customer_payment_id FK
    }
```

## 3. Inventory ledger and transfers

Every stock change is a row in `stock_movements` that points at exactly one document line.
`stock_balances` is the trigger-maintained total per `(location, item, bucket)`.

```mermaid
erDiagram
    items ||--o{ stock_movements : "moves"
    locations ||--o{ stock_movements : "owns"
    stock_movements ||--o{ stock_balances : "applied to"
    stock_transfers ||--|{ stock_transfer_items : "has lines"
    stock_transfer_items ||--o{ stock_movements : "dispatch and receipt"
    sale_items ||--o{ stock_movements : "issue"
    purchase_items ||--o{ stock_movements : "receipt"
    production_batches ||--o{ stock_movements : "output"
    production_material_usage ||--o{ stock_movements : "consume and waste"
    stock_adjustment_items ||--o{ stock_movements : "adjust"
    sale_return_items ||--o{ stock_movements : "restock"

    stock_movements {
        text id PK
        text location_id FK
        text item_id FK
        text bucket "on_hand or in_transit"
        text movement_type
        int quantity_milli "signed, base unit"
        text reverses_movement_id FK "unique"
    }
    stock_balances {
        text location_id PK
        text item_id PK
        text bucket PK
        int quantity_milli "CHECK greater or equal 0"
        text last_movement_id FK
    }
    stock_transfers {
        text id PK
        text from_location_id FK
        text to_location_id FK
        text status "requested dispatched received cancelled"
        int has_discrepancy
    }
    stock_transfer_items {
        text id PK
        text stock_transfer_id FK
        text item_id FK
        int dispatched_qty_milli
        int received_qty_milli
        int damaged_qty_milli
        int short_qty_milli
    }
```

## 4. Purchasing and production

```mermaid
erDiagram
    suppliers ||--o{ purchases : supplies
    purchases ||--o{ purchase_items : "has lines"
    raw_materials ||--o{ purchase_items : "bought as"
    suppliers ||--o{ supplier_payments : "is paid"
    supplier_payments ||--o{ supplier_payment_allocations : settles
    purchases ||--o{ supplier_payment_allocations : "settled by"
    products ||--o{ recipes : "made by"
    recipes ||--|{ recipe_items : needs
    raw_materials ||--o{ recipe_items : ingredient
    recipes ||--o{ production_batches : "followed by"
    production_batches ||--|{ production_material_usage : consumes
    raw_materials ||--o{ production_material_usage : used
    production_batches ||--o{ stock_movements : "good output"
    production_material_usage ||--o{ stock_movements : "consume and waste"
    purchase_items ||--o{ stock_movements : receipt
```

## 5. Access model

```mermaid
erDiagram
    roles ||--o{ users : "has role"
    roles ||--o{ role_permissions : grants
    permissions ||--o{ role_permissions : "granted in"
    users ||--o{ user_permission_overrides : "has overrides"
    permissions ||--o{ user_permission_overrides : "overridden in"
    users ||--o{ user_locations : "assigned to"
    locations ||--o{ user_locations : "staffed by"
    locations |o--o{ user_permission_overrides : "optional scope"
    users ||--o{ sessions : opens
    users ||--o{ audit_log : "acts in"
```
