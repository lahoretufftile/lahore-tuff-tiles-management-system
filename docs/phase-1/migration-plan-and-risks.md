# Suggested migration order, test strategy, risks and limitations

**PROPOSAL — not implemented.** No migration files exist. The names below are a plan only.

## 1. Suggested migration order

D1 migrations are numbered, forward-only SQL files (the Phase 0 `migrations/` folder is reserved for
them). Foreign keys can only point at tables that already exist, so ledgers that reference every document
come last. Cross-table triggers also wait until all tables exist.

| #    | Proposed file         | Contents                                                                                                                                                                                                                                                                  | Depends on |
| ---- | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------- |
| 0001 | `foundation`          | `locations`, `roles`, `permissions`, `role_permissions`, `users`, `user_locations`, `user_permission_overrides`, `sessions`, `business_settings`, `document_sequences`, `audit_log`, `batch_guard`; audit immutability trigger; last-admin trigger; `batch_guard` trigger | —          |
| 0002 | `catalog`             | `units`, `product_categories`, `items`, `products`, `raw_materials`, `item_unit_conversions`, `product_prices`, `customers`, `suppliers`                                                                                                                                  | 0001       |
| 0003 | `cash_accounts`       | `cash_accounts` (with the `UNIQUE (id, location_id)` needed by later composite keys)                                                                                                                                                                                      | 0001       |
| 0004 | `purchasing`          | `purchases`, `purchase_items`, `supplier_payments`, `supplier_payment_allocations`                                                                                                                                                                                        | 0002, 0003 |
| 0005 | `production`          | `recipes`, `recipe_items`, `production_batches`, `production_material_usage`                                                                                                                                                                                              | 0002       |
| 0006 | `sales`               | `sales`, `sale_items`, `sale_returns`, `sale_return_items`, `customer_payments`, `payment_allocations`                                                                                                                                                                    | 0002, 0003 |
| 0007 | `inventory_documents` | `stock_adjustments`, `stock_adjustment_items`, `stock_transfers`, `stock_transfer_items`                                                                                                                                                                                  | 0002       |
| 0008 | `expenses`            | `expense_categories`, `expenses`                                                                                                                                                                                                                                          | 0003       |
| 0009 | `ledgers`             | `stock_movements`, `stock_balances`, `cash_transactions` with their unique indexes                                                                                                                                                                                        | 0004–0008  |
| 0010 | `integrity_triggers`  | Balance-maintenance trigger; counter triggers (`paid_paisa`, `credited_paisa`, `unallocated_paisa`, `returned_base_qty_milli`); immutability and void-transition triggers; location-operational triggers; transfer state machine; recipe freeze                           | 0001–0009  |
| 0011 | `seed_reference_data` | Units, permission keys (from `packages/shared`), roles, role-permission defaults, document sequence rows. **No users, no passwords, no location data in a migration.**                                                                                                    | 0010       |

**Not in any migration:** the four location rows and the first Admin user. They are created by a one-time,
owner-run bootstrap step in a later phase, with the Admin password supplied by the owner directly and
never written to the repository.

### Rules for writing the migrations

- Review every `CHECK`, `FOREIGN KEY` and trigger **before 0001 is ever applied to a real database**:
  SQLite cannot add or drop these on an existing table without rebuilding it.
- Never put `BEGIN`/`COMMIT` in a migration file (D1 wraps migrations itself). Community reports note that
  trigger bodies should use uppercase `BEGIN … END`; confirm during implementation.
- Keep fast-changing business choices in data (settings, lookup tables, permission rows), not in `CHECK`
  lists, so they change without a table rebuild. The `CHECK` lists in this design are limited to genuine
  state machines and structural types.
- One migration = one reviewable concern; each is applied to a fresh database **and** to the previous
  migration's result in CI.

## 2. Test strategy (planned; no tests are written in this phase)

Everything runs locally in the cloud session using a Workers-compatible D1 emulator
(for example Vitest with `@cloudflare/vitest-pool-workers` / Miniflare). **No Cloudflare account, no D1
resource and no cost are needed.** (This would add a dev dependency in the implementation phase; none is
added now.)

| Test family            | What it proves                                                                                                                                                                     |
| ---------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Migration tests        | All migrations apply cleanly in order; schema snapshot matches expectations                                                                                                        |
| Constraint tests       | Every `CHECK`, `UNIQUE`, foreign key and trigger has a test that tries to violate it                                                                                               |
| Concurrency tests      | Parallel postings of the last unit of stock, the same idempotency key, the same payment allocation, and two simultaneous credit sales: exactly the right ones succeed              |
| Ledger invariant tests | After randomised sequences of documents and voids: `SUM(movements) = balances`; cash balance = sum of rows; counters = recomputed from allocations; transit buckets return to zero |
| Cross-location tests   | A payment at HO settling an MU1 invoice; reports by selling vs receiving location; Operator visibility                                                                             |
| Authorization matrix   | Role × route × location, including a **fifth location** to prove nothing assumes two or four                                                                                       |
| Rounding tests         | Shared integer functions and the database `CHECK`s agree on a fixed vector of tricky quantities and prices                                                                         |

## 3. Data integrity and security risks

Severity is for this business if the risk is left unmitigated.

| #    | Risk                                                                                                                                          | Severity | Mitigation in this design / next step                                                                                                                                                                                                      |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| K-1  | **No row-level security in D1.** A single missing location filter leaks another location's data.                                              | High     | Central `AccessContext`; repositories that cannot be called without it; 404 on foreign rows; authorization test matrix that fails the build for an untested route (access-and-audit E-1…E-11).                                             |
| K-2  | **Lost updates / overselling** if code reads, computes in JavaScript, then writes.                                                            | High     | No read-modify-write: decisions are in SQL; `CHECK (balance >= 0)`; guards; D1 serialised writes; concurrency tests.                                                                                                                       |
| K-3  | **Duplicate postings** from double-clicks, retries, flaky mobile connections.                                                                 | High     | Idempotency keys, unique source indexes, `doc_no UNIQUE`, number allocated inside the batch.                                                                                                                                               |
| K-4  | **Counter drift** (`paid_paisa`, `unallocated_paisa`, `returned_base_qty_milli`) from a trigger bug or manual SQL.                            | Medium   | `CHECK` bounds, triggers only (never app code), nightly reconciliation report recomputing from allocations/movements, invariant tests.                                                                                                     |
| K-5  | **Trigger complexity / D1 quirks.** Many triggers are hard to reason about.                                                                   | Medium   | Few, small, single-purpose triggers; each tested; a written trigger catalogue; prototype on the emulator **before** committing to the schema.                                                                                              |
| K-6  | **Constraints are hard to change later** (limited `ALTER`).                                                                                   | Medium   | This design review; owner answers to the schema-affecting questions first; documented table-rebuild procedure.                                                                                                                             |
| K-7  | **Cross-location money is not reconciled between locations.** Cash lands at HO for an MU1 invoice; no record of handing it over.              | Medium   | Cross-location collections report now; owner decision on formal inter-location settlement documents (Q-6).                                                                                                                                 |
| K-8  | **Free-plan limits:** 50 queries per Worker invocation, 100 bound parameters, 500 MB database, daily row-read/write quotas, small CPU budget. | Medium   | Constant-size batches with `json_each`; estimate daily row writes (each posting writes document, lines, movements, balances, audit and index rows) against the current free quotas before go-live; paid plan only if the owner accepts it. |
| K-9  | **Password hashing vs Worker CPU budget** on the free plan.                                                                                   | Medium   | Prototype early in the auth phase; record `password_algo`; options: tuned hash, alternative sign-in, or paid plan — owner decision (Q-33, Q-37).                                                                                           |
| K-10 | **No offline mode.** Every sale needs the internet; factories may have unreliable connectivity or power.                                      | Medium   | Idempotent retries make reconnects safe; offline sync is explicitly out of scope; owner to confirm acceptable (Q-35).                                                                                                                      |
| K-11 | **Rounding and quantity precision** differing between screens, PDFs and reports.                                                              | Medium   | Integers only; one shared calculation module; exact `CHECK` equalities on lines; fixed test vectors. Three-decimal quantities (milli-units) — confirm sufficient (Q-14).                                                                   |
| K-12 | **Time zone / business-date mistakes** (UTC timestamps vs Pakistan dates; late-night sales).                                                  | Medium   | Timestamps in UTC; separate business-date columns in `Asia/Karachi`; one `now` per batch; fiscal year setting.                                                                                                                             |
| K-13 | **Insider misuse** (an Operator voids, discounts or edits to hide cash).                                                                      | Medium   | Voids, adjustments and discounts are Admin-by-default; mandatory reasons; immutable audit; exception reports (voids, discounts, discrepancies, manual cash) for the Admin.                                                                 |
| K-14 | **Opening-balance errors** at cut-over corrupt every later number.                                                                            | Medium   | Opening balances are documents; one cut-over date; dry run; reconciliation sign-off before go-live.                                                                                                                                        |
| K-15 | **Backup and restore.** Free-plan Time Travel is short (7 days) and a restore is all-or-nothing.                                              | Medium   | Scheduled export to an owner-controlled place; a restore drill; no backup resources are created now.                                                                                                                                       |
| K-16 | **Credential leakage** (password hashes, tokens in logs or audit JSON, secrets in git).                                                       | High     | Token stored only as a hash; audit JSON excludes secrets; `.dev.vars`/`.env` ignored; CI secret scanning (later); no secrets in the repository.                                                                                            |
| K-17 | **Assuming a fixed number of locations** creeping back into code or reports.                                                                  | Medium   | Locations are rows with capability flags; tests run with five locations.                                                                                                                                                                   |
| K-18 | **Personal data** (customer names, phones, addresses) held for many people.                                                                   | Low–Med  | Collect the minimum (no national ID numbers); location-scoped visibility; Admin-only export.                                                                                                                                               |
| K-19 | **Single database, single writer.** One outage affects all locations; heavy reports could slow postings.                                      | Low      | Volume is small; reports use indexed queries and the derived views; revisit if usage grows.                                                                                                                                                |
| K-20 | **Unit-conversion changes** after documents exist.                                                                                            | Low      | Documents snapshot entered unit and factor; an item's base unit is immutable once it has movements.                                                                                                                                        |

## 4. Limitations of this proposal

- It is a **paper design**. No SQL has been run, so the constraints, triggers and window-function
  sketches have not been executed. Prototyping on a local emulator is the first task of the
  implementation phase, and some details may change.
- D1 limits and prices change over time; the figures here come from Cloudflare's published documentation
  at the time of writing and must be re-checked.
- Out of scope, as previously agreed: double-entry accounting, payroll/HR, tax filing, FBR integration and
  offline synchronisation. Costing and profit reporting are prepared for (`unit_cost_paisa`) but not designed.
- Documents that the brief's list did not name — `stock_adjustments` (+ items) and
  `supplier_payment_allocations` — are proposed additions and need approval.
- Known gaps deliberately left to a later decision: refunds of customer credit on account, purchase
  returns to suppliers, cheque clearing states, inter-location cash settlement, work-in-progress
  production stages, and tax lines on invoices. See [owner-questions.md](owner-questions.md).
