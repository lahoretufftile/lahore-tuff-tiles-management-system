# Database draft

**DRAFT table plan only.** No tables, migrations or database exist yet. This will be refined and
turned into numbered SQL migrations in Phase 1 (Cloudflare D1 / SQLite).

## Conventions

- **Money** is stored as integer **paisa** (never floating point).
- **Ids** are text **ULIDs**.
- Every table has `created_at`, `updated_at`, `created_by` and `updated_by` (user ids).
- **Posted records are never deleted.** They are voided or reversed, with a reason and an audit
  entry.
- Users and locations are deactivated, never deleted.

## `location_id` legend

- **required** — every row belongs to exactly one location
- **optional** — may be tied to a location (or null for company-wide)
- **no** — shared across all locations

## Foundation / security

| Table                     | location_id | Notes                                                               |
| ------------------------- | ----------- | ------------------------------------------------------------------- |
| locations                 | no          | Is the location list itself; `type` factory/outlet/office/warehouse |
| users                     | no          | Role and access scope (`all_locations` / `assigned_locations`)      |
| roles                     | no          | Admin, Operator (data, so more can be added)                        |
| permissions               | no          | Permission keys, e.g. `sales.create`                                |
| role_permissions          | no          | Default permissions per role                                        |
| user_permission_overrides | no          | Per-user grant/deny on top of the role                              |
| user_locations            | required    | Which locations an Operator may work in                             |
| sessions                  | no          | Login sessions                                                      |
| audit_log                 | optional    | Who did what, when; location when applicable                        |
| business_settings         | optional    | Company-wide or per-location settings                               |

## Shared catalog

| Table                    | location_id | Notes                                        |
| ------------------------ | ----------- | -------------------------------------------- |
| products                 | no          | Shared across locations                      |
| raw_materials            | no          | Shared across locations                      |
| units                    | no          |                                              |
| product_unit_conversions | no          | Conversion details preserved on transactions |
| product_prices           | no          | Price history                                |
| customers                | no          | Shared; see open question on balances        |
| suppliers                | no          | Shared                                       |

## Inventory

| Table                | location_id | Notes                                |
| -------------------- | ----------- | ------------------------------------ |
| stock_movements      | required    | Source of truth for stock            |
| stock_balances       | required    | Derived from movements, per location |
| stock_transfers      | required    | From/to locations (both referenced)  |
| stock_transfer_items | no          | Belongs to a transfer                |
| stock_adjustments    | required    | Admin-only by default                |

## Purchases

| Table             | location_id | Notes                  |
| ----------------- | ----------- | ---------------------- |
| purchases         | required    | Receiving location     |
| purchase_items    | no          | Belongs to a purchase  |
| supplier_payments | required    | Cash leaves a location |

## Production

| Table                     | location_id | Notes                     |
| ------------------------- | ----------- | ------------------------- |
| recipes                   | no          | Shared definitions        |
| recipe_items              | no          |                           |
| production_batches        | required    | Where production happened |
| production_material_usage | no          | Belongs to a batch        |

## Sales

| Table               | location_id | Notes                                                            |
| ------------------- | ----------- | ---------------------------------------------------------------- |
| sales               | required    | Selling location                                                 |
| sale_items          | no          | Belongs to a sale                                                |
| sale_returns        | required    |                                                                  |
| sale_return_items   | no          |                                                                  |
| customer_payments   | required    | Cash lands at the receiving location                             |
| payment_allocations | optional    | Links payments to invoices (may cross locations — open question) |

## Money

| Table              | location_id | Notes                           |
| ------------------ | ----------- | ------------------------------- |
| cash_accounts      | required    | Cash/bank accounts per location |
| cash_transactions  | required    |                                 |
| expense_categories | no          |                                 |
| expenses           | required    |                                 |

## Documents

| Table              | location_id | Notes                                             |
| ------------------ | ----------- | ------------------------------------------------- |
| document_sequences | optional    | Invoice/receipt numbering, per location or global |
