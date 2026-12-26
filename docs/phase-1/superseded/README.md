# Phase 1 — Database design proposal

> **SUPERSEDED on 24 December 2026. Kept for history only; not an active design.** Includes the 23 December edits.

> **Status: PROPOSAL for owner review. Documentation only.**
> No SQL, no migrations, no D1 database, no Cloudflare resources and no deployment exist. Nothing
> here is implemented until the owner approves it.

This folder is the proposed relational design for Lahore Tuff Tiles, targeting **Cloudflare D1
(SQLite)**. It replaces the early draft in [`../database-draft.md`](../../database-draft.md) once approved.

> **Evidence status (read this before any claim below).**
>
> - All prototype results in this folder are **SQLite evidence only** (Python `sqlite3`, SQLite 3.53.1, reduced schemas, a D1-style batch emulated with `BEGIN IMMEDIATE ... COMMIT`). **Nothing has run on Cloudflare D1.**
> - The **complete 45-table design has not been run as one actual schema**, on D1 or on SQLite. The prototypes model only the columns each rule needs.
> - Checklist items **D-1 to D-17 and R-1 in [d1-validation-checklist.md](d1-validation-checklist.md) are all unverified** ("not run"). No SQLite result marks any of them complete.
> - **SQLite concurrency experiments (a file lock, two Python writers) do not establish Cloudflare D1 concurrency behaviour.**
> - Wherever a document says a rule "cannot", "never" or "is impossible" to break, read it as "the design enforces it, as demonstrated in SQLite prototypes; D1 validation pending".
> - **D1 compatibility remains a mandatory validation gate before any migration is written.**

## Reading order

| #   | Document                                                    | Deliverables covered (from the Phase 1 brief)                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| --- | ----------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | This file                                                   | Summary, principles, key decisions                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| 2   | [owner-questions.md](../owner-questions.md)                 | 15 — decisions only the owner can make                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 3   | [tables.md](tables.md)                                      | 1, 2, 3, 5 — inventory, columns, keys, indexes                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| 4   | [er-diagram.md](er-diagram.md)                              | 4 — relationships and cardinality (Mermaid)                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| 5   | [workflows.md](workflows.md)                                | 6, 7, 8, 9, 10 — movement, production, sales, payments, transfers                                                                                                                                                                                                                                                                                                                                                                                                                           |
| 6   | [access-and-audit.md](access-and-audit.md)                  | 11, 12 — permissions enforcement, audit, reversal                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| 7   | [migration-plan-and-risks.md](migration-plan-and-risks.md)  | 13, 14 — migration order, integrity/security risks                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| 8   | [atomicity-demonstration.md](../atomicity-demonstration.md) | Evidence that failures roll the whole batch back (prototype)                                                                                                                                                                                                                                                                                                                                                                                                                                |
| 9   | [integrity-audit.md](../integrity-audit.md)                 | Financial and inventory integrity audit, ER verification, corrections, audit-completeness queries AC-1 to AC-17 (section 11)                                                                                                                                                                                                                                                                                                                                                                |
| 10  | [rounding-vectors.md](../rounding-vectors.md)               | Rounding rules, test vectors and their results                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| 11  | [d1-validation-checklist.md](d1-validation-checklist.md)    | What must be tested on Cloudflare D1 before any compatibility claim                                                                                                                                                                                                                                                                                                                                                                                                                         |
| 12  | [test-registry.md](../test-registry.md)                     | All 240 asserting prototype results, grouped, and the 22 reconciliation queries with results (SQLite only); plus prototype #4 (66 results, transfer unit snapshot, late insertion, receiving, cancellation) and prototype #5 (92 results, line deletion and combined transfer integrity) and prototype #6 (92 results, zero-row updates, source columns, header deletion); its top table separates look-alike ids (scenario ids, reconciliation queries, checklist items, design decisions) |
| 13  | [owner-decisions.md](../owner-decisions.md)                 | Planning: register of all 48 owner questions with status (32 open, 1 accepted default, 4 changed, 11 partly answered; operating and employee decisions in Part 1B; numbering, purchase and stock-movement decisions in Part 1C), Q-1 first, then Schema, Logic, Later; ND-1 consolidates Q-15 and Q-40; approved decisions kept apart from proposals                                                                                                                                        |
| 14  | [validation-plan.md](validation-plan.md)                    | Planning: controlled technical validation plan: evidence classes (SQLite is never D1), tiers T0-T3, foundation gates D-1, D-15, D-2, D-3, D-5, V-1 full 45-table scratch run, V-2 prototype #7, abort and failure handling (nothing run)                                                                                                                                                                                                                                                    |

## Business structure (locations are DATA)

**The schema does not depend on how many locations exist or what they are called.** Locations are rows in
`locations` (with a `location_type` of `factory`, `outlet`, `office` or `warehouse` and capability flags),
never constants in code. Every example in these documents uses the neutral names **Location A** and
**Location B**.

Which locations exist is an **owner decision, confirmed on 2026-12-23 (Q-1): Candidate B**, recorded verbatim
in [owner-decisions.md](../owner-decisions.md) section 2A. Two candidate seed sets were considered; the table keeps
the evidence for each as history:

| Candidate                                        | Locations                                                                                                                                                                                           | Evidence                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| ------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **A — original scope (not chosen)**              | One Factory and one Outlet/Shop at the start, with later additions possible                                                                                                                         | Phase 0 files merged by the owner in PR #1: `docs/architecture.md` (line 28), `docs/decisions.md` (decision 3), `packages/shared/src/locations.ts` ("one Factory and one Outlet is only the initial setup"). Repository history has no issue, review or comment that changes it.                                                                                                                                                         |
| **B — Phase 1 brief list (chosen by the owner)** | Manufacturing Unit 1 (Jalebi Chowk; "operational" is the original kickoff wording, historical and not a newly confirmed status), Manufacturing Unit 2, Manufacturing Unit 3, Head Office, no outlet | Only one source: the owner's Phase 1 kickoff message in the Claude chat (section "Actual business structure": "All four locations must be supported in the initial database design", "Initially, only Manufacturing Unit 1 — Jalebi Chowk will be operational", "Do not assume an outlet currently exists"). It was **not** written to the repository, and no GitHub issue, comment or review records it. It conflicts with candidate A. |

**Confirmed by the owner (Q-1):** three Manufacturing Units and one Head Office, with these exact names:
Manufacturing Unit 1: Jalebi Chowk; Manufacturing Unit 2: Phatak; Manufacturing Unit 3: Plant; Head Office: Main Head Office.
Everything is managed centrally from Main Head Office, and each location must have separately identifiable stock,
production, cash and transaction records. Not every physical operation is assumed to happen at Head Office.
Under the later owner decisions, all system users have the same general access (one shared login, owner-only
powers and own-records limits to be reconciled), and the manufacturing units have no system access of their own.
Central management therefore does not by itself define per-user or per-location permissions. How the owner's
additional powers and the own-records limits are enforced is **unresolved**, and the earlier confirmed decisions
C-2, C-3 and C-4 (location-scoped visibility) conflict with the newer answers and are **marked for owner
confirmation**, not removed (see [owner-decisions.md](../owner-decisions.md), Part 1B).

**Answered (Q-3, status `changed`):** all sales are recorded by Main Head Office, and manufacturing units may
deliver directly to customers after the sale is recorded.

**Still open:** location addresses were not given and are not invented (the location codes `JC`, `PH`, `PL` and
`HO` were given on 2026-12-23). The remaining capability questions of Q-2 (which location types and capability
flags each location gets), per-user location permissions and each location's `status` (planned or operational)
are not decided here. Nothing in the schema changes: the confirmed list is just four `locations` rows, seeded as
data and never as constants in code.

**Numbering, purchase and stock-movement decisions (2026-12-23, owner-decisions.md Part 1C):** Head Office
physically holds no stock. Document numbers use the format `LOCATION-DOCUMENT TYPE-YEAR-SEQUENCE`, with a
separate sequence per location and document type, a calendar-year restart, the year taken from the document
date, strict gap-free numbering and a daily external numbering record. The approved codes are `INV`, `RCP`, `RET`,
`PRD`, `ADJ`, `COL` and `TRF`; supplier purchases, supplier payments and expenses are **not** numbered. One Head
Office purchase may be allocated to several manufacturing units, and a wrong posted allocation is reversed with a
reason and re-entered. Stock moves between manufacturing units by a linked sale-and-receipt entry pair marked as an
internal movement, which **supersedes** the separate stock-transfer documents and Head Office transfer approval.
These are owner decisions and approved design directions only: the design documents below still describe the earlier
numbering counter and transfer module, and are **not** yet updated (owner-decisions.md, Part 1C, "Design impact").
Nothing is implemented or validated on Cloudflare D1.

- Further locations of any type can be added later as data. The `outlet`, `factory`, `office` and `warehouse` types are all available.
- A location's `status` (`planned` / `operational` / `closed`) and capability flags (`can_hold_stock`,
  `can_produce`, `can_sell`, `can_hold_cash`) are data. The database refuses new transactions at a
  location that is not operational or lacks the capability. Going live with Unit 2 is an `UPDATE` of
  one row, not a code change.
- Adding a fifth location needs no schema or code change.

## Design principles

1. **Ledger first.** Stock and cash are append-only ledgers (`stock_movements`, `cash_transactions`).
   Balances are derived. Stock balances are maintained by a database trigger, not by application code.
2. **Posted documents are immutable.** Corrections are voids or reversals with a reason, never edits or
   deletes. Database triggers block `DELETE` and block `UPDATE` of anything except a one-way
   `posted → void` transition and a few trigger-maintained counters.
3. **One business action = one atomic D1 `batch()`.** D1 has no interactive transactions
   (`BEGIN/COMMIT` are rejected) but a batch commits or rolls back as a unit. Guards and constraints
   turn any violation into an error that rolls the whole action back.
4. **The database enforces what it can** (`CHECK`, `FOREIGN KEY`, `UNIQUE`, triggers). Access control
   by user and location is enforced in the API, because D1 has no row-level security.
5. **Locations are data**, with capability flags. Nothing assumes a number of locations.
6. **Snapshot at posting.** Documents store the item name, price and unit-conversion factor used, so
   later catalog changes never alter history.
7. **Integers only.** Money is integer paisa. Quantities are integer milli-units (1/1000 of the item's
   base unit). Unit factors are rational (numerator/denominator). Discounts are basis points. No floats.

## Scale of the design

**45 tables**: 44 business/security tables and 1 technical helper (`batch_guard`, no longer relied on by any v1 rule). Groups: Foundation
and security (12), Shared catalog (9), Cash accounts (1), Purchasing (4), Production (4), Sales (6),
Inventory documents (4), Expenses (2), Ledgers (3).

## Key proposed decisions (owner can accept or change)

| ID   | Decision                                                                                                                                               | Why                                                                                                                                                                                |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| D-1  | A shared `items` supertype with `products` and `raw_materials` as typed subtypes                                                                       | One stock ledger, one unit system, real foreign keys instead of "either/or" columns                                                                                                |
| D-2  | Quantities stored as integer **milli-units** of the item's base unit                                                                                   | Exact decimals (1.5 bags, 0.25 tonne) without floating point                                                                                                                       |
| D-3  | `stock_balances` is updated **only by a trigger** on `stock_movements`, with `CHECK (quantity_milli >= 0)`                                             | Concurrent sales cannot oversell; a balance cannot drift from the ledger                                                                                                           |
| D-4  | Customer payments and invoice allocations are **separate tables**                                                                                      | A payment at one location can settle invoices from other locations (confirmed rule)                                                                                                |
| D-5  | Customer balance is **derived**, not stored: open invoices minus unallocated payments                                                                  | No second source of truth that can drift                                                                                                                                           |
| D-6  | Default payment allocation is **oldest invoice first (FIFO), computed inside the database batch**                                                      | Operators may see only the total balance across locations, not other locations' invoices                                                                                           |
| D-7  | Sale returns that exceed the invoice's outstanding become a `return_credit` row in `customer_payments`                                                 | Reuses one credit mechanism; no extra tables                                                                                                                                       |
| D-8  | Stock transfers use an `in_transit` stock bucket and dispatch/receive steps with recorded shortage and damage                                          | Matches the confirmed dispatch-and-receive workflow; ledger always balances **Business requirement superseded 2026-12-23 (owner-decisions.md X-62, X-64); design update pending.** |
| D-9  | Document numbers are allocated **inside** the posting batch, so a failed post leaves no gap                                                            | Gap-free invoice numbering **Numbering direction O2 approved in principle and the counter table to be retired (owner-decisions.md DD-1, DD-2); design update pending.**            |
| D-10 | A walk-in sale is a sale with `customer_id = NULL` and must be paid in full at posting                                                                 | Confirmed rule; no fake customer records                                                                                                                                           |
| D-11 | Opening balances are ordinary documents (`opening_balance` types), not special-case data                                                               | Audited, reversible, reportable                                                                                                                                                    |
| D-12 | A nullable `unit_cost_paisa` is reserved on stock movements                                                                                            | Costing can be added later without rebuilding the ledger (SQLite `ALTER` is limited)                                                                                               |
| D-13 | Every trigger-maintained counter is validated against the sum of its source rows (`counter_forged`)                                                    | Counters are designed not to be forgeable independently of allocation and return rows (SQLite-tested, D1 unverified)                                                               |
| D-14 | Stock is refused below zero in v1 (table `CHECK`; SQLite-tested, D1 unverified); there is no `allow_negative_stock` setting                            | A setting cannot override a table `CHECK`; Q-40 if the owner wants otherwise                                                                                                       |
| D-15 | Ledger rows are created by triggers from their source rows (at seal for documents, at status change for transfers)                                     | A missing or different movement is refused by design (class A; SQLite-tested, D1 unverified)                                                                                       |
| D-16 | **Sealed posting:** documents with lines are inserted `unsealed` (inert) and posted by one final `UPDATE`; the seal trigger checks every postcondition | Removes the dependence on the Worker including a guard; a forgotten seal posts and records nothing (the payment taken with a sale is created by the seal)                          |
| D-17 | `stock_movements` has an explicit `seq INTEGER PRIMARY KEY AUTOINCREMENT`; "latest movement" = greatest `seq`                                          | Does not depend on implicit rowids                                                                                                                                                 |
| D-18 | Money rounds half up per line; partial returns use a cumulative-difference rule; line quantity and price are bounded (owner Q-41)                      | Exactness in SQLite and JavaScript; see rounding-vectors.md                                                                                                                        |
| D-19 | Credit limit has two modes: `block` (never overridable) and `warn` (posts only with a recorded reason)                                                 | Defined, testable behaviour; who may override is a Worker permission (Q-44)                                                                                                        |
| D-20 | **Deferred from v1:** purchase returns, supplier credit limits, cash refund of credit on account                                                       | No business decision to include them                                                                                                                                               |

## Superseded Phase 0 statements

Phase 0 (merged) is **not modified** by this proposal. When the proposal is approved, these Phase 0
statements need a small follow-up edit:

| Phase 0 file                                                          | Now out of date                                                                                                                                                                                                                  |
| --------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `docs/architecture.md`, `docs/decisions.md`, `docs/database-draft.md` | "One Factory and one Outlet" — the owner has since confirmed a different structure (Q-1, Candidate B). These Phase 0 files are outside Phase 1 scope and are **not changed here**; any change is a separate, owner-approved step |
| `docs/open-questions.md`                                              | Questions 1–3 are answered by the owner's confirmed rules (see [owner-questions.md](../owner-questions.md))                                                                                                                      |
| `docs/permissions.md`                                                 | Operators can see a customer's total balance across locations; transfers need separate dispatch/receive permissions                                                                                                              |
| `docs/database-draft.md`                                              | Table list is replaced by [tables.md](tables.md) (adds `items`, `payment_allocations` detail, `batch_guard`, etc.)                                                                                                               |
| `packages/shared`                                                     | New permission keys proposed in [access-and-audit.md](access-and-audit.md#proposed-permission-keys) (code change, later phase)                                                                                                   |
