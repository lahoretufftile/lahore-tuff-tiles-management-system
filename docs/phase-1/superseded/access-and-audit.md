# User access, audit and reversal design

> **SUPERSEDED on 24 December 2026. Kept for history only; not an active design.** The current draft is in the parent folder.

**PROPOSAL — not implemented.**

## User access and permission enforcement

### Why this is enforced in the API

D1 (SQLite) has **no row-level security** and no per-user database logins. The Worker connects with one
binding, so the database cannot know _who_ is asking. The API is therefore the only gate for "who may see
or do what". The database still enforces everything that does **not** depend on the user (see the last
table in this section) as defence in depth.

### The access context

Every request builds one immutable `AccessContext` from the session, before any query runs:

| Field                 | Source                                                                                                                                                                   |
| --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `userId`, `sessionId` | `sessions` (looked up by SHA-256 of the cookie token; rejected if expired or revoked)                                                                                    |
| `role`, `accessScope` | `users` (and `roles`). Admin = `all_locations`.                                                                                                                          |
| `locationIds`         | Active `user_locations` rows (`revoked_at IS NULL`) for `assigned_locations` users; "all" for Admin. Locations that are not `operational` are excluded from write scope. |
| `permissions`         | Effective permission set (below)                                                                                                                                         |
| `requestId`           | Generated; copied into every audit row                                                                                                                                   |

A deactivated user, a revoked session or a user with no active assignment (Operator) gets no context.

### Effective permissions

1. Start with the keys of the user's role (`role_permissions`).
2. Apply `user_permission_overrides`: a `grant` adds a key, a `deny` removes it. An override with a
   `location_id` applies only at that location; without one it applies everywhere the user works.
3. `deny` always wins over `grant`.
4. For a location-scoped permission (`permissions.is_location_scoped = 1`) the user must **also** have an
   active assignment to the document's `location_id` (Admin: always).

### Data visibility rules

| Data                                                                          | Admin         | Operator                                                                                                                                                 |
| ----------------------------------------------------------------------------- | ------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Customers, suppliers, products, raw materials, units, prices (shared catalog) | all           | read all; create/edit only with the matching permission                                                                                                  |
| **Customer total outstanding balance (all locations)**                        | yes           | **yes** — confirmed rule (permission `customers.view_total_balance`, granted by default)                                                                 |
| Customer **invoices, payments, returns, statements**                          | all locations | **only rows whose `location_id` is one of the user's assigned locations** (for payments: the _receiving_ location; for invoices: the _selling_ location) |
| Stock, cash, expenses, production, purchases, transfers                       | all           | assigned locations only. A transfer is visible if either its source or its destination is assigned.                                                      |
| Combined (all-location) reports                                               | yes           | no (`reports.view_combined`)                                                                                                                             |
| Users, roles, permissions, locations, settings                                | yes           | no                                                                                                                                                       |
| Audit log, data export                                                        | yes           | no (`audit.view`, `data.export`)                                                                                                                         |

**Cross-location payment visibility.** The Operator who receives a payment sees that payment (their
location) and the amount applied, but not the other location's invoice lines. The Operator at the
invoice's location sees the invoice and the fact that it was paid by a payment received elsewhere
(payment number, receiving location name, date, amount) — enough to reconcile, nothing more.

### Enforcement points (each needs automated tests)

| #    | Point                     | Rule                                                                                                                                                                                                                                              |
| ---- | ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| E-1  | Authentication            | Every `/api/*` route except health and login requires a valid session. Failed logins are rate-limited per username and audited.                                                                                                                   |
| E-2  | Permission check          | Each route declares its required permission key; a missing key is `403` before any query.                                                                                                                                                         |
| E-3  | Location check on write   | The `location_id` in the request must be in `ctx.locationIds` (unless Admin). The API never trusts a location in the body for scope decisions without this check.                                                                                 |
| E-4  | Location filter on list   | Repository functions for location-owned tables **require** the context and always add `location_id IN (:assigned)` for non-Admins. There is no unscoped list function reachable from an Operator route.                                           |
| E-5  | Row check on read-by-id   | Fetching a document by id loads it and verifies `location_id` against the context; otherwise respond `404` (not `403`, so existence is not revealed).                                                                                             |
| E-6  | Aggregates                | The customer-balance function returns **only numbers** (total outstanding, credit, available limit) computed over all locations. It never returns invoice rows. Operators are routed to this function; detail endpoints are separate and scoped.  |
| E-7  | Search and autocomplete   | Customer search returns shared customer fields plus the total balance only. Invoice search is scoped like E-4.                                                                                                                                    |
| E-8  | Allocation                | Server-side FIFO may settle invoices at locations the Operator cannot see, but the response shows totals only (rule A-6). Manual allocation is restricted to assigned locations.                                                                  |
| E-9  | Reports and exports       | Reports take the context; any report touching more than the assigned locations needs `reports.view_combined`. Exports need `data.export` (Admin).                                                                                                 |
| E-10 | Self-protection           | Users cannot raise their own permissions, change their own role, assign themselves locations, or deactivate themselves. The last active Admin cannot be deactivated or demoted (trigger).                                                         |
| E-11 | Authorization test matrix | A generated test matrix runs in CI: every route × {Admin, Operator at Location A, Operator at Location B, deactivated user, no session} × {own location, other location}, asserting allow/deny. A new route without a matrix row fails the build. |

### Defence in depth — enforced by the database regardless of who calls

| Rule                                                                                                                              | Mechanism                                                                                                                                            |
| --------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| Transactions only at an `operational` location with the capability                                                                | `BEFORE INSERT` triggers on document tables                                                                                                          |
| A payment can only use a cash account of its own location                                                                         | composite foreign key `(cash_account_id, location_id)`                                                                                               |
| Posted records cannot be deleted or edited                                                                                        | `BEFORE UPDATE/DELETE` triggers                                                                                                                      |
| At least one active Admin                                                                                                         | trigger on `users`                                                                                                                                   |
| Stock cannot go negative; invoices/payments cannot be over-settled                                                                | `CHECK` constraints (class A)                                                                                                                        |
| Counters (`paid`, `credited`, `unallocated`, returned quantities) are designed not to be forgeable (SQLite-tested, D1 unverified) | `BEFORE INSERT/UPDATE` triggers requiring equality with the source-row sums (class A)                                                                |
| Stock cannot be created or changed outside the ledger                                                                             | triggers on `stock_balances` and `stock_movements` (class A)                                                                                         |
| A walk-in payment can only settle its own sale                                                                                    | `walk_in_sale_id`, `CHECK`, partial unique index and triggers (class A)                                                                              |
| Credit limit, walk-in sale paid, totals, line presence, return totals, production materials                                       | **seal triggers: class A, enforced by the database on every write path** (the Worker must still call the seal; omitting it leaves an inert document) |
| An item can only appear in the right kind of document                                                                             | foreign keys to the typed subtype (`products` / `raw_materials`)                                                                                     |

### Sessions and credentials

- Session tokens are random, sent in an `HttpOnly`, `Secure`, `SameSite=Strict` cookie, and stored only
  as a SHA-256 hash. Sessions expire, are revoked on logout, password change, role change and
  deactivation.
- Passwords are stored as slow salted hashes with a recorded algorithm name so the cost can be raised later.
  **Risk to verify before building login:** Workers have a small CPU-time budget per request on the free
  plan, and strong password hashing is CPU-heavy. Whether a safe hash fits the free plan, or login needs a
  different approach (for example Cloudflare Access, or a paid plan), must be tested in the auth phase.
  This is flagged in [migration-plan-and-risks.md](migration-plan-and-risks.md) and in the owner questions.
- No secrets, tokens or credentials are committed. `.dev.vars` and `.env` stay git-ignored.

### Proposed permission keys

Existing Phase 0 keys stay. **New** keys (to be added to `packages/shared` in the implementation phase) are
marked ★. "Default" is the proposed Operator default; the Admin can change it.

| Key                                                | Default Operator  | Meaning                                                           |
| -------------------------------------------------- | :---------------: | ----------------------------------------------------------------- |
| `sales.create`                                     |        ✅         | Post sales at assigned locations                                  |
| `sales.credit`                                     | ✅ (within limit) | Sell on credit                                                    |
| `sales.discount`                                   |        ❌         | Give discounts (up to the user's `max_discount_bps`)              |
| `sales.void`                                       |        ❌         | Void a sale                                                       |
| `customers.create`                                 |        ✅         |                                                                   |
| `customers.view_total_balance`                     |  ✅ (confirmed)   | See a customer's balance across **all** locations (numbers only)  |
| `customer_payments.record`                         |        ✅         | Receive money (cross-location allocation allowed)                 |
| `payments.allocate_manual` ★                       |        ❌         | Choose which invoices a payment settles (assigned locations only) |
| `customer_payments.void` ★                         |        ❌         |                                                                   |
| `sale_returns.record` ★                            |        ❌         | Post a sale return                                                |
| `purchases.record`                                 |        ✅         |                                                                   |
| `purchases.void` ★                                 |        ❌         |                                                                   |
| `supplier_payments.record`                         |        ❌         |                                                                   |
| `supplier_payments.void` ★                         |        ❌         |                                                                   |
| `production.record`                                |        ✅         |                                                                   |
| `production.void` ★                                |        ❌         |                                                                   |
| `transfers.request`                                |        ✅         | Request a transfer                                                |
| `transfers.dispatch` ★                             |        ✅         | Dispatch from an assigned **source** location                     |
| `transfers.receive` ★                              |        ✅         | Confirm receipt at an assigned **destination** location           |
| `transfers.cancel` ★                               |        ❌         | Cancel a transfer in transit (Admin)                              |
| `stock.adjust`                                     |        ❌         | Opening stock, counts, write-offs                                 |
| `expenses.record`                                  |        ✅         |                                                                   |
| `expenses.void` ★                                  |        ❌         |                                                                   |
| `cash.adjust` ★                                    |        ❌         | Opening cash and manual cash adjustments                          |
| `reports.view_location`                            |        ✅         |                                                                   |
| `reports.view_combined`                            |        ❌         |                                                                   |
| `users.manage`, `roles.manage`, `locations.manage` |        ❌         |                                                                   |
| `audit.view`, `data.export`                        |        ❌         |                                                                   |

## Audit and reversal design

### Principles

1. **Every state change is recorded** in `audit_log` in the **same atomic batch** as the change. A change
   without its audit row cannot commit, and an audit row without its change cannot exist.
2. **Posted business records are never edited or deleted.** Corrections are voids and reversals.
3. **Reasons are mandatory** for voids, reversals, adjustments and manual cash entries (minimum 5
   characters; enforced by `CHECK`/trigger).
4. **History is complete**: who, what, when, where (location), why, and before/after values.

### What is audited

| Area            | Actions (examples)                                                                                                                                          |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Authentication  | `auth.login`, `auth.login_failed`, `auth.logout`, `auth.password_change`, `auth.session_revoked`                                                            |
| Administration  | `user.create`, `user.deactivate`, `user.role_change`, `user.permission_change`, `user.location_assign`, `location.update`, `setting.change`, `price.change` |
| Documents       | `<doc>.post` and `<doc>.void` for sale, sale_return, customer_payment, purchase, supplier_payment, production_batch, expense, stock_adjustment              |
| Allocations     | `allocation.create`, `allocation.reverse`                                                                                                                   |
| Transfers       | `transfer.request`, `transfer.dispatch`, `transfer.receive`, `transfer.cancel`, `transfer.discrepancy`                                                      |
| Master data     | create/update/deactivate of customers, suppliers, items, recipes, categories (before/after JSON)                                                            |
| Sensitive reads | Admin exports and viewing of the audit log itself                                                                                                           |

`before_json` / `after_json` never contain password hashes or session tokens.

### Immutability matrix (enforced by triggers)

| Table kind                                                                                                                                               | After insert, the only permitted changes                                                                                                                                                                                                                                                     |
| -------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `audit_log`, `stock_movements`, `cash_transactions`, `product_prices`                                                                                    | **None.** `UPDATE` and `DELETE` are rejected.                                                                                                                                                                                                                                                |
| Posted documents (`sales`, `purchases`, `customer_payments`, `supplier_payments`, `sale_returns`, `production_batches`, `expenses`, `stock_adjustments`) | One-way `status: posted → void` setting `voided_at`, `voided_by`, `void_reason`; plus the named trigger-maintained counters (`paid_paisa`, `credited_paisa`, `unallocated_paisa`), **each of which may only take the value derived from its source rows** (tables.md §1). `DELETE` rejected. |
| Document lines (`*_items`, `production_material_usage`)                                                                                                  | Only `sale_items.returned_base_qty_milli` (trigger-maintained). Everything else rejected.                                                                                                                                                                                                    |
| `payment_allocations`, `supplier_payment_allocations`                                                                                                    | One-way `status: active → reversed` with who/when/why.                                                                                                                                                                                                                                       |
| `stock_transfers`, `stock_transfer_items`                                                                                                                | Forward-only workflow transitions and the step fields they set; `DELETE` rejected.                                                                                                                                                                                                           |
| `stock_balances`                                                                                                                                         | **Nothing directly.** `INSERT`/`UPDATE` accepted only when the row equals the ledger sum and names the latest movement of its key; `DELETE` always rejected (tables.md §11.2).                                                                                                               |
| Reference/master data (`customers`, `items`, `units`, ...)                                                                                               | Editable with audit; **deactivated, never deleted**; `DELETE` rejected.                                                                                                                                                                                                                      |

### Void and reversal workflow

1. The user needs the `*.void` permission for that document type (default Admin only) and, for
   location-scoped documents, access to the document's location.
2. The Worker runs **one batch**. The dependency rules below are enforced **by triggers on the
   `status` change inside that batch**, not by a Worker check beforehand (a check beforehand is a race).
   Ordering is: reverse each active allocation with an explicit statement (the void is **refused** while any
   is active; it does not reverse them itself), then set `status = 'void'` (a state-machine trigger refuses it
   unless the document is `posted`, or `unsealed` for an abandoned document) with
   `voided_at`, `voided_by`, `void_reason`. Triggers insert **reversal rows** (negative of the original)
   for every stock movement and cash transaction with `reverses_*_id`, and refuse the void if a
   dependency rule fails (the whole batch rolls back). The batch ends with the `audit_log` row with
   before/after. The Worker may pre-check the same rules only to produce a friendlier message.
3. Counters move back through the same triggers. Balances and reports exclude `void` documents but
   still show them in history (greyed, with the reason).
4. The document **keeps its number**; numbers are never reused.
5. To correct a mistake: void, then post a new document whose `replaces_id` points to the voided one.

| Void of …        | Refused while …                                                                                          | Also happens                                                                                                       |
| ---------------- | -------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| Sale             | it has an active return                                                                                  | Allocations reversed (money becomes customer credit, not refunded); stock restored; credit-limit headroom restored |
| Customer payment | none (allocations are reversed first)                                                                    | Cash reversal row at the receiving location; invoices become outstanding again                                     |
| Sale return      | its on-account credit has been allocated; or restocked goods were already sold (stock would go negative) | Reverses restock movement, cash refund, credit row, and returned-quantity counters                                 |
| Purchase         | it has active supplier-payment allocations; or its stock was already used (stock would go negative)      | Reverses receipt movements                                                                                         |
| Supplier payment | none (allocations reversed first)                                                                        | Cash reversal row                                                                                                  |
| Production batch | its output was already sold/transferred (stock would go negative)                                        | Reverses consume, wastage and output movements                                                                     |
| Expense          | none                                                                                                     | Cash reversal row                                                                                                  |
| Stock adjustment | reversing would make stock negative                                                                      | Reverses its movements                                                                                             |
| Stock transfer   | not voidable. Cancel in transit (Admin) or correct with a reverse transfer / adjustment.                 | See [workflows.md §6](workflows.md#6-stock-dispatch-and-receiving-workflow)                                        |

A time window (for example "only within 7 days unless Admin") is a setting, not a schema feature.

### Preventing duplicate financial transactions

| Threat                                     | Defence                                                                                                           |
| ------------------------------------------ | ----------------------------------------------------------------------------------------------------------------- |
| Double-click / network retry / page reload | `idempotency_key` `UNIQUE` on every posting table; the retry returns the original document                        |
| Two documents with one number              | `doc_no UNIQUE`, number allocated inside the batch                                                                |
| One payment posting two cash rows          | partial unique indexes on `cash_transactions` per source document                                                 |
| One line issuing stock twice               | partial unique indexes on `stock_movements (source, movement_type)`                                               |
| Reversing something twice                  | `UNIQUE (reverses_movement_id)`, `UNIQUE (reverses_transaction_id)`, and the one-way status change                |
| Same supplier invoice entered twice        | partial unique `(supplier_id, supplier_invoice_no)` among posted purchases                                        |
| Over-settling an invoice or payment        | `CHECK` constraints on the counters + serialised D1 writes                                                        |
| Void racing with a new allocation          | void-dependency trigger evaluated inside the same batch, never a Worker pre-check                                 |
| Repeating a state change (0-row `UPDATE`)  | state-machine triggers abort on any other status write, same-status writes included (`bad_state`)                 |
| Audit rows for every posting               | **Not enforced by the database** (class W): the Worker writes `audit_log`; completeness is a reconciliation check |

### Backups and recovery

D1 Time Travel gives point-in-time restore (7 days on the free plan, 30 on paid — verify current terms).
Because history is append-only, a restore never "loses" an audit trail the business still needs; the
implementation phase should also schedule a periodic export to an owner-controlled location. No backup
resources are created in this phase.
