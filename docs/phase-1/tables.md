# Tables, columns and relationships

**Design approved by the owner on 26 December 2026. Items marked Proposed are not approved.** Tables, constraints and indexes are in `/migrations` (local tests only). Triggers and a hosted database do not exist.
This replaces the 45-table design, which is kept in [superseded/tables.md](superseded/tables.md).

The design has **61 tables**. Nothing in it has been run, on Cloudflare D1 or on SQLite. The older SQLite
prototypes tested the previous design and do not prove anything about this one.

## 1. Conventions

| Topic            | Rule                                                                                                                                                                                                                                                |
| ---------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Types            | `ID` = 26-character text identifier (ULID). `INT`, `TEXT`, `BOOL` (0 or 1), `DATE` (`YYYY-MM-DD`, Pakistan time), `TS` (UTC timestamp). Shown to users as DD-MM-YYYY.                                                                               |
| Required         | A column is required unless marked optional.                                                                                                                                                                                                        |
| Money            | Whole **paisa** as integers. Screens and prints show whole rupees.                                                                                                                                                                                  |
| Quantity         | Integers in thousandths of the item's base unit.                                                                                                                                                                                                    |
| Tax              | There are no tax columns.                                                                                                                                                                                                                           |
| Deletion         | Never. Lists are deactivated; documents are voided. No cascading deletes.                                                                                                                                                                           |
| Sealed documents | A document with lines is saved `unsealed` (no effect), then one final step marks it `posted`. Database triggers check it and create the stock and cash rows. A posted document is never edited.                                                     |
| Correction       | Void with a reason (which reverses stock and cash), then enter a replacement that points at it.                                                                                                                                                     |
| Numbering        | Only tables with `doc_no` are numbered. Each stores location, year and sequence, unique together, and accepts only the next number (direction DD-1, **not proven**). Numbers are never reused.                                                      |
| Attribution      | `created_by` is the selected employee; `session_id` identifies the sign-in. Every create, edit, void and approval also writes `audit_log`.                                                                                                          |
| Approvals        | `pin_approvals` records every approval. `approval_id` or `void_approval_id` on a document links the one that allowed it.                                                                                                                            |
| Derived values   | Customer and supplier balances, paid amounts, delivered quantities, loan and worker-advance balances are calculated from rows, not stored. Only `stock_balances` and `unallocated_paisa` are cached, and triggers keep them equal to their sources. |

### Numbered documents

| Code  | Table                                           | Number location                                       |
| ----- | ----------------------------------------------- | ----------------------------------------------------- |
| `INV` | `sales` (deliveries only)                       | the supplying unit, or `HO` when several units supply |
| `RCP` | `customer_payments` (money and return credits)  | where the money or goods were received                |
| `RET` | `sale_returns`                                  | the unit that received the goods                      |
| `PRD` | `production_batches`                            | the producing unit                                    |
| `ADJ` | `stock_adjustments` (not opening stock)         | the adjusted unit                                     |
| `COL` | `money_transfers` (only out of a unit cash box) | the unit the cash left                                |

`TRF` has no use, because Phase 1 has no stock transfers. Orders, purchases, receipts, supplier payments, credit
notes and expenses have no numbers. Opening entries take no number.

### Uniqueness and lookup rules

| Rule                                                                                     | Where                                              |
| ---------------------------------------------------------------------------------------- | -------------------------------------------------- |
| `idempotency_key` unique, so a repeated form submission cannot post twice                | every sealed table                                 |
| `(location_id, doc_year, doc_seq)` unique, and `doc_no` unique                           | every numbered table                               |
| At most one stock movement per source row and movement type (reversals excepted)         | `stock_movements`                                  |
| At most one original cash row per source; a transfer has one out row and one in row      | `cash_transactions`                                |
| At most one active allocation per payment and target                                     | the three allocation tables                        |
| One active recipe per product; one primary phone and address per customer                | `recipes`, `customer_phones`, `customer_addresses` |
| Indexes on each foreign key used in lists, and on `(location, date)` and `(party, date)` | all document tables                                |

## 2. Table inventory (61)

| Group                     | Tables                                                                                                                                                                                                                                       |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Foundation and access (8) | `locations`, `employees`, `accounts`, `sessions`, `pin_approvals`, `audit_log`, `business_settings`, `numbering_cases`                                                                                                                       |
| Catalog (8)               | `units`, `product_categories`, `items`, `products`, `raw_materials`, `item_unit_conversions`, `item_stock_levels`, `product_prices`                                                                                                          |
| Customers (4)             | `customers`, `customer_phones`, `customer_addresses`, `customer_prices`                                                                                                                                                                      |
| Sales (9)                 | `sales_orders`, `sales_order_items`, `sales`, `sale_items`, `customer_payments`, `payment_allocations`, `sale_returns`, `sale_return_items`, `customer_refunds`                                                                              |
| Purchasing (11)           | `suppliers`, `purchases`, `purchase_items`, `purchase_allocations`, `purchase_receipts`, `purchase_receipt_items`, `supplier_payments`, `supplier_payment_allocations`, `supplier_credit_notes`, `supplier_return_items`, `supplier_refunds` |
| Production and stock (8)  | `recipes`, `recipe_items`, `production_batches`, `production_material_usage`, `stock_adjustments`, `stock_adjustment_items`, `stock_movements`, `stock_balances`                                                                             |
| Expenses and workers (7)  | `expense_categories`, `expenses`, `expense_splits`, `expense_payments`, `expense_payment_allocations`, `workers`, `worker_advance_entries`                                                                                                   |
| Cash, bank and assets (6) | `cash_accounts`, `money_transfers`, `loans`, `money_entries`, `cash_transactions`, `assets`                                                                                                                                                  |

## 3. Foundation and access

### `locations`

Head Office and the three units, held as data.

| Column           | Type | Rules                                                         |
| ---------------- | ---- | ------------------------------------------------------------- |
| `id`             | ID   | primary key (ULID)                                            |
| `code`           | TEXT | unique; `HO`, `JC`, `PH`, `PL`; frozen after first use (X-57) |
| `name`           | TEXT | required                                                      |
| `location_type`  | TEXT | `factory` or `office`, extendable                             |
| `can_hold_stock` | BOOL | 0 for Head Office (X-59)                                      |
| `can_produce`    | BOOL |                                                               |
| `can_hold_cash`  | BOOL | 1 for all four (C10)                                          |
| `status`         | TEXT | `planned`, `operational`, `closed`                            |
| `address`        | TEXT | not yet given; optional                                       |
| `phone`          | TEXT | optional                                                      |

### `employees`

The named people an action is attributed to. Never deleted.

| Column      | Type | Rules                                                                                |
| ----------- | ---- | ------------------------------------------------------------------------------------ |
| `id`        | ID   | primary key (ULID)                                                                   |
| `name`      | TEXT | required                                                                             |
| `job_title` | TEXT | optional                                                                             |
| `is_owner`  | BOOL | exactly one row (Munir Ahmed)                                                        |
| `status`    | TEXT | `active`, `left`, `removed` (removed = hidden from the active list only, X-35, X-36) |

### `accounts`

The two sign-ins: one shared by staff, one for the owner.

| Column               | Type | Rules                                                                                 |
| -------------------- | ---- | ------------------------------------------------------------------------------------- |
| `id`                 | ID   | primary key (ULID)                                                                    |
| `account_type`       | TEXT | `staff` or `owner`; one of each (unique)                                              |
| `username`           | TEXT | unique                                                                                |
| `password_hash`      | TEXT | slow salted hash                                                                      |
| `password_algo`      | TEXT |                                                                                       |
| `employee_id`        | ID   | references `employees`; the owner account only; null for the shared account; optional |
| `pin_hash`           | TEXT | owner account only; optional                                                          |
| `failed_login_count` | INT  |                                                                                       |
| `failed_pin_count`   | INT  |                                                                                       |
| `locked_until`       | TS   | optional                                                                              |
| `is_active`          | BOOL |                                                                                       |

- Only the owner changes a password. There is no self-service password change for employees.

### `sessions`

A signed-in browser and the name selected on it.

| Column        | Type | Rules                                                                                             |
| ------------- | ---- | ------------------------------------------------------------------------------------------------- |
| `id`          | ID   | primary key (ULID)                                                                                |
| `account_id`  | ID   | references `accounts`                                                                             |
| `employee_id` | ID   | references `employees`; selected after sign-in; the owner account is fixed to the owner; optional |
| `token_hash`  | TEXT | unique; the raw token is never stored                                                             |
| `created_at`  | TS   |                                                                                                   |
| `expires_at`  | TS   |                                                                                                   |
| `revoked_at`  | TS   | optional                                                                                          |
| `user_agent`  | TEXT | optional                                                                                          |

- No business record can be saved while `employee_id` is null.
- Choosing a different name creates a new session, so one session never changes identity.

### `pin_approvals`

One row for each use of the owner PIN.

| Column         | Type | Rules                                                             |
| -------------- | ---- | ----------------------------------------------------------------- |
| `id`           | ID   | primary key (ULID)                                                |
| `session_id`   | ID   | references `sessions`; where it was entered                       |
| `requested_by` | ID   | references `employees`                                            |
| `action_key`   | TEXT | which protected action                                            |
| `entity_type`  | TEXT |                                                                   |
| `entity_id`    | ID   | the one record approved                                           |
| `reason`       | TEXT |                                                                   |
| `approved_at`  | TS   |                                                                   |
| `consumed_at`  | TS   | set when the action is posted; an approval is used once; optional |

- Which actions need the PIN is a list in application settings, because the list is only partly approved.

### `audit_log`

Append-only history of who created, edited, cancelled or approved what.

| Column            | Type | Rules                                                          |
| ----------------- | ---- | -------------------------------------------------------------- |
| `id`              | ID   | primary key (ULID)                                             |
| `occurred_at`     | TS   |                                                                |
| `account_id`      | ID   | references `accounts`; null only for failed sign-ins; optional |
| `employee_id`     | ID   | references `employees`; the selected name; optional            |
| `session_id`      | ID   | references `sessions`; optional                                |
| `location_id`     | ID   | references `locations`; optional                               |
| `pin_approval_id` | ID   | references `pin_approvals`; optional                           |
| `action`          | TEXT |                                                                |
| `entity_type`     | TEXT |                                                                |
| `entity_id`       | ID   | required; no foreign key (any table)                           |
| `summary`         | TEXT |                                                                |
| `reason`          | TEXT | required for edit, void, reverse, adjust; optional             |
| `before_json`     | TEXT | optional                                                       |
| `after_json`      | TEXT | optional                                                       |

- Triggers refuse every update and delete.

### `business_settings`

Business name, address, phone, print sizes, PIN action list.

| Column        | Type | Rules                              |
| ------------- | ---- | ---------------------------------- |
| `id`          | ID   | primary key (ULID)                 |
| `setting_key` | TEXT | unique                             |
| `value_json`  | TEXT | valid JSON                         |
| `updated_by`  | ID   | references `employees`; owner only |

### `numbering_cases`

A missing number that was detected and must be explained (X-44).

| Column        | Type | Rules                            |
| ------------- | ---- | -------------------------------- |
| `id`          | ID   | primary key (ULID)               |
| `table_name`  | TEXT |                                  |
| `location_id` | ID   | references `locations`           |
| `doc_year`    | INT  |                                  |
| `doc_seq`     | INT  |                                  |
| `detected_at` | TS   |                                  |
| `status`      | TEXT | `open` or `closed`               |
| `explanation` | TEXT | required to close; optional      |
| `closed_by`   | ID   | references `employees`; optional |

- An open case does not block normal work. No placeholder documents are created.

## 4. Catalog

### `units`

Counting units, entered as data.

| Column      | Type | Rules              |
| ----------- | ---- | ------------------ |
| `id`        | ID   | primary key (ULID) |
| `code`      | TEXT | unique             |
| `name`      | TEXT | required           |
| `is_active` | BOOL |                    |

### `product_categories`

Open list of product groups.

| Column      | Type | Rules                                     |
| ----------- | ---- | ----------------------------------------- |
| `id`        | ID   | primary key (ULID)                        |
| `name`      | TEXT | required                                  |
| `parent_id` | ID   | references `product_categories`; optional |
| `is_active` | BOOL |                                           |

### `items`

Everything that has a stock quantity.

| Column         | Type | Rules                                                                         |
| -------------- | ---- | ----------------------------------------------------------------------------- |
| `id`           | ID   | primary key (ULID)                                                            |
| `item_type`    | TEXT | `product` or `raw_material`                                                   |
| `code`         | TEXT | unique                                                                        |
| `name`         | TEXT | required                                                                      |
| `base_unit_id` | ID   | references `units`; the unit stock is counted in; frozen after first movement |
| `is_active`    | BOOL |                                                                               |

### `products`

Finished goods.

| Column         | Type | Rules                                                   |
| -------------- | ---- | ------------------------------------------------------- |
| `item_id`      | ID   | references `items`; primary key; type must be `product` |
| `category_id`  | ID   | references `product_categories`                         |
| `design`       | TEXT | optional                                                |
| `shape`        | TEXT | optional                                                |
| `size`         | TEXT | optional                                                |
| `thickness_mm` | INT  | optional                                                |
| `colour`       | TEXT | optional                                                |
| `description`  | TEXT | optional                                                |

### `raw_materials`

Cement, sand, crush, colour and similar.

| Column           | Type | Rules                                                        |
| ---------------- | ---- | ------------------------------------------------------------ |
| `item_id`        | ID   | references `items`; primary key; type must be `raw_material` |
| `material_group` | TEXT | optional                                                     |
| `description`    | TEXT | optional                                                     |

- A raw material has one counting unit (its base unit). It has no conversions.

### `item_unit_conversions`

Extra selling units for products, as exact fractions of the base unit.

| Column       | Type | Rules                                |
| ------------ | ---- | ------------------------------------ |
| `id`         | ID   | primary key (ULID)                   |
| `item_id`    | ID   | references `products`; products only |
| `unit_id`    | ID   | references `units`                   |
| `factor_num` | INT  | > 0                                  |
| `factor_den` | INT  | > 0                                  |

- Unique `(item_id, unit_id)`. Each document line copies the factor it used.

### `item_stock_levels`

Low-stock level for each item at each unit.

| Column          | Type | Rules                  |
| --------------- | ---- | ---------------------- |
| `id`            | ID   | primary key (ULID)     |
| `item_id`       | ID   | references `items`     |
| `location_id`   | ID   | references `locations` |
| `minimum_milli` | INT  | >= 0                   |

- Unique `(item_id, location_id)`.

### `product_prices`

Selling price list history, per location. Append-only.

| Column             | Type | Rules                                                                  |
| ------------------ | ---- | ---------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                     |
| `location_id`      | ID   | references `locations`; whose price list; only Head Office has one now |
| `item_id`          | ID   | references `products`                                                  |
| `unit_id`          | ID   | references `units`; the rate unit: square foot or piece                |
| `unit_price_paisa` | INT  | >= 0                                                                   |
| `effective_from`   | DATE |                                                                        |
| `created_at`       | TS   |                                                                        |
| `created_by`       | ID   | references `employees`                                                 |

- A price stays active until a newer row replaces it: the latest `effective_from`, then the latest entry. Rows are never edited.
- The price on an invoice is copied there, so later price changes do not touch existing invoices.
- Every invoice Head Office creates uses the Head Office list, whichever unit supplies the goods (X-99).

## 5. Customers

### `customers`

Every buyer, walk-ins included, has an account.

| Column         | Type | Rules                             |
| -------------- | ---- | --------------------------------- |
| `id`           | ID   | primary key (ULID)                |
| `code`         | TEXT | unique                            |
| `name`         | TEXT | required                          |
| `discount_bps` | INT  | usual discount rate, 0 to 10000   |
| `is_walk_in`   | BOOL | label only; no rule depends on it |
| `notes`        | TEXT | optional                          |
| `is_active`    | BOOL |                                   |

- There is no credit limit column: no mandatory customer credit limit is approved.

### `customer_phones`

Several phone numbers per customer.

| Column        | Type | Rules                    |
| ------------- | ---- | ------------------------ |
| `id`          | ID   | primary key (ULID)       |
| `customer_id` | ID   | references `customers`   |
| `phone`       | TEXT |                          |
| `label`       | TEXT | optional                 |
| `is_primary`  | BOOL | at most one per customer |

### `customer_addresses`

Several addresses per customer.

| Column        | Type | Rules                    |
| ------------- | ---- | ------------------------ |
| `id`          | ID   | primary key (ULID)       |
| `customer_id` | ID   | references `customers`   |
| `address`     | TEXT |                          |
| `city`        | TEXT | optional                 |
| `is_primary`  | BOOL | at most one per customer |

### `customer_prices`

A customer's own price for a product. Append-only.

| Column             | Type | Rules                  |
| ------------------ | ---- | ---------------------- |
| `id`               | ID   | primary key (ULID)     |
| `customer_id`      | ID   | references `customers` |
| `item_id`          | ID   | references `products`  |
| `unit_id`          | ID   | references `units`     |
| `unit_price_paisa` | INT  | >= 0                   |
| `effective_from`   | DATE |                        |
| `created_at`       | TS   |                        |
| `created_by`       | ID   | references `employees` |

- The latest `effective_from`, then the latest entry, is active. Proposed: used before the price list.

## 6. Sales

### `sales_orders`

What a customer has asked for. It moves no stock and creates no due.

| Column                  | Type | Rules                                                         |
| ----------------------- | ---- | ------------------------------------------------------------- |
| `id`                    | ID   | primary key (ULID)                                            |
| `customer_id`           | ID   | references `customers`                                        |
| `order_date`            | DATE |                                                               |
| `status`                | TEXT | `pending`, `in_production`, `ready`, `delivered`, `cancelled` |
| `fulfilment`            | TEXT | `pickup` or `own_transport`                                   |
| `address_id`            | ID   | references `customer_addresses`; delivery address; optional   |
| `discount_bps`          | INT  | agreed rate                                                   |
| `delivery_charge_paisa` | INT  | agreed delivery charge, 0 if none                             |
| `notes`                 | TEXT | optional                                                      |
| `cancel_reason`         | TEXT | required when cancelled; optional                             |
| `cancelled_by`          | ID   | references `employees`; optional                              |
| `created_by`            | ID   | references `employees`                                        |

### `sales_order_items`

Ordered products. Delivered and remaining quantities are derived from invoices.

| Column                | Type | Rules                     |
| --------------------- | ---- | ------------------------- |
| `id`                  | ID   | primary key (ULID)        |
| `sales_order_id`      | ID   | references `sales_orders` |
| `line_no`             | INT  |                           |
| `item_id`             | ID   | references `products`     |
| `unit_id`             | ID   | references `units`        |
| `qty_milli`           | INT  | > 0                       |
| `base_qty_milli`      | INT  | > 0                       |
| `unit_price_paisa`    | INT  | >= 0                      |
| `line_discount_paisa` | INT  | >= 0                      |

- A quantity cannot be reduced below what has already been dispatched.
- `unit_price_paisa` is the agreed price; invoices for the order use it (X-109).

### `sales`

The invoice for one physical delivery. It is created when the goods are dispatched.

| Column                      | Type | Rules                                                                                                                         |
| --------------------------- | ---- | ----------------------------------------------------------------------------------------------------------------------------- |
| `id`                        | ID   | primary key (ULID)                                                                                                            |
| `location_id`               | ID   | references `locations`; always set: the location the record belongs to, and the code in its number if it has one              |
| `doc_year`                  | INT  | year of the document date; empty, with the other two, when the row takes no number; optional                                  |
| `doc_seq`                   | INT  | next consecutive number for (location, year) in this table; empty, with the other two, when the row takes no number; optional |
| `doc_no`                    | TEXT | unique, `LOC-CODE-YEAR-000001`; empty, with the other two, when the row takes no number; optional                             |
| `sale_type`                 | TEXT | `delivery` or `opening_balance` (no number, no lines)                                                                         |
| `customer_id`               | ID   | references `customers`                                                                                                        |
| `sales_order_id`            | ID   | references `sales_orders`; null for a direct counter sale; optional                                                           |
| `replacement_for_return_id` | ID   | references `sale_returns`; when this delivery replaces returned goods; optional                                               |
| `sale_date`                 | DATE | dispatch date; today on a replacement whose original is too old to back-date                                                  |
| `fulfilment`                | TEXT | `pickup` or `own_transport`                                                                                                   |
| `address_id`                | ID   | references `customer_addresses`; optional                                                                                     |
| `vehicle_no`                | TEXT | when needed; optional                                                                                                         |
| `driver_name`               | TEXT | when needed; optional                                                                                                         |
| `delivered_confirmed_at`    | TS   | set once, when delivery is confirmed; optional                                                                                |
| `delivered_confirmed_by`    | ID   | references `employees`; optional                                                                                              |
| `subtotal_paisa`            | INT  | sum of line gross values                                                                                                      |
| `line_discount_paisa`       | INT  | sum of line discounts                                                                                                         |
| `invoice_discount_paisa`    | INT  | whole rupees                                                                                                                  |
| `delivery_charge_paisa`     | INT  | >= 0, whole rupees                                                                                                            |
| `total_paisa`               | INT  | subtotal - both discounts + delivery charge                                                                                   |
| `return_adjustment_paisa`   | INT  | signed, 0 unless it replaces an invoice whose chain has returns; amount due = total + this                                    |
| `notes`                     | TEXT | optional                                                                                                                      |
| `status`                    | TEXT | `unsealed`, `posted` or `void`                                                                                                |
| `idempotency_key`           | TEXT | unique; one per form submission                                                                                               |
| `created_by`                | ID   | references `employees`                                                                                                        |
| `session_id`                | ID   | references `sessions`                                                                                                         |
| `voided_by`                 | ID   | references `employees`; set with `status = void`; optional                                                                    |
| `void_approval_id`          | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                          |
| `voided_at`                 | TS   | set with `status = void`; optional                                                                                            |
| `void_reason`               | TEXT | required when void, at least 5 characters; optional                                                                           |
| `replaces_id`               | ID   | references `sales`; the voided record this one corrects; optional                                                             |

- A delivery invoice always has a number. An opening balance has none and is held under Head Office.
- Number location: the supplying unit if all lines come from one unit, otherwise Head Office. The seal checks this.
- Paid amount, returned amount and balance are derived from allocations. Nothing is stored twice.
- A replacement: `replaces_id` points at the cancelled invoice, which keeps its number, date and reason. `replaces_id` is unique, so there is only one.
- Returns and refunds stay on the cancelled invoice and are never moved or entered again.
- Chain = this invoice and every invoice it replaces, directly or indirectly. Rules on returns cover the whole chain.
- Adjustment = all return credits posted in the chain - the same quantities at this invoice's line values (X-115, X-116).
- Once goods are returned, the customer and the returned products cannot change (X-117).
- Amount due everywhere = total + adjustment - active allocations.
- A plain cancel, without a replacement, is refused while any invoice in the chain has a posted return.
- Owner-only edit or cancel. A correction cancels this invoice with a reason, keeps its history and posts a replacement with a new number (X-101).

### `sale_items`

Invoice lines, each with the unit that supplied it.

| Column                         | Type | Rules                                                                                                                         |
| ------------------------------ | ---- | ----------------------------------------------------------------------------------------------------------------------------- |
| `id`                           | ID   | primary key (ULID)                                                                                                            |
| `sale_id`                      | ID   | references `sales`                                                                                                            |
| `line_no`                      | INT  |                                                                                                                               |
| `sales_order_item_id`          | ID   | references `sales_order_items`; the order line this fulfils; optional                                                         |
| `replaces_sale_item_id`        | ID   | references `sale_items`; unique; the cancelled line this one corrects. Required where that line's chain has returns; optional |
| `supplying_location_id`        | ID   | references `locations`; must hold stock                                                                                       |
| `item_id`                      | ID   | references `products`                                                                                                         |
| `item_description`             | TEXT | name, size and design as sold                                                                                                 |
| `entered_unit_id`              | ID   | references `units`                                                                                                            |
| `entered_qty_milli`            | INT  | > 0                                                                                                                           |
| `factor_num`                   | INT  |                                                                                                                               |
| `factor_den`                   | INT  |                                                                                                                               |
| `base_qty_milli`               | INT  | > 0                                                                                                                           |
| `unit_price_paisa`             | INT  | >= 0                                                                                                                          |
| `gross_paisa`                  | INT  | quantity x price, rounded half up to whole rupees                                                                             |
| `line_discount_paisa`          | INT  | >= 0, whole rupees                                                                                                            |
| `invoice_discount_share_paisa` | INT  | this line's share of the invoice discount                                                                                     |
| `net_paisa`                    | INT  | line value after both discounts                                                                                               |

- Each line with returns in its chain has exactly one replacement line, on the replacing invoice, with the same product and at least the returned quantity.
- Unique `(sale_id, line_no)`. Shares of the invoice discount add up exactly to the header amount.
- Discount share = invoice discount x running total of (gross - line discount) / its sum, rounded half up, less earlier shares.
- For an order, line discount = order line discount x quantity invoiced so far / ordered, rounded half up, less earlier invoices (proposed).
- Net = gross - line discount - discount share. Every amount on an invoice is whole rupees, stored in paisa (X-103, X-107).

### `customer_payments`

Money or credit received from a customer.

| Column              | Type | Rules                                                                                                                         |
| ------------------- | ---- | ----------------------------------------------------------------------------------------------------------------------------- |
| `id`                | ID   | primary key (ULID)                                                                                                            |
| `location_id`       | ID   | references `locations`; always set: the location the record belongs to, and the code in its number if it has one              |
| `doc_year`          | INT  | year of the document date; empty, with the other two, when the row takes no number; optional                                  |
| `doc_seq`           | INT  | next consecutive number for (location, year) in this table; empty, with the other two, when the row takes no number; optional |
| `doc_no`            | TEXT | unique, `LOC-CODE-YEAR-000001`; empty, with the other two, when the row takes no number; optional                             |
| `customer_id`       | ID   | references `customers`                                                                                                        |
| `sales_order_id`    | ID   | references `sales_orders`; set when it is an advance for an order; optional                                                   |
| `sale_return_id`    | ID   | references `sale_returns`; set for `return_credit`; optional                                                                  |
| `payment_date`      | DATE |                                                                                                                               |
| `amount_paisa`      | INT  | > 0                                                                                                                           |
| `method`            | TEXT | `cash`, `bank_transfer`, `return_credit`, `opening_advance`; no customer cheques (X-108)                                      |
| `cash_account_id`   | ID   | references `cash_accounts`; cash and bank transfer: required. Return credit and opening: null; optional                       |
| `reference_no`      | TEXT | bank reference; optional                                                                                                      |
| `acknowledged_at`   | TS   | Head Office acknowledgement of cash received at a unit (X-15); optional                                                       |
| `acknowledged_by`   | ID   | references `employees`; optional                                                                                              |
| `unallocated_paisa` | INT  | 0 to amount; kept by triggers                                                                                                 |
| `status`            | TEXT | `unsealed`, `posted` or `void`                                                                                                |
| `idempotency_key`   | TEXT | unique; one per form submission                                                                                               |
| `created_by`        | ID   | references `employees`                                                                                                        |
| `session_id`        | ID   | references `sessions`                                                                                                         |
| `voided_by`         | ID   | references `employees`; set with `status = void`; optional                                                                    |
| `void_approval_id`  | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                          |
| `voided_at`         | TS   | set with `status = void`; optional                                                                                            |
| `void_reason`       | TEXT | required when void, at least 5 characters; optional                                                                           |
| `replaces_id`       | ID   | references `customer_payments`; the voided record this one corrects; optional                                                 |

- Return credits share the `RCP` sequence (X-53). Opening advances take no number.
- `unallocated_paisa` = amount, less active allocations, less posted refunds that have not bounced. A voided payment has 0 available.
- A payment has no lines, so it is posted in one step.

### `payment_allocations`

How a payment or credit is applied to invoices.

| Column                | Type | Rules                          |
| --------------------- | ---- | ------------------------------ |
| `id`                  | ID   | primary key (ULID)             |
| `customer_payment_id` | ID   | references `customer_payments` |
| `sale_id`             | ID   | references `sales`             |
| `amount_paisa`        | INT  | > 0                            |
| `status`              | TEXT | `active` or `reversed`         |
| `reversal_reason`     | TEXT | optional                       |
| `created_by`          | ID   | references `employees`         |

- Both must belong to the same customer. Allocations cannot exceed the invoice total plus its return adjustment.

### `sale_returns`

Goods physically received back, and how the customer chose to be compensated.

| Column             | Type | Rules                                                                                                            |
| ------------------ | ---- | ---------------------------------------------------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                                                               |
| `location_id`      | ID   | references `locations`; always set: the location the record belongs to, and the code in its number if it has one |
| `doc_year`         | INT  | year of the document date                                                                                        |
| `doc_seq`          | INT  | next consecutive number for (location, year) in this table                                                       |
| `doc_no`           | TEXT | unique, `LOC-CODE-YEAR-000001`                                                                                   |
| `sale_id`          | ID   | references `sales`                                                                                               |
| `customer_id`      | ID   | references `customers`                                                                                           |
| `return_date`      | DATE | date the goods arrived                                                                                           |
| `settlement`       | TEXT | `refund`, `credit` or `replacement`                                                                              |
| `total_paisa`      | INT  | >= 0, from the lines                                                                                             |
| `reason`           | TEXT |                                                                                                                  |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                                                   |
| `idempotency_key`  | TEXT | unique; one per form submission                                                                                  |
| `created_by`       | ID   | references `employees`                                                                                           |
| `session_id`       | ID   | references `sessions`                                                                                            |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                                                       |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                             |
| `voided_at`        | TS   | set with `status = void`; optional                                                                               |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                                              |
| `replaces_id`      | ID   | references `sale_returns`; the voided record this one corrects; optional                                         |

- Number and stock location: the unit that received the goods.
- The customer must be the invoice's customer.
- A total of 0 still returns the stock but creates no credit.
- When the total is above 0, the seal creates one `return_credit` payment for it and applies it to this invoice's unpaid amount first.

### `sale_return_items`

Returned lines.

| Column           | Type | Rules                                                           |
| ---------------- | ---- | --------------------------------------------------------------- |
| `id`             | ID   | primary key (ULID)                                              |
| `sale_return_id` | ID   | references `sale_returns`                                       |
| `sale_item_id`   | ID   | references `sale_items`                                         |
| `base_qty_milli` | INT  | > 0, not above what was sold and not yet returned               |
| `credit_paisa`   | INT  | whole rupees; share of the line's net value (X-110)             |
| `condition`      | TEXT | `sellable` (back to stock) or `damaged` (recorded, not stocked) |

- Unique `(sale_return_id, sale_item_id)`.
- Quantity returned so far includes returns on the lines this one replaces.
- Credit = line net x quantity returned so far / quantity sold, rounded half up to whole rupees, less the credit already in effect for that line, never below 0.
- Credit in effect = posted return credits for the line across its chain, less the adjustment for it. It never exceeds the line net (X-116).

### `customer_refunds`

Money paid back to a customer.

| Column                | Type | Rules                                                                                |
| --------------------- | ---- | ------------------------------------------------------------------------------------ |
| `id`                  | ID   | primary key (ULID)                                                                   |
| `customer_id`         | ID   | references `customers`                                                               |
| `customer_payment_id` | ID   | references `customer_payments`; the unused money or credit being refunded            |
| `sales_order_id`      | ID   | references `sales_orders`; refund of a cancelled order; optional                     |
| `sale_return_id`      | ID   | references `sale_returns`; refund chosen on a return; optional                       |
| `cash_account_id`     | ID   | references `cash_accounts`; for a cheque, the account that pays when it clears       |
| `refund_date`         | DATE |                                                                                      |
| `amount_paisa`        | INT  | > 0, not above the payment's unused amount                                           |
| `method`              | TEXT | `cash`, `bank_transfer`, `cheque`                                                    |
| `reference_no`        | TEXT | optional                                                                             |
| `cheque_state`        | TEXT | `pending`, `cleared`, `bounced`; cheques only (X-106); optional                      |
| `cheque_state_date`   | DATE | optional                                                                             |
| `reason`              | TEXT |                                                                                      |
| `status`              | TEXT | `unsealed`, `posted` or `void`                                                       |
| `idempotency_key`     | TEXT | unique; one per form submission                                                      |
| `approval_id`         | ID   | references `pin_approvals`; required if refunds are on the PIN list; optional        |
| `created_by`          | ID   | references `employees`                                                               |
| `session_id`          | ID   | references `sessions`                                                                |
| `voided_by`           | ID   | references `employees`; set with `status = void`; optional                           |
| `void_approval_id`    | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional |
| `voided_at`           | TS   | set with `status = void`; optional                                                   |
| `void_reason`         | TEXT | required when void, at least 5 characters; optional                                  |
| `replaces_id`         | ID   | references `customer_refunds`; the voided record this one corrects; optional         |

- Customer, order and return must match the payment being refunded.
- Posting a cash or bank-transfer refund creates the cash row; a cheque creates it when cleared. A bounced refund does not use up the credit.

## 7. Purchasing

### `suppliers`

Who the business buys from.

| Column               | Type | Rules                                                          |
| -------------------- | ---- | -------------------------------------------------------------- |
| `id`                 | ID   | primary key (ULID)                                             |
| `code`               | TEXT | unique                                                         |
| `name`               | TEXT | required                                                       |
| `contact_person`     | TEXT | optional                                                       |
| `phone`              | TEXT | optional                                                       |
| `address`            | TEXT | optional                                                       |
| `credit_limit_paisa` | INT  | null = no limit; effect of exceeding it is open (R5); optional |
| `is_active`          | BOOL |                                                                |

### `purchases`

A purchase made at Head Office. It may be recorded before anything arrives. Not numbered.

| Column             | Type | Rules                                                                                |
| ------------------ | ---- | ------------------------------------------------------------------------------------ |
| `id`               | ID   | primary key (ULID)                                                                   |
| `supplier_id`      | ID   | references `suppliers`                                                               |
| `purchase_type`    | TEXT | `purchase` or `opening_balance` (no lines)                                           |
| `purchase_date`    | DATE |                                                                                      |
| `supplier_ref`     | TEXT | supplier's own bill number; optional                                                 |
| `total_paisa`      | INT  |                                                                                      |
| `discount_paisa`   | INT  |                                                                                      |
| `notes`            | TEXT | optional                                                                             |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                       |
| `idempotency_key`  | TEXT | unique; one per form submission                                                      |
| `created_by`       | ID   | references `employees`                                                               |
| `session_id`       | ID   | references `sessions`                                                                |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                           |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional |
| `voided_at`        | TS   | set with `status = void`; optional                                                   |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                  |
| `replaces_id`      | ID   | references `purchases`; the voided record this one corrects; optional                |

- Posting a purchase moves no stock.
- `total_paisa` is net of the discount and equals the sum of the line totals.
- Liability = the values of posted receipt lines that are not replacements (for an opening balance, the total), less return and price-reduction credit notes. Nothing received, nothing owed.
- Amount due = liability less active allocations, never below 0. Allocations above the liability are a supplier advance (X-100).
- A new allocation cannot take allocations above the total less credit notes. A later credit note turns any excess into advance.
- This limit does not apply to the smaller allocation re-entered when a supplier refund releases money.

### `purchase_items`

What was bought: a raw material, an expensed supply, or an asset.

| Column                | Type | Rules                                                                                         |
| --------------------- | ---- | --------------------------------------------------------------------------------------------- |
| `id`                  | ID   | primary key (ULID)                                                                            |
| `purchase_id`         | ID   | references `purchases`                                                                        |
| `line_no`             | INT  |                                                                                               |
| `line_kind`           | TEXT | `material`, `supply` or `asset`                                                               |
| `item_id`             | ID   | references `raw_materials`; `material` only; optional                                         |
| `expense_category_id` | ID   | references `expense_categories`; `supply` only: consumables, fuel, oil, spare parts; optional |
| `description`         | TEXT |                                                                                               |
| `unit_id`             | ID   | references `units`; the material's counting unit; optional                                    |
| `qty_milli`           | INT  | > 0                                                                                           |
| `unit_price_paisa`    | INT  | >= 0                                                                                          |
| `line_total_paisa`    | INT  | qty x price, after any line share of discount                                                 |

- Unique `(purchase_id, line_no)`. A check makes exactly the columns for the kind non-null.
- Price history and supplier comparison are queries on these rows.
- A purchase discount is shared over the lines by value; the shares add up exactly to the discount.
- The supplier is owed only for received quantities; money paid earlier is an advance (X-100).

### `purchase_allocations`

The unit each quantity is meant for (X-60, X-61).

| Column             | Type | Rules                                                                                    |
| ------------------ | ---- | ---------------------------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                                       |
| `purchase_item_id` | ID   | references `purchase_items`                                                              |
| `location_id`      | ID   | references `locations`; material: a unit that holds stock; supply or asset: any location |
| `qty_milli`        | INT  | > 0                                                                                      |
| `status`           | TEXT | `active`, `closed` or `reversed`                                                         |
| `reversal_reason`  | TEXT | required when closed or reversed; optional                                               |
| `reversed_by`      | ID   | references `employees`; optional                                                         |
| `created_by`       | ID   | references `employees`                                                                   |

- Active quantities plus the received quantity of closed allocations equal the line quantity. An allocation is never edited.
- Part received: close it, and allocate the remainder to another unit.
- Voiding a receipt of a closed allocation adds a new allocation for the voided quantity in the same batch.
- It cannot be reversed while a posted receipt points at it.

### `purchase_receipts`

One physical arrival at one unit. Not numbered.

| Column             | Type | Rules                                                                                |
| ------------------ | ---- | ------------------------------------------------------------------------------------ |
| `id`               | ID   | primary key (ULID)                                                                   |
| `purchase_id`      | ID   | references `purchases`                                                               |
| `location_id`      | ID   | references `locations`; where the goods arrived                                      |
| `receipt_date`     | DATE |                                                                                      |
| `notes`            | TEXT | optional                                                                             |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                       |
| `idempotency_key`  | TEXT | unique; one per form submission                                                      |
| `created_by`       | ID   | references `employees`                                                               |
| `session_id`       | ID   | references `sessions`                                                                |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                           |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional |
| `voided_at`        | TS   | set with `status = void`; optional                                                   |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                  |
| `replaces_id`      | ID   | references `purchase_receipts`; the voided record this one corrects; optional        |

### `purchase_receipt_items`

Actual quantity received. Material lines increase stock.

| Column                    | Type | Rules                                                                                    |
| ------------------------- | ---- | ---------------------------------------------------------------------------------------- |
| `id`                      | ID   | primary key (ULID)                                                                       |
| `purchase_receipt_id`     | ID   | references `purchase_receipts`                                                           |
| `purchase_allocation_id`  | ID   | references `purchase_allocations`; must be for the same unit and purchase                |
| `qty_milli`               | INT  | > 0                                                                                      |
| `replaces_return_item_id` | ID   | references `supplier_return_items`; set when these goods replace returned ones; optional |
| `value_paisa`             | INT  | value of this receipt line; liability only when it is not a replacement                  |

- Value = the line total x quantity received so far / quantity bought, rounded half up, less the values of earlier posted non-replacement lines, so a full receipt equals the line total exactly.
- A replacement adds no liability and does not count towards that quantity. It may use a closed allocation. Its stock value is the value the return took out, in proportion.
- Ordinary receipts cannot exceed the allocation. Replacements cannot exceed the returned quantity of a `replacement` note.

### `supplier_payments`

Head Office payment to a supplier. Not numbered.

| Column              | Type | Rules                                                                                                                                    |
| ------------------- | ---- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| `id`                | ID   | primary key (ULID)                                                                                                                       |
| `supplier_id`       | ID   | references `suppliers`                                                                                                                   |
| `payment_date`      | DATE |                                                                                                                                          |
| `amount_paisa`      | INT  | > 0                                                                                                                                      |
| `method`            | TEXT | `cash`, `bank_transfer`, `cheque`, `opening_advance`                                                                                     |
| `cash_account_id`   | ID   | references `cash_accounts`; a Head Office account; for a cheque, the account that pays when it clears; optional                          |
| `reference_no`      | TEXT | optional                                                                                                                                 |
| `cheque_state`      | TEXT | `pending`, `cleared`, `bounced`; cheques only (X-105); optional                                                                          |
| `cheque_state_date` | DATE | optional                                                                                                                                 |
| `unallocated_paisa` | INT  | not allocated to a purchase and not refunded; 0 for a bounced or void payment. The advance also includes allocations above the liability |
| `status`            | TEXT | `unsealed`, `posted` or `void`                                                                                                           |
| `idempotency_key`   | TEXT | unique; one per form submission                                                                                                          |
| `created_by`        | ID   | references `employees`                                                                                                                   |
| `session_id`        | ID   | references `sessions`                                                                                                                    |
| `voided_by`         | ID   | references `employees`; set with `status = void`; optional                                                                               |
| `void_approval_id`  | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                                     |
| `voided_at`         | TS   | set with `status = void`; optional                                                                                                       |
| `void_reason`       | TEXT | required when void, at least 5 characters; optional                                                                                      |
| `replaces_id`       | ID   | references `supplier_payments`; the voided record this one corrects; optional                                                            |

### `supplier_payment_allocations`

Which purchases a payment pays.

| Column                | Type | Rules                          |
| --------------------- | ---- | ------------------------------ |
| `id`                  | ID   | primary key (ULID)             |
| `supplier_payment_id` | ID   | references `supplier_payments` |
| `purchase_id`         | ID   | references `purchases`         |
| `amount_paisa`        | INT  | > 0                            |
| `status`              | TEXT | `active` or `reversed`         |
| `reversal_reason`     | TEXT | optional                       |
| `created_by`          | ID   | references `employees`         |

### `supplier_credit_notes`

Supplier returns and later price reductions. Not numbered.

| Column             | Type | Rules                                                                                                                                           |
| ------------------ | ---- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                                                                                              |
| `supplier_id`      | ID   | references `suppliers`                                                                                                                          |
| `purchase_id`      | ID   | references `purchases`                                                                                                                          |
| `purchase_item_id` | ID   | references `purchase_items`; the line whose price fell; required for `price_reduction`, must belong to this purchase, empty otherwise; optional |
| `kind`             | TEXT | `return`, `replacement` or `price_reduction`                                                                                                    |
| `note_date`        | DATE |                                                                                                                                                 |
| `amount_paisa`     | INT  | reduces what is owed; 0 for a replacement                                                                                                       |
| `supplier_ref`     | TEXT | optional                                                                                                                                        |
| `reason`           | TEXT |                                                                                                                                                 |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                                                                                  |
| `idempotency_key`  | TEXT | unique; one per form submission                                                                                                                 |
| `approval_id`      | ID   | references `pin_approvals`; optional                                                                                                            |
| `created_by`       | ID   | references `employees`                                                                                                                          |
| `session_id`       | ID   | references `sessions`                                                                                                                           |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                                                                                      |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                                            |
| `voided_at`        | TS   | set with `status = void`; optional                                                                                                              |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                                                                             |
| `replaces_id`      | ID   | references `supplier_credit_notes`; the voided record this one corrects; optional                                                               |

- The supplier must be the purchase's supplier. A price reduction cannot exceed the received value of its line less earlier credits.
- A receipt cannot be voided while credits would exceed the remaining received value; void the note first.

### `supplier_return_items`

Goods sent back to the supplier. They leave stock.

| Column                     | Type | Rules                                                       |
| -------------------------- | ---- | ----------------------------------------------------------- |
| `id`                       | ID   | primary key (ULID)                                          |
| `supplier_credit_note_id`  | ID   | references `supplier_credit_notes`                          |
| `purchase_receipt_item_id` | ID   | references `purchase_receipt_items`; what is being returned |
| `qty_milli`                | INT  | > 0                                                         |

### `supplier_refunds`

Money a supplier pays back. Not numbered.

| Column                    | Type | Rules                                                                                                                                                     |
| ------------------------- | ---- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `id`                      | ID   | primary key (ULID)                                                                                                                                        |
| `supplier_id`             | ID   | references `suppliers`                                                                                                                                    |
| `supplier_credit_note_id` | ID   | references `supplier_credit_notes`; the return or price reduction it settles; empty when an advance is given back; optional                               |
| `supplier_payment_id`     | ID   | references `supplier_payments`; the original advance or payment whose money comes back                                                                    |
| `purchase_id`             | ID   | references `purchases`; required when the money is released from a purchase or a note is settled; empty for an advance not linked to a purchase; optional |
| `cash_account_id`         | ID   | references `cash_accounts`; receiving account; Head Office (proposed)                                                                                     |
| `refund_date`             | DATE |                                                                                                                                                           |
| `amount_paisa`            | INT  | > 0                                                                                                                                                       |
| `method`                  | TEXT | `cash` or `bank_transfer`                                                                                                                                 |
| `reference_no`            | TEXT | optional                                                                                                                                                  |
| `status`                  | TEXT | `unsealed`, `posted` or `void`                                                                                                                            |
| `idempotency_key`         | TEXT | unique; one per form submission                                                                                                                           |
| `approval_id`             | ID   | references `pin_approvals`; optional                                                                                                                      |
| `created_by`              | ID   | references `employees`                                                                                                                                    |
| `session_id`              | ID   | references `sessions`                                                                                                                                     |
| `voided_by`               | ID   | references `employees`; set with `status = void`; optional                                                                                                |
| `void_approval_id`        | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                                                      |
| `voided_at`               | TS   | set with `status = void`; optional                                                                                                                        |
| `void_reason`             | TEXT | required when void, at least 5 characters; optional                                                                                                       |
| `replaces_id`             | ID   | references `supplier_refunds`; the voided record this one corrects; optional                                                                              |

- The supplier, payment, any note and any purchase must match.
- A refund released against a purchase names that purchase. One refund covers one purchase; several purchases need separate refunds (X-121).
- With a note, the purchase is the note's purchase. A refund of an advance not linked to any purchase has none.
- Excess = payments applied to the purchase, less the value of goods received net of credit notes.
- A refund may be taken from any payment on the overpaid purchase, up to the total actual excess (X-119).
- From one payment: no more than its unused money plus what it has applied to that purchase, within the excess. Duplicate and excessive refunds are refused.
- With a note, also not above the note amount less earlier refunds on it. Money of a pending or bounced cheque cannot be refunded.
- Money taken from the excess is released first: the allocation is reversed and a smaller one entered, in the same batch.
- Receipts are linked through the purchase; the receipt values used are kept in the audit log.
- Posting creates the cash row. It does not affect profit and loss.

## 8. Production and stock

### `recipes`

Versioned recipe. A change creates a new version.

| Column               | Type | Rules                  |
| -------------------- | ---- | ---------------------- |
| `id`                 | ID   | primary key (ULID)     |
| `product_id`         | ID   | references `products`  |
| `version`            | INT  |                        |
| `batch_output_milli` | INT  | > 0                    |
| `is_active`          | BOOL | one active per product |
| `created_by`         | ID   | references `employees` |

### `recipe_items`

Materials for one standard batch.

| Column                | Type | Rules                      |
| --------------------- | ---- | -------------------------- |
| `id`                  | ID   | primary key (ULID)         |
| `recipe_id`           | ID   | references `recipes`       |
| `raw_material_id`     | ID   | references `raw_materials` |
| `qty_per_batch_milli` | INT  | > 0                        |

### `production_batches`

Completed production at one unit.

| Column              | Type | Rules                                                                                                            |
| ------------------- | ---- | ---------------------------------------------------------------------------------------------------------------- |
| `id`                | ID   | primary key (ULID)                                                                                               |
| `location_id`       | ID   | references `locations`; always set: the location the record belongs to, and the code in its number if it has one |
| `doc_year`          | INT  | year of the document date                                                                                        |
| `doc_seq`           | INT  | next consecutive number for (location, year) in this table                                                       |
| `doc_no`            | TEXT | unique, `LOC-CODE-YEAR-000001`                                                                                   |
| `batch_date`        | DATE |                                                                                                                  |
| `product_id`        | ID   | references `products`                                                                                            |
| `recipe_id`         | ID   | references `recipes`                                                                                             |
| `good_qty_milli`    | INT  | >= 0, added to stock                                                                                             |
| `damaged_qty_milli` | INT  | >= 0, recorded only                                                                                              |
| `notes`             | TEXT | optional                                                                                                         |
| `status`            | TEXT | `unsealed`, `posted` or `void`                                                                                   |
| `idempotency_key`   | TEXT | unique; one per form submission                                                                                  |
| `created_by`        | ID   | references `employees`                                                                                           |
| `session_id`        | ID   | references `sessions`                                                                                            |
| `voided_by`         | ID   | references `employees`; set with `status = void`; optional                                                       |
| `void_approval_id`  | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                             |
| `voided_at`         | TS   | set with `status = void`; optional                                                                               |
| `void_reason`       | TEXT | required when void, at least 5 characters; optional                                                              |
| `replaces_id`       | ID   | references `production_batches`; the voided record this one corrects; optional                                   |

- No cost per tile or product, no curing stage, no second grade.

### `production_material_usage`

Materials consumed by the batch.

| Column               | Type | Rules                            |
| -------------------- | ---- | -------------------------------- |
| `id`                 | ID   | primary key (ULID)               |
| `batch_id`           | ID   | references `production_batches`  |
| `raw_material_id`    | ID   | references `raw_materials`       |
| `expected_qty_milli` | INT  | from the recipe                  |
| `actual_qty_milli`   | INT  | taken from stock, waste included |
| `wasted_qty_milli`   | INT  | 0 to actual                      |

### `stock_adjustments`

Opening stock, counts, damage and loss.

| Column             | Type | Rules                                                                                                                         |
| ------------------ | ---- | ----------------------------------------------------------------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                                                                            |
| `location_id`      | ID   | references `locations`; always set: the location the record belongs to, and the code in its number if it has one              |
| `doc_year`         | INT  | year of the document date; empty, with the other two, when the row takes no number; optional                                  |
| `doc_seq`          | INT  | next consecutive number for (location, year) in this table; empty, with the other two, when the row takes no number; optional |
| `doc_no`           | TEXT | unique, `LOC-CODE-YEAR-000001`; empty, with the other two, when the row takes no number; optional                             |
| `adjustment_type`  | TEXT | `opening_balance`, `count_correction`, `damage`, `loss`, `found`, `other`                                                     |
| `adjustment_date`  | DATE |                                                                                                                               |
| `reason`           | TEXT |                                                                                                                               |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                                                                |
| `idempotency_key`  | TEXT | unique; one per form submission                                                                                               |
| `approval_id`      | ID   | references `pin_approvals`; owner PIN; optional                                                                               |
| `created_by`       | ID   | references `employees`                                                                                                        |
| `session_id`       | ID   | references `sessions`                                                                                                         |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                                                                    |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                          |
| `voided_at`        | TS   | set with `status = void`; optional                                                                                            |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                                                           |
| `replaces_id`      | ID   | references `stock_adjustments`; the voided record this one corrects; optional                                                 |

- Posting requires an owner PIN approval, opening stock included.
- Opening stock (`opening_balance`) takes no `ADJ` number. It is a separate record for each location, with quantities, date, location and audit history (X-120).
- A wrong opening record is voided with a reason and entered again.

### `stock_adjustment_items`

Adjusted items.

| Column                | Type | Rules                                                                   |
| --------------------- | ---- | ----------------------------------------------------------------------- |
| `id`                  | ID   | primary key (ULID)                                                      |
| `stock_adjustment_id` | ID   | references `stock_adjustments`                                          |
| `line_no`             | INT  |                                                                         |
| `item_id`             | ID   | references `items`                                                      |
| `counted_qty_milli`   | INT  | for counts; optional                                                    |
| `delta_qty_milli`     | INT  | signed, not 0                                                           |
| `unit_cost_paisa`     | INT  | raw material opening stock, or found with no existing average; optional |

### `stock_movements`

The only record of how stock changed. Append-only.

| Column                         | Type | Rules                                                                               |
| ------------------------------ | ---- | ----------------------------------------------------------------------------------- |
| `seq`                          | INT  | primary key, insertion order                                                        |
| `id`                           | ID   | unique                                                                              |
| `location_id`                  | ID   | references `locations`                                                              |
| `item_id`                      | ID   | references `items`                                                                  |
| `movement_type`                | TEXT | see workflows.md                                                                    |
| `quantity_milli`               | INT  | signed, not 0                                                                       |
| `value_paisa`                  | INT  | signed; raw materials only, null for products; optional                             |
| `movement_date`                | DATE |                                                                                     |
| `sale_item_id`                 | ID   | references `sale_items`; source; optional                                           |
| `sale_return_item_id`          | ID   | references `sale_return_items`; source; optional                                    |
| `purchase_receipt_item_id`     | ID   | references `purchase_receipt_items`; source; optional                               |
| `supplier_return_item_id`      | ID   | references `supplier_return_items`; source; optional                                |
| `production_batch_id`          | ID   | references `production_batches`; source; optional                                   |
| `production_material_usage_id` | ID   | references `production_material_usage`; source; optional                            |
| `stock_adjustment_item_id`     | ID   | references `stock_adjustment_items`; source; optional                               |
| `reverses_movement_id`         | ID   | references `stock_movements`; unique; a movement is reversed at most once; optional |
| `created_at`                   | TS   |                                                                                     |

- A check allows exactly one source (a reversal keeps its original's source). Triggers create the rows and refuse update and delete.

### `stock_balances`

Current quantity, and value for raw materials, per unit and item.

| Column             | Type | Rules                                       |
| ------------------ | ---- | ------------------------------------------- |
| `location_id`      | ID   | references `locations`; key                 |
| `item_id`          | ID   | references `items`; key                     |
| `quantity_milli`   | INT  | never below 0                               |
| `value_paisa`      | INT  | raw materials only; never below 0; optional |
| `last_movement_id` | ID   | references `stock_movements`; unique        |
| `updated_at`       | TS   |                                             |

- Primary key `(location_id, item_id)`. Written only by the movement trigger, and must equal the ledger.

## 9. Expenses and workers

### `expense_categories`

Open list. Production categories are marked.

| Column          | Type | Rules                                              |
| --------------- | ---- | -------------------------------------------------- |
| `id`            | ID   | primary key (ULID)                                 |
| `name`          | TEXT | required                                           |
| `parent_id`     | ID   | references `expense_categories`; optional          |
| `is_production` | BOOL | labour, electricity, fuel, maintenance and similar |
| `is_active`     | BOOL |                                                    |

### `expenses`

One cost. Not numbered.

| Column             | Type | Rules                                                                                |
| ------------------ | ---- | ------------------------------------------------------------------------------------ |
| `id`               | ID   | primary key (ULID)                                                                   |
| `category_id`      | ID   | references `expense_categories`                                                      |
| `expense_date`     | DATE |                                                                                      |
| `amount_paisa`     | INT  | > 0                                                                                  |
| `payee`            | TEXT | optional                                                                             |
| `worker_id`        | ID   | references `workers`; wages and daily payments; optional                             |
| `description`      | TEXT |                                                                                      |
| `receipt_ref`      | TEXT | optional; optional                                                                   |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                       |
| `idempotency_key`  | TEXT | unique; one per form submission                                                      |
| `created_by`       | ID   | references `employees`                                                               |
| `session_id`       | ID   | references `sessions`                                                                |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                           |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional |
| `voided_at`        | TS   | set with `status = void`; optional                                                   |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                  |
| `replaces_id`      | ID   | references `expenses`; the voided record this one corrects; optional                 |

- Only the owner edits a saved expense. An edit voids and replaces it.

### `expense_splits`

The location or locations that bear the cost.

| Column         | Type | Rules                  |
| -------------- | ---- | ---------------------- |
| `id`           | ID   | primary key (ULID)     |
| `expense_id`   | ID   | references `expenses`  |
| `location_id`  | ID   | references `locations` |
| `amount_paisa` | INT  | > 0                    |

- Unique `(expense_id, location_id)`. Splits add up to the expense; the seal checks it.

### `expense_payments`

Money paid out for expenses.

| Column              | Type | Rules                                                                                |
| ------------------- | ---- | ------------------------------------------------------------------------------------ |
| `id`                | ID   | primary key (ULID)                                                                   |
| `cash_account_id`   | ID   | references `cash_accounts`; for a cheque, the account that pays when it clears       |
| `payment_date`      | DATE |                                                                                      |
| `amount_paisa`      | INT  | > 0                                                                                  |
| `method`            | TEXT | `cash`, `bank_transfer`, `cheque`                                                    |
| `reference_no`      | TEXT | optional                                                                             |
| `cheque_state`      | TEXT | `pending`, `cleared`, `bounced`; cheques only (X-106); optional                      |
| `cheque_state_date` | DATE | optional                                                                             |
| `status`            | TEXT | `unsealed`, `posted` or `void`                                                       |
| `idempotency_key`   | TEXT | unique; one per form submission                                                      |
| `created_by`        | ID   | references `employees`                                                               |
| `session_id`        | ID   | references `sessions`                                                                |
| `voided_by`         | ID   | references `employees`; set with `status = void`; optional                           |
| `void_approval_id`  | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional |
| `voided_at`         | TS   | set with `status = void`; optional                                                   |
| `void_reason`       | TEXT | required when void, at least 5 characters; optional                                  |
| `replaces_id`       | ID   | references `expense_payments`; the voided record this one corrects; optional         |

- The cash row of a cheque is created when it clears. A bounced payment is left out of what has been paid.

### `expense_payment_allocations`

One payment over many expenses, or many payments to one.

| Column               | Type | Rules                         |
| -------------------- | ---- | ----------------------------- |
| `id`                 | ID   | primary key (ULID)            |
| `expense_payment_id` | ID   | references `expense_payments` |
| `expense_id`         | ID   | references `expenses`         |
| `amount_paisa`       | INT  | > 0                           |
| `status`             | TEXT | `active` or `reversed`        |
| `reversal_reason`    | TEXT | optional                      |
| `created_by`         | ID   | references `employees`        |

- The allocations of a payment add up to its amount when posted.
- A wrong one is reversed with a reason and re-entered; an expense cannot be over-paid.
- Paid on an expense = active allocations of payments not bounced or void, plus advance deductions linked to it.

### `workers`

Labourers who receive wages or advances. They do not sign in.

| Column        | Type | Rules                                        |
| ------------- | ---- | -------------------------------------------- |
| `id`          | ID   | primary key (ULID)                           |
| `name`        | TEXT | required                                     |
| `location_id` | ID   | references `locations`; usual unit; optional |
| `phone`       | TEXT | optional                                     |
| `is_active`   | BOOL |                                              |

### `worker_advance_entries`

Each worker's advance balance.

| Column             | Type | Rules                                                                                |
| ------------------ | ---- | ------------------------------------------------------------------------------------ |
| `id`               | ID   | primary key (ULID)                                                                   |
| `worker_id`        | ID   | references `workers`                                                                 |
| `entry_date`       | DATE |                                                                                      |
| `entry_type`       | TEXT | `opening`, `given`, `repaid`, `deducted_from_wages`                                  |
| `amount_paisa`     | INT  | > 0                                                                                  |
| `cash_account_id`  | ID   | references `cash_accounts`; `given` and `repaid` only; optional                      |
| `expense_id`       | ID   | references `expenses`; wage expense it was deducted from; optional                   |
| `notes`            | TEXT | optional                                                                             |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                       |
| `idempotency_key`  | TEXT | unique; one per form submission                                                      |
| `created_by`       | ID   | references `employees`                                                               |
| `session_id`       | ID   | references `sessions`                                                                |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                           |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional |
| `voided_at`        | TS   | set with `status = void`; optional                                                   |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                  |
| `replaces_id`      | ID   | references `worker_advance_entries`; the voided record this one corrects; optional   |

## 10. Cash, bank and assets

### `cash_accounts`

A cash box or a bank account.

| Column          | Type | Rules                                        |
| --------------- | ---- | -------------------------------------------- |
| `id`            | ID   | primary key (ULID)                           |
| `location_id`   | ID   | references `locations`                       |
| `name`          | TEXT | required                                     |
| `account_type`  | TEXT | `cash` or `bank`; `bank` only at Head Office |
| `account_label` | TEXT | bank name and last 4 digits; optional        |
| `is_active`     | BOOL |                                              |

- Balances are the sum of the ledger. Full account numbers are never stored.

### `money_transfers`

Money moved between the business's own accounts.

| Column             | Type | Rules                                                                                                                         |
| ------------------ | ---- | ----------------------------------------------------------------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                                                                            |
| `location_id`      | ID   | references `locations`; always set: the location the record belongs to, and the code in its number if it has one              |
| `doc_year`         | INT  | year of the document date; empty, with the other two, when the row takes no number; optional                                  |
| `doc_seq`          | INT  | next consecutive number for (location, year) in this table; empty, with the other two, when the row takes no number; optional |
| `doc_no`           | TEXT | unique, `LOC-CODE-YEAR-000001`; empty, with the other two, when the row takes no number; optional                             |
| `from_account_id`  | ID   | references `cash_accounts`                                                                                                    |
| `to_account_id`    | ID   | references `cash_accounts`; must differ                                                                                       |
| `transfer_date`    | DATE |                                                                                                                               |
| `amount_paisa`     | INT  | > 0                                                                                                                           |
| `reference_no`     | TEXT | optional                                                                                                                      |
| `notes`            | TEXT | optional                                                                                                                      |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                                                                |
| `idempotency_key`  | TEXT | unique; one per form submission                                                                                               |
| `created_by`       | ID   | references `employees`                                                                                                        |
| `session_id`       | ID   | references `sessions`                                                                                                         |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                                                                    |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                          |
| `voided_at`        | TS   | set with `status = void`; optional                                                                                            |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                                                           |
| `replaces_id`      | ID   | references `money_transfers`; the voided record this one corrects; optional                                                   |

- Money leaving a unit cash box takes a `COL` number with the unit's code. Head Office deposits and bank-to-bank transfers take no number.
- Proposed: cash collected from units goes into its own Head Office cash account until banked.
- Unit cash not yet deposited = unit cash boxes plus that account.

### `loans`

A loan taken or given.

| Column       | Type | Rules                  |
| ------------ | ---- | ---------------------- |
| `id`         | ID   | primary key (ULID)     |
| `direction`  | TEXT | `received` or `given`  |
| `party_name` | TEXT |                        |
| `notes`      | TEXT | optional               |
| `created_by` | ID   | references `employees` |

### `money_entries`

Money in or out that is not a sale, purchase or expense.

| Column             | Type | Rules                                                                                                                                 |
| ------------------ | ---- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                                                                                    |
| `cash_account_id`  | ID   | references `cash_accounts`; null only for `opening_loan`, which moves no money; optional                                              |
| `entry_type`       | TEXT | `opening_balance`, `owner_withdrawal`, `owner_deposit`, `loan_received`, `loan_repaid`, `loan_given`, `loan_returned`, `opening_loan` |
| `loan_id`          | ID   | references `loans`; loan types only; optional                                                                                         |
| `entry_date`       | DATE |                                                                                                                                       |
| `amount_paisa`     | INT  | > 0; the type gives the direction                                                                                                     |
| `reason`           | TEXT |                                                                                                                                       |
| `status`           | TEXT | `unsealed`, `posted` or `void`                                                                                                        |
| `idempotency_key`  | TEXT | unique; one per form submission                                                                                                       |
| `approval_id`      | ID   | references `pin_approvals`; optional                                                                                                  |
| `created_by`       | ID   | references `employees`                                                                                                                |
| `session_id`       | ID   | references `sessions`                                                                                                                 |
| `voided_by`        | ID   | references `employees`; set with `status = void`; optional                                                                            |
| `void_approval_id` | ID   | references `pin_approvals`; owner PIN approval, where the action needs one; optional                                                  |
| `voided_at`        | TS   | set with `status = void`; optional                                                                                                    |
| `void_reason`      | TEXT | required when void, at least 5 characters; optional                                                                                   |
| `replaces_id`      | ID   | references `money_entries`; the voided record this one corrects; optional                                                             |

- None of these entries affects profit and loss.

### `cash_transactions`

Append-only cash and bank ledger.

| Column                    | Type | Rules                                                     |
| ------------------------- | ---- | --------------------------------------------------------- |
| `id`                      | ID   | primary key (ULID)                                        |
| `cash_account_id`         | ID   | references `cash_accounts`                                |
| `amount_paisa`            | INT  | signed, not 0                                             |
| `txn_date`                | DATE |                                                           |
| `customer_payment_id`     | ID   | references `customer_payments`; source; optional          |
| `customer_refund_id`      | ID   | references `customer_refunds`; source; optional           |
| `supplier_payment_id`     | ID   | references `supplier_payments`; source; optional          |
| `supplier_refund_id`      | ID   | references `supplier_refunds`; source; money in; optional |
| `expense_payment_id`      | ID   | references `expense_payments`; source; optional           |
| `worker_advance_entry_id` | ID   | references `worker_advance_entries`; source; optional     |
| `money_transfer_id`       | ID   | references `money_transfers`; source; two rows; optional  |
| `money_entry_id`          | ID   | references `money_entries`; source; optional              |
| `reverses_transaction_id` | ID   | references `cash_transactions`; unique; optional          |
| `created_at`              | TS   |                                                           |

- Exactly one source. Rows are created by triggers from the source and are never edited.

### `assets`

Register of machinery, moulds and equipment, kept apart from materials.

| Column             | Type | Rules                                                                 |
| ------------------ | ---- | --------------------------------------------------------------------- |
| `id`               | ID   | primary key (ULID)                                                    |
| `asset_type`       | TEXT | `machinery`, `mould`, `equipment`                                     |
| `name`             | TEXT | required                                                              |
| `location_id`      | ID   | references `locations`                                                |
| `quantity`         | INT  | > 0                                                                   |
| `condition`        | TEXT | optional                                                              |
| `purchase_item_id` | ID   | references `purchase_items`; when bought through a purchase; optional |
| `status`           | TEXT | `in_use`, `broken`, `disposed`                                        |
| `notes`            | TEXT | optional                                                              |

- No depreciation is calculated. Changes are kept in the audit log.

## 11. Foreign-key catalogue

**241 foreign keys** in total: 162 relationships listed below and drawn in [er-diagram.md](er-diagram.md), and 79
attribution columns (who created, cancelled, approved, and from which session) that point at `employees`,
`sessions` or `pin_approvals`. The attribution columns appear in the column tables above but are not drawn.
All are `ON DELETE RESTRICT`.

| #   | Parent                      | Child                          | Column                         | Required |
| --- | --------------------------- | ------------------------------ | ------------------------------ | -------- |
| 1   | `employees`                 | `accounts`                     | `employee_id`                  | no       |
| 2   | `accounts`                  | `sessions`                     | `account_id`                   | yes      |
| 3   | `employees`                 | `sessions`                     | `employee_id`                  | no       |
| 4   | `sessions`                  | `pin_approvals`                | `session_id`                   | yes      |
| 5   | `employees`                 | `pin_approvals`                | `requested_by`                 | yes      |
| 6   | `accounts`                  | `audit_log`                    | `account_id`                   | no       |
| 7   | `employees`                 | `audit_log`                    | `employee_id`                  | no       |
| 8   | `sessions`                  | `audit_log`                    | `session_id`                   | no       |
| 9   | `locations`                 | `audit_log`                    | `location_id`                  | no       |
| 10  | `pin_approvals`             | `audit_log`                    | `pin_approval_id`              | no       |
| 11  | `locations`                 | `numbering_cases`              | `location_id`                  | yes      |
| 12  | `product_categories`        | `product_categories`           | `parent_id`                    | no       |
| 13  | `units`                     | `items`                        | `base_unit_id`                 | yes      |
| 14  | `items`                     | `products`                     | `item_id`                      | yes      |
| 15  | `product_categories`        | `products`                     | `category_id`                  | yes      |
| 16  | `items`                     | `raw_materials`                | `item_id`                      | yes      |
| 17  | `products`                  | `item_unit_conversions`        | `item_id`                      | yes      |
| 18  | `units`                     | `item_unit_conversions`        | `unit_id`                      | yes      |
| 19  | `items`                     | `item_stock_levels`            | `item_id`                      | yes      |
| 20  | `locations`                 | `item_stock_levels`            | `location_id`                  | yes      |
| 21  | `locations`                 | `product_prices`               | `location_id`                  | yes      |
| 22  | `products`                  | `product_prices`               | `item_id`                      | yes      |
| 23  | `units`                     | `product_prices`               | `unit_id`                      | yes      |
| 24  | `customers`                 | `customer_phones`              | `customer_id`                  | yes      |
| 25  | `customers`                 | `customer_addresses`           | `customer_id`                  | yes      |
| 26  | `customers`                 | `customer_prices`              | `customer_id`                  | yes      |
| 27  | `products`                  | `customer_prices`              | `item_id`                      | yes      |
| 28  | `units`                     | `customer_prices`              | `unit_id`                      | yes      |
| 29  | `customers`                 | `sales_orders`                 | `customer_id`                  | yes      |
| 30  | `customer_addresses`        | `sales_orders`                 | `address_id`                   | no       |
| 31  | `sales_orders`              | `sales_order_items`            | `sales_order_id`               | yes      |
| 32  | `products`                  | `sales_order_items`            | `item_id`                      | yes      |
| 33  | `units`                     | `sales_order_items`            | `unit_id`                      | yes      |
| 34  | `locations`                 | `sales`                        | `location_id`                  | yes      |
| 35  | `customers`                 | `sales`                        | `customer_id`                  | yes      |
| 36  | `sales_orders`              | `sales`                        | `sales_order_id`               | no       |
| 37  | `sale_returns`              | `sales`                        | `replacement_for_return_id`    | no       |
| 38  | `customer_addresses`        | `sales`                        | `address_id`                   | no       |
| 39  | `sales`                     | `sales`                        | `replaces_id`                  | no       |
| 40  | `sales`                     | `sale_items`                   | `sale_id`                      | yes      |
| 41  | `sales_order_items`         | `sale_items`                   | `sales_order_item_id`          | no       |
| 42  | `sale_items`                | `sale_items`                   | `replaces_sale_item_id`        | no       |
| 43  | `locations`                 | `sale_items`                   | `supplying_location_id`        | yes      |
| 44  | `products`                  | `sale_items`                   | `item_id`                      | yes      |
| 45  | `units`                     | `sale_items`                   | `entered_unit_id`              | yes      |
| 46  | `locations`                 | `customer_payments`            | `location_id`                  | yes      |
| 47  | `customers`                 | `customer_payments`            | `customer_id`                  | yes      |
| 48  | `sales_orders`              | `customer_payments`            | `sales_order_id`               | no       |
| 49  | `sale_returns`              | `customer_payments`            | `sale_return_id`               | no       |
| 50  | `cash_accounts`             | `customer_payments`            | `cash_account_id`              | no       |
| 51  | `customer_payments`         | `customer_payments`            | `replaces_id`                  | no       |
| 52  | `customer_payments`         | `payment_allocations`          | `customer_payment_id`          | yes      |
| 53  | `sales`                     | `payment_allocations`          | `sale_id`                      | yes      |
| 54  | `locations`                 | `sale_returns`                 | `location_id`                  | yes      |
| 55  | `sales`                     | `sale_returns`                 | `sale_id`                      | yes      |
| 56  | `customers`                 | `sale_returns`                 | `customer_id`                  | yes      |
| 57  | `sale_returns`              | `sale_returns`                 | `replaces_id`                  | no       |
| 58  | `sale_returns`              | `sale_return_items`            | `sale_return_id`               | yes      |
| 59  | `sale_items`                | `sale_return_items`            | `sale_item_id`                 | yes      |
| 60  | `customers`                 | `customer_refunds`             | `customer_id`                  | yes      |
| 61  | `customer_payments`         | `customer_refunds`             | `customer_payment_id`          | yes      |
| 62  | `sales_orders`              | `customer_refunds`             | `sales_order_id`               | no       |
| 63  | `sale_returns`              | `customer_refunds`             | `sale_return_id`               | no       |
| 64  | `cash_accounts`             | `customer_refunds`             | `cash_account_id`              | yes      |
| 65  | `pin_approvals`             | `customer_refunds`             | `approval_id`                  | no       |
| 66  | `customer_refunds`          | `customer_refunds`             | `replaces_id`                  | no       |
| 67  | `suppliers`                 | `purchases`                    | `supplier_id`                  | yes      |
| 68  | `purchases`                 | `purchases`                    | `replaces_id`                  | no       |
| 69  | `purchases`                 | `purchase_items`               | `purchase_id`                  | yes      |
| 70  | `raw_materials`             | `purchase_items`               | `item_id`                      | no       |
| 71  | `expense_categories`        | `purchase_items`               | `expense_category_id`          | no       |
| 72  | `units`                     | `purchase_items`               | `unit_id`                      | no       |
| 73  | `purchase_items`            | `purchase_allocations`         | `purchase_item_id`             | yes      |
| 74  | `locations`                 | `purchase_allocations`         | `location_id`                  | yes      |
| 75  | `purchases`                 | `purchase_receipts`            | `purchase_id`                  | yes      |
| 76  | `locations`                 | `purchase_receipts`            | `location_id`                  | yes      |
| 77  | `purchase_receipts`         | `purchase_receipts`            | `replaces_id`                  | no       |
| 78  | `purchase_receipts`         | `purchase_receipt_items`       | `purchase_receipt_id`          | yes      |
| 79  | `purchase_allocations`      | `purchase_receipt_items`       | `purchase_allocation_id`       | yes      |
| 80  | `supplier_return_items`     | `purchase_receipt_items`       | `replaces_return_item_id`      | no       |
| 81  | `suppliers`                 | `supplier_payments`            | `supplier_id`                  | yes      |
| 82  | `cash_accounts`             | `supplier_payments`            | `cash_account_id`              | no       |
| 83  | `supplier_payments`         | `supplier_payments`            | `replaces_id`                  | no       |
| 84  | `supplier_payments`         | `supplier_payment_allocations` | `supplier_payment_id`          | yes      |
| 85  | `purchases`                 | `supplier_payment_allocations` | `purchase_id`                  | yes      |
| 86  | `suppliers`                 | `supplier_credit_notes`        | `supplier_id`                  | yes      |
| 87  | `purchases`                 | `supplier_credit_notes`        | `purchase_id`                  | yes      |
| 88  | `purchase_items`            | `supplier_credit_notes`        | `purchase_item_id`             | no       |
| 89  | `pin_approvals`             | `supplier_credit_notes`        | `approval_id`                  | no       |
| 90  | `supplier_credit_notes`     | `supplier_credit_notes`        | `replaces_id`                  | no       |
| 91  | `supplier_credit_notes`     | `supplier_return_items`        | `supplier_credit_note_id`      | yes      |
| 92  | `purchase_receipt_items`    | `supplier_return_items`        | `purchase_receipt_item_id`     | yes      |
| 93  | `suppliers`                 | `supplier_refunds`             | `supplier_id`                  | yes      |
| 94  | `supplier_credit_notes`     | `supplier_refunds`             | `supplier_credit_note_id`      | no       |
| 95  | `supplier_payments`         | `supplier_refunds`             | `supplier_payment_id`          | yes      |
| 96  | `purchases`                 | `supplier_refunds`             | `purchase_id`                  | no       |
| 97  | `cash_accounts`             | `supplier_refunds`             | `cash_account_id`              | yes      |
| 98  | `pin_approvals`             | `supplier_refunds`             | `approval_id`                  | no       |
| 99  | `supplier_refunds`          | `supplier_refunds`             | `replaces_id`                  | no       |
| 100 | `products`                  | `recipes`                      | `product_id`                   | yes      |
| 101 | `recipes`                   | `recipe_items`                 | `recipe_id`                    | yes      |
| 102 | `raw_materials`             | `recipe_items`                 | `raw_material_id`              | yes      |
| 103 | `locations`                 | `production_batches`           | `location_id`                  | yes      |
| 104 | `products`                  | `production_batches`           | `product_id`                   | yes      |
| 105 | `recipes`                   | `production_batches`           | `recipe_id`                    | yes      |
| 106 | `production_batches`        | `production_batches`           | `replaces_id`                  | no       |
| 107 | `production_batches`        | `production_material_usage`    | `batch_id`                     | yes      |
| 108 | `raw_materials`             | `production_material_usage`    | `raw_material_id`              | yes      |
| 109 | `locations`                 | `stock_adjustments`            | `location_id`                  | yes      |
| 110 | `pin_approvals`             | `stock_adjustments`            | `approval_id`                  | no       |
| 111 | `stock_adjustments`         | `stock_adjustments`            | `replaces_id`                  | no       |
| 112 | `stock_adjustments`         | `stock_adjustment_items`       | `stock_adjustment_id`          | yes      |
| 113 | `items`                     | `stock_adjustment_items`       | `item_id`                      | yes      |
| 114 | `locations`                 | `stock_movements`              | `location_id`                  | yes      |
| 115 | `items`                     | `stock_movements`              | `item_id`                      | yes      |
| 116 | `sale_items`                | `stock_movements`              | `sale_item_id`                 | no       |
| 117 | `sale_return_items`         | `stock_movements`              | `sale_return_item_id`          | no       |
| 118 | `purchase_receipt_items`    | `stock_movements`              | `purchase_receipt_item_id`     | no       |
| 119 | `supplier_return_items`     | `stock_movements`              | `supplier_return_item_id`      | no       |
| 120 | `production_batches`        | `stock_movements`              | `production_batch_id`          | no       |
| 121 | `production_material_usage` | `stock_movements`              | `production_material_usage_id` | no       |
| 122 | `stock_adjustment_items`    | `stock_movements`              | `stock_adjustment_item_id`     | no       |
| 123 | `stock_movements`           | `stock_movements`              | `reverses_movement_id`         | no       |
| 124 | `locations`                 | `stock_balances`               | `location_id`                  | yes      |
| 125 | `items`                     | `stock_balances`               | `item_id`                      | yes      |
| 126 | `stock_movements`           | `stock_balances`               | `last_movement_id`             | yes      |
| 127 | `expense_categories`        | `expense_categories`           | `parent_id`                    | no       |
| 128 | `expense_categories`        | `expenses`                     | `category_id`                  | yes      |
| 129 | `workers`                   | `expenses`                     | `worker_id`                    | no       |
| 130 | `expenses`                  | `expenses`                     | `replaces_id`                  | no       |
| 131 | `expenses`                  | `expense_splits`               | `expense_id`                   | yes      |
| 132 | `locations`                 | `expense_splits`               | `location_id`                  | yes      |
| 133 | `cash_accounts`             | `expense_payments`             | `cash_account_id`              | yes      |
| 134 | `expense_payments`          | `expense_payments`             | `replaces_id`                  | no       |
| 135 | `expense_payments`          | `expense_payment_allocations`  | `expense_payment_id`           | yes      |
| 136 | `expenses`                  | `expense_payment_allocations`  | `expense_id`                   | yes      |
| 137 | `locations`                 | `workers`                      | `location_id`                  | no       |
| 138 | `workers`                   | `worker_advance_entries`       | `worker_id`                    | yes      |
| 139 | `cash_accounts`             | `worker_advance_entries`       | `cash_account_id`              | no       |
| 140 | `expenses`                  | `worker_advance_entries`       | `expense_id`                   | no       |
| 141 | `worker_advance_entries`    | `worker_advance_entries`       | `replaces_id`                  | no       |
| 142 | `locations`                 | `cash_accounts`                | `location_id`                  | yes      |
| 143 | `locations`                 | `money_transfers`              | `location_id`                  | yes      |
| 144 | `cash_accounts`             | `money_transfers`              | `from_account_id`              | yes      |
| 145 | `cash_accounts`             | `money_transfers`              | `to_account_id`                | yes      |
| 146 | `money_transfers`           | `money_transfers`              | `replaces_id`                  | no       |
| 147 | `cash_accounts`             | `money_entries`                | `cash_account_id`              | no       |
| 148 | `loans`                     | `money_entries`                | `loan_id`                      | no       |
| 149 | `pin_approvals`             | `money_entries`                | `approval_id`                  | no       |
| 150 | `money_entries`             | `money_entries`                | `replaces_id`                  | no       |
| 151 | `cash_accounts`             | `cash_transactions`            | `cash_account_id`              | yes      |
| 152 | `customer_payments`         | `cash_transactions`            | `customer_payment_id`          | no       |
| 153 | `customer_refunds`          | `cash_transactions`            | `customer_refund_id`           | no       |
| 154 | `supplier_payments`         | `cash_transactions`            | `supplier_payment_id`          | no       |
| 155 | `supplier_refunds`          | `cash_transactions`            | `supplier_refund_id`           | no       |
| 156 | `expense_payments`          | `cash_transactions`            | `expense_payment_id`           | no       |
| 157 | `worker_advance_entries`    | `cash_transactions`            | `worker_advance_entry_id`      | no       |
| 158 | `money_transfers`           | `cash_transactions`            | `money_transfer_id`            | no       |
| 159 | `money_entries`             | `cash_transactions`            | `money_entry_id`               | no       |
| 160 | `cash_transactions`         | `cash_transactions`            | `reverses_transaction_id`      | no       |
| 161 | `locations`                 | `assets`                       | `location_id`                  | yes      |
| 162 | `purchase_items`            | `assets`                       | `purchase_item_id`             | no       |
