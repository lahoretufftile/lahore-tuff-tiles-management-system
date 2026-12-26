# Entity-relationship diagrams

> **SUPERSEDED on 24 December 2026. Kept for history only; not an active design.** The current draft is in the parent folder.

**PROPOSAL — not implemented.** Diagrams are Mermaid and render on GitHub. Column-level detail is in
[tables.md](tables.md). Crow's-foot notation: `||` exactly one, `o|` zero or one, `o{` zero or many,
`|{` one or many.

**How these were produced and checked.** Every relationship line is generated from the foreign-key
catalogue in [tables.md §12](tables.md#12-foreign-key-catalogue-and-cardinality) (104 relationships) and was
compared mechanically: the overview contains every catalogue entry exactly once, no relationship that is
not in the catalogue, and the same optionality and cardinality symbols. Each line is labelled with the
foreign-key column. Notes on reading them:

- Left symbol = the parent side as seen from the child: `||` for a required foreign key, `|o` for a
  nullable one (the child may have no parent).
- `||--|{` marks a line table whose "at least one line" rule is enforced by the **seal trigger** (class A, see "Sealed posting" in [tables.md](tables.md)): the document is inserted `unsealed` and inert, and the `BEFORE UPDATE OF status` trigger refuses to post it without lines (`sale_has_no_lines`, `return_has_no_lines`, `purchase_has_no_lines`, `adjustment_has_no_lines`, `production_no_materials`). It is **not** a structural constraint (the diagram cannot show "at least one"), and it is not a Worker guard. Demonstrated in SQLite only (prototype #3 SL1, R1, U1, A-series, P1); D1 behaviour of these triggers is unverified. The Worker must still send the seal (class W).
  Sales and purchases use `o{` because an `opening_balance` document has no lines.
- `||--o|` / `|o--o|` mark one-to-one links **backed by a declared unique constraint or index**: a subtype
  row (`products`, `raw_materials`: the primary key), the single return-credit payment of a return and the single
  payment of a walk-in sale (partial unique indexes), a reversal pair (`UNIQUE` on the `reverses_*` column), and
  `stock_balances.last_movement_id` (`UNIQUE`, plus a composite foreign key so the movement belongs to the same
  location, item and bucket).
- **`sales.receipt_payment_id` has no line in these diagrams (E-3).** It is `UNIQUE` and names the payment the seal creates, but it is not a declared foreign key, because the header exists before the payment does. It is therefore not one of the 104 relationships and is deliberately not drawn; the rationale, implications and safeguards are in [tables.md section 8.1](tables.md#81-sales). Only `customer_payments.walk_in_sale_id` (a declared foreign key) is drawn between a sale and its walk-in payment.
- **`units |o--o{ stock_transfer_items`** (`entered_unit_id`) is drawn with the optional parent symbol because the column is nullable until dispatch; it is required at dispatch and frozen afterwards (tables.md §9.4). The relationship is unchanged; only its optionality symbol was corrected in the seventh commit. Diagram 5 shows the attribute only.
- **Cash rows.** `customer_payments`, `supplier_payments`, `expenses` and `sale_returns` each relate to
  `cash_transactions` as `|o--o{`: the foreign key is nullable (parent optional) and a source may have
  **one original row plus at most one reversal row**; the partial unique indexes cover originals only, so the
  child side is shown as many with that limit in the label. Mermaid cannot draw "at most two".
- A **composite** foreign key `(cash_account_id, location_id)` is shown as the `cash_accounts` edge,
  labelled "composite with location_id"; the `locations` edge of the same document is drawn separately.
- Audit-column links to `users` (`created_by`, `updated_by`, `voided_by`, ...) are omitted everywhere; they
  are listed once in the catalogue notes. `audit_log.entity_id` is a polymorphic reference and has no
  foreign key.

## 1. Overview — all 45 tables

```mermaid
erDiagram
    roles ||--o{ users : "role_id"
    roles ||--o{ role_permissions : "role_id"
    permissions ||--o{ role_permissions : "permission_key"
    users ||--o{ user_locations : "user_id"
    locations ||--o{ user_locations : "location_id"
    users ||--o{ user_permission_overrides : "user_id"
    permissions ||--o{ user_permission_overrides : "permission_key"
    locations |o--o{ user_permission_overrides : "location_id"
    users ||--o{ sessions : "user_id"
    users |o--o{ audit_log : "actor_user_id"
    sessions |o--o{ audit_log : "session_id"
    locations |o--o{ audit_log : "location_id"
    locations |o--o{ business_settings : "location_id"
    locations |o--o{ document_sequences : "location_id"
    units ||--o{ items : "base_unit_id"
    items ||--o| products : "item_id (typed)"
    items ||--o| raw_materials : "item_id (typed)"
    items ||--o{ item_unit_conversions : "item_id"
    units ||--o{ item_unit_conversions : "unit_id"
    product_categories |o--o{ product_categories : "parent_id"
    product_categories ||--o{ products : "category_id"
    products ||--o{ product_prices : "item_id"
    locations |o--o{ product_prices : "location_id"
    units ||--o{ product_prices : "unit_id"
    locations ||--o{ cash_accounts : "location_id"
    suppliers ||--o{ purchases : "supplier_id"
    locations ||--o{ purchases : "location_id"
    purchases |o--o{ purchases : "replaces_id"
    purchases ||--o{ purchase_items : "purchase_id"
    raw_materials ||--o{ purchase_items : "item_id"
    units ||--o{ purchase_items : "entered_unit_id"
    suppliers ||--o{ supplier_payments : "supplier_id"
    locations ||--o{ supplier_payments : "location_id"
    cash_accounts ||--o{ supplier_payments : "cash_account_id (composite)"
    supplier_payments |o--o{ supplier_payments : "replaces_id"
    supplier_payments ||--o{ supplier_payment_allocations : "supplier_payment_id"
    purchases ||--o{ supplier_payment_allocations : "purchase_id"
    products ||--o{ recipes : "product_id"
    recipes ||--|{ recipe_items : "recipe_id"
    raw_materials ||--o{ recipe_items : "raw_material_id"
    recipes ||--o{ production_batches : "recipe_id"
    locations ||--o{ production_batches : "location_id"
    products ||--o{ production_batches : "product_id"
    units ||--o{ production_batches : "good_entered_unit_id"
    production_batches |o--o{ production_batches : "replaces_id"
    production_batches ||--|{ production_material_usage : "batch_id"
    raw_materials ||--o{ production_material_usage : "raw_material_id"
    customers |o--o{ sales : "customer_id"
    locations ||--o{ sales : "location_id"
    sales |o--o{ sales : "replaces_id"
    sales ||--o{ sale_items : "sale_id"
    products ||--o{ sale_items : "item_id"
    units ||--o{ sale_items : "entered_unit_id"
    customers |o--o{ customer_payments : "customer_id"
    locations ||--o{ customer_payments : "location_id"
    cash_accounts |o--o{ customer_payments : "cash_account_id (composite)"
    sale_returns |o--o| customer_payments : "sale_return_id (partial UNIQUE)"
    sales |o--o| customer_payments : "walk_in_sale_id (partial UNIQUE)"
    customer_payments |o--o{ customer_payments : "replaces_id"
    customer_payments ||--o{ payment_allocations : "customer_payment_id"
    sales ||--o{ payment_allocations : "sale_id"
    sales ||--o{ sale_returns : "sale_id"
    customers |o--o{ sale_returns : "customer_id"
    locations ||--o{ sale_returns : "location_id"
    cash_accounts |o--o{ sale_returns : "refund_cash_account_id (composite)"
    sale_returns |o--o{ sale_returns : "replaces_id"
    sale_returns ||--|{ sale_return_items : "sale_return_id"
    sale_items ||--o{ sale_return_items : "sale_item_id"
    products ||--o{ sale_return_items : "item_id"
    units ||--o{ sale_return_items : "entered_unit_id"
    locations ||--o{ stock_adjustments : "location_id"
    stock_adjustments |o--o{ stock_adjustments : "replaces_id"
    stock_adjustments ||--|{ stock_adjustment_items : "stock_adjustment_id"
    items ||--o{ stock_adjustment_items : "item_id"
    locations ||--o{ stock_transfers : "from_location_id"
    locations ||--o{ stock_transfers : "to_location_id"
    stock_transfers ||--|{ stock_transfer_items : "stock_transfer_id"
    items ||--o{ stock_transfer_items : "item_id"
    units |o--o{ stock_transfer_items : "entered_unit_id"
    expense_categories |o--o{ expense_categories : "parent_id"
    expense_categories ||--o{ expenses : "category_id"
    locations ||--o{ expenses : "location_id"
    cash_accounts ||--o{ expenses : "cash_account_id (composite)"
    expenses |o--o{ expenses : "replaces_id"
    locations ||--o{ stock_movements : "location_id"
    items ||--o{ stock_movements : "item_id"
    sale_items |o--o{ stock_movements : "sale_item_id"
    sale_return_items |o--o{ stock_movements : "sale_return_item_id"
    purchase_items |o--o{ stock_movements : "purchase_item_id"
    production_batches |o--o{ stock_movements : "production_batch_id"
    production_material_usage |o--o{ stock_movements : "production_material_usage_id"
    stock_transfer_items |o--o{ stock_movements : "stock_transfer_item_id"
    stock_adjustment_items |o--o{ stock_movements : "stock_adjustment_item_id"
    stock_movements |o--o| stock_movements : "reverses_movement_id (UNIQUE)"
    locations ||--o{ stock_balances : "location_id"
    items ||--o{ stock_balances : "item_id"
    stock_movements ||--o| stock_balances : "last_movement_id (composite) (composite, UNIQUE)"
    locations ||--o{ cash_transactions : "location_id"
    cash_accounts ||--o{ cash_transactions : "cash_account_id (composite)"
    customer_payments |o--o{ cash_transactions : "customer_payment_id (1 original + max 1 reversal)"
    supplier_payments |o--o{ cash_transactions : "supplier_payment_id (1 original + max 1 reversal)"
    expenses |o--o{ cash_transactions : "expense_id (1 original + max 1 reversal)"
    sale_returns |o--o{ cash_transactions : "sale_return_id (1 original + max 1 reversal)"
    cash_transactions |o--o| cash_transactions : "reverses_transaction_id (UNIQUE)"
```

`batch_guard` is a technical table with no relationships (it is the 45th table, so the diagram shows 44).

## 2. Sales, payments and cross-location settlement

An invoice belongs to the **selling** location. A payment belongs to the **receiving** location. The two
are joined only through `payment_allocations`, so they may be different locations.

```mermaid
erDiagram
    locations ||--o{ cash_accounts : "location_id"
    customers |o--o{ sales : "customer_id"
    locations ||--o{ sales : "location_id"
    sales |o--o{ sales : "replaces_id"
    sales ||--o{ sale_items : "sale_id"
    customers |o--o{ customer_payments : "customer_id"
    locations ||--o{ customer_payments : "location_id"
    cash_accounts |o--o{ customer_payments : "cash_account_id (composite)"
    sale_returns |o--o| customer_payments : "sale_return_id (partial UNIQUE)"
    sales |o--o| customer_payments : "walk_in_sale_id (partial UNIQUE)"
    customer_payments |o--o{ customer_payments : "replaces_id"
    customer_payments ||--o{ payment_allocations : "customer_payment_id"
    sales ||--o{ payment_allocations : "sale_id"
    sales ||--o{ sale_returns : "sale_id"
    customers |o--o{ sale_returns : "customer_id"
    locations ||--o{ sale_returns : "location_id"
    cash_accounts |o--o{ sale_returns : "refund_cash_account_id (composite)"
    sale_returns |o--o{ sale_returns : "replaces_id"
    locations ||--o{ cash_transactions : "location_id"
    cash_accounts ||--o{ cash_transactions : "cash_account_id (composite)"
    customer_payments |o--o{ cash_transactions : "customer_payment_id (1 original + max 1 reversal)"
    sale_returns |o--o{ cash_transactions : "sale_return_id (1 original + max 1 reversal)"
    cash_transactions |o--o| cash_transactions : "reverses_transaction_id (UNIQUE)"

    sales {
        text id PK
        text location_id FK
        text doc_no UK
        text customer_id FK "null = walk-in"
        int total_paisa
        int paid_paisa "trigger-maintained"
        int credited_paisa "trigger-maintained"
        text status "unsealed, posted or void (unsealed = inert)"
        int receipt_paisa "declared at posting; not the current paid amount"
        text receipt_payment_id UK "unique, NOT a declared FK (see notes)"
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
    locations ||--o{ production_batches : "location_id"
    production_batches |o--o{ production_batches : "replaces_id"
    production_batches ||--|{ production_material_usage : "batch_id"
    sale_items ||--o{ sale_return_items : "sale_item_id"
    items ||--o{ stock_adjustment_items : "item_id"
    locations ||--o{ stock_transfers : "from_location_id"
    locations ||--o{ stock_transfers : "to_location_id"
    stock_transfers ||--|{ stock_transfer_items : "stock_transfer_id"
    items ||--o{ stock_transfer_items : "item_id"
    locations ||--o{ stock_movements : "location_id"
    items ||--o{ stock_movements : "item_id"
    sale_items |o--o{ stock_movements : "sale_item_id"
    sale_return_items |o--o{ stock_movements : "sale_return_item_id"
    purchase_items |o--o{ stock_movements : "purchase_item_id"
    production_batches |o--o{ stock_movements : "production_batch_id"
    production_material_usage |o--o{ stock_movements : "production_material_usage_id"
    stock_transfer_items |o--o{ stock_movements : "stock_transfer_item_id"
    stock_adjustment_items |o--o{ stock_movements : "stock_adjustment_item_id"
    stock_movements |o--o| stock_movements : "reverses_movement_id (UNIQUE)"
    locations ||--o{ stock_balances : "location_id"
    items ||--o{ stock_balances : "item_id"
    stock_movements ||--o| stock_balances : "last_movement_id (composite) (composite, UNIQUE)"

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
        text entered_unit_id FK "nullable until dispatch"
        int received_qty_milli
        int damaged_qty_milli
        int short_qty_milli
    }
```

## 4. Purchasing and production

```mermaid
erDiagram
    locations ||--o{ cash_accounts : "location_id"
    suppliers ||--o{ purchases : "supplier_id"
    locations ||--o{ purchases : "location_id"
    purchases |o--o{ purchases : "replaces_id"
    purchases ||--o{ purchase_items : "purchase_id"
    raw_materials ||--o{ purchase_items : "item_id"
    suppliers ||--o{ supplier_payments : "supplier_id"
    locations ||--o{ supplier_payments : "location_id"
    cash_accounts ||--o{ supplier_payments : "cash_account_id (composite)"
    supplier_payments |o--o{ supplier_payments : "replaces_id"
    supplier_payments ||--o{ supplier_payment_allocations : "supplier_payment_id"
    purchases ||--o{ supplier_payment_allocations : "purchase_id"
    products ||--o{ recipes : "product_id"
    recipes ||--|{ recipe_items : "recipe_id"
    raw_materials ||--o{ recipe_items : "raw_material_id"
    recipes ||--o{ production_batches : "recipe_id"
    locations ||--o{ production_batches : "location_id"
    products ||--o{ production_batches : "product_id"
    production_batches |o--o{ production_batches : "replaces_id"
    production_batches ||--|{ production_material_usage : "batch_id"
    raw_materials ||--o{ production_material_usage : "raw_material_id"
    locations ||--o{ stock_movements : "location_id"
    purchase_items |o--o{ stock_movements : "purchase_item_id"
    production_batches |o--o{ stock_movements : "production_batch_id"
    production_material_usage |o--o{ stock_movements : "production_material_usage_id"
    stock_movements |o--o| stock_movements : "reverses_movement_id (UNIQUE)"
    locations ||--o{ cash_transactions : "location_id"
    cash_accounts ||--o{ cash_transactions : "cash_account_id (composite)"
    supplier_payments |o--o{ cash_transactions : "supplier_payment_id (1 original + max 1 reversal)"
    cash_transactions |o--o| cash_transactions : "reverses_transaction_id (UNIQUE)"
```

## 5. Access model

```mermaid
erDiagram
    roles ||--o{ users : "role_id"
    roles ||--o{ role_permissions : "role_id"
    permissions ||--o{ role_permissions : "permission_key"
    users ||--o{ user_locations : "user_id"
    locations ||--o{ user_locations : "location_id"
    users ||--o{ user_permission_overrides : "user_id"
    permissions ||--o{ user_permission_overrides : "permission_key"
    locations |o--o{ user_permission_overrides : "location_id"
    users ||--o{ sessions : "user_id"
    users |o--o{ audit_log : "actor_user_id"
    sessions |o--o{ audit_log : "session_id"
    locations |o--o{ audit_log : "location_id"
```
