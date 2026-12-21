# Phase 1 — Database design proposal

> **Status: PROPOSAL for owner review. Documentation only.**
> No SQL, no migrations, no D1 database, no Cloudflare resources and no deployment exist. Nothing
> here is implemented until the owner approves it.

This folder is the proposed relational design for Lahore Tuff Tiles, targeting **Cloudflare D1
(SQLite)**. It replaces the early draft in [`../database-draft.md`](../database-draft.md) once approved.

## Reading order

| #   | Document                                                   | Deliverables covered (from the Phase 1 brief)                     |
| --- | ---------------------------------------------------------- | ----------------------------------------------------------------- |
| 1   | This file                                                  | Summary, principles, key decisions                                |
| 2   | [owner-questions.md](owner-questions.md)                   | 15 — decisions only the owner can make                            |
| 3   | [tables.md](tables.md)                                     | 1, 2, 3, 5 — inventory, columns, keys, indexes                    |
| 4   | [er-diagram.md](er-diagram.md)                             | 4 — relationships and cardinality (Mermaid)                       |
| 5   | [workflows.md](workflows.md)                               | 6, 7, 8, 9, 10 — movement, production, sales, payments, transfers |
| 6   | [access-and-audit.md](access-and-audit.md)                 | 11, 12 — permissions enforcement, audit, reversal                 |
| 7   | [migration-plan-and-risks.md](migration-plan-and-risks.md) | 13, 14 — migration order, integrity/security risks                |

## Business structure (locations are DATA)

All four locations are supported from day one. They are rows in `locations`, never constants in code.
Proposed seed data (to be created in a later phase, names to be confirmed by the owner):

| Code | Name                                | `location_type` | Initial `status` |
| ---- | ----------------------------------- | --------------- | ---------------- |
| MU1  | Manufacturing Unit 1 — Jalebi Chowk | factory         | **operational**  |
| MU2  | Manufacturing Unit 2                | factory         | planned          |
| MU3  | Manufacturing Unit 3                | factory         | planned          |
| HO   | Head Office                         | office          | planned          |

- No outlet exists and none is assumed. The `outlet` and `warehouse` types stay available for the future.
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

**45 tables**: 44 business/security tables and 1 technical helper (`batch_guard`). Groups: Foundation
and security (12), Shared catalog (9), Cash accounts (1), Purchasing (4), Production (4), Sales (6),
Inventory documents (4), Expenses (2), Ledgers (3).

## Key proposed decisions (owner can accept or change)

| ID   | Decision                                                                                                      | Why                                                                                      |
| ---- | ------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| D-1  | A shared `items` supertype with `products` and `raw_materials` as typed subtypes                              | One stock ledger, one unit system, real foreign keys instead of "either/or" columns      |
| D-2  | Quantities stored as integer **milli-units** of the item's base unit                                          | Exact decimals (1.5 bags, 0.25 tonne) without floating point                             |
| D-3  | `stock_balances` is updated **only by a trigger** on `stock_movements`, with `CHECK (quantity_milli >= 0)`    | Concurrent sales cannot oversell; a balance cannot drift from the ledger                 |
| D-4  | Customer payments and invoice allocations are **separate tables**                                             | A payment at one location can settle invoices from other locations (confirmed rule)      |
| D-5  | Customer balance is **derived**, not stored: open invoices minus unallocated payments                         | No second source of truth that can drift                                                 |
| D-6  | Default payment allocation is **oldest invoice first (FIFO), computed inside the database batch**             | Operators may see only the total balance across locations, not other locations' invoices |
| D-7  | Sale returns that exceed the invoice's outstanding become a `return_credit` row in `customer_payments`        | Reuses one credit mechanism; no extra tables                                             |
| D-8  | Stock transfers use an `in_transit` stock bucket and dispatch/receive steps with recorded shortage and damage | Matches the confirmed dispatch-and-receive workflow; ledger always balances              |
| D-9  | Document numbers are allocated **inside** the posting batch, so a failed post leaves no gap                   | Gap-free invoice numbering                                                               |
| D-10 | A walk-in sale is a sale with `customer_id = NULL` and must be paid in full at posting                        | Confirmed rule; no fake customer records                                                 |
| D-11 | Opening balances are ordinary documents (`opening_balance` types), not special-case data                      | Audited, reversible, reportable                                                          |
| D-12 | A nullable `unit_cost_paisa` is reserved on stock movements                                                   | Costing can be added later without rebuilding the ledger (SQLite `ALTER` is limited)     |

## Superseded Phase 0 statements

Phase 0 (merged) is **not modified** by this proposal. When the proposal is approved, these Phase 0
statements need a small follow-up edit:

| Phase 0 file                                                          | Now out of date                                                                                                                |
| --------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `docs/architecture.md`, `docs/decisions.md`, `docs/database-draft.md` | "One Factory and one Outlet" — the real structure is three manufacturing units and a Head Office, with no outlet               |
| `docs/open-questions.md`                                              | Questions 1–3 are answered by the owner's confirmed rules (see [owner-questions.md](owner-questions.md))                       |
| `docs/permissions.md`                                                 | Operators can see a customer's total balance across locations; transfers need separate dispatch/receive permissions            |
| `docs/database-draft.md`                                              | Table list is replaced by [tables.md](tables.md) (adds `items`, `payment_allocations` detail, `batch_guard`, etc.)             |
| `packages/shared`                                                     | New permission keys proposed in [access-and-audit.md](access-and-audit.md#proposed-permission-keys) (code change, later phase) |
