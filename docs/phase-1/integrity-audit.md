# Financial and inventory integrity audit (correction pass for PR #2)

**PROPOSAL — documentation only.** This is a review of the proposed schema and workflows in
[tables.md](tables.md), [workflows.md](workflows.md) and [access-and-audit.md](access-and-audit.md). It was
done by reading the specification and by running the throwaway prototype in
[atomicity-demonstration.md](atomicity-demonstration.md). Nothing here was run against the real (not yet
existing) schema or against D1.

## 1. Method

1. List every invariant the business needs for money and stock.
2. For each one, name the mechanism that enforces it **inside the atomic batch** (constraint, trigger,
   precondition or postcondition guard, auto-ledger trigger). A check before the batch is advisory; a check
   after the batch cannot undo anything and does not count.
3. Where no such mechanism existed, record a finding and change the specification.
4. Compare the ER diagrams to the foreign-key catalogue mechanically.

## 2. Findings and corrections

Severity: **High** = could post a wrong or duplicated amount or stock movement; **Medium** = integrity gap
that a bug (not an attacker) could trigger; **Low** = documentation or clarity.

| ID   | Sev    | Area                | Finding in the earlier revision                                                                                                                                                                | Correction (where)                                                                                                                                                          |
| ---- | ------ | ------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| F-1  | High   | Atomicity           | Void dependency rules were described as checked by the API before the batch. That is a race: an allocation could commit in between.                                                            | Dependency rules are triggers on the status change, evaluated inside the batch (access-and-audit.md, void workflow and defence tables).                                     |
| F-2  | High   | Atomicity           | `UPDATE ... WHERE status = <expected>` had no explicit guard; a zero-row update is not an error, so a repeat would still insert ledger rows. Demonstrated as the "naive dispatch" bug (T1/T2). | Mandatory precondition guard before any state change, or a `changes()` guard immediately after (workflows.md §1 and §6; demonstration T3-T6).                               |
| F-3  | Medium | Atomicity           | The design did not say plainly that Worker validation is advisory and that a post-batch affected-row check cannot roll back a commit.                                                          | Stated as the principle of workflows.md §1; the demonstration explains why.                                                                                                 |
| F-4  | High   | Customer payments   | Nothing tied a `cash_transactions` row's amount, account or location to its payment, so a bug could post a wrong or missing cash row.                                                          | Auto-ledger trigger creates the cash row (id = payment id) and consistency triggers check sign, magnitude, account, location (tables.md §8.3, §11.3).                       |
| F-5  | High   | Customer payments   | A walk-in payment (`customer_id` NULL) could be allocated to any walk-in sale, and could leave credit on account.                                                                              | Exactly one allocation, to a walk-in sale whose total equals the payment (guard `walk_in_not_paid_in_full`; tables.md §8.3).                                                |
| F-6  | Medium | Customer payments   | Nothing prevented two return-credit payments for one return.                                                                                                                                   | Partial unique index on `customer_payments (sale_return_id)`; amount must equal `credit_on_account_paisa` (tables.md §8.3).                                                 |
| F-7  | Medium | Customer payments   | Cash rows were not forbidden for `return_credit` payments (no money moves).                                                                                                                    | Consistency trigger: no cash row may reference a `return_credit` payment.                                                                                                   |
| F-8  | High   | Sale returns        | The credit on a return line was not capped, so a return could credit more than the customer paid for the line.                                                                                 | `sale_items.returned_credit_paisa` with `CHECK <= line_total_paisa`, trigger-maintained; guard that line credits sum to `total_credit_paisa` (tables.md §8.2, §8.6).        |
| F-9  | Medium | Invoice totals      | Header discount and line discounts both existed with no rule relating them, so `total` could disagree with the lines.                                                                          | Line-level discounts only in v1; header discount = sum of line discounts; guard `total_mismatch` (tables.md §8.1, §8.2; owner-questions Q-39).                              |
| F-10 | Medium | Invoice outstanding | The outstanding formula was correct but its integrity depended on counters only; opening-balance invoices (no lines) were described as 1:1..* to lines.                                        | Outstanding stays derived (`total - paid - credited`), counters are trigger-maintained under `CHECK`s; opening-balance cardinality corrected to 0..* (tables.md §8.1, §12). |
| F-11 | Medium | Supplier side       | Supplier payments and allocations had the counters but not the same void/dependency, same-supplier, posted-only and cash-row rules as customers.                                               | Same rules stated for suppliers, plus the supplier balance formula (tables.md §6.4).                                                                                        |
| F-12 | High   | Inventory           | A stock movement's location was not required to match its source document's location, so a posting could move stock at the wrong place.                                                        | Consistency trigger: movement location, item and sign match the source document and type; transfers use `from` for dispatch and `to` otherwise (tables.md §11.1).           |
| F-13 | Medium | Inventory           | A sale line could exist without its issue movement if the Worker forgot it.                                                                                                                    | Auto-ledger trigger creates `sale_issue` from the `sale_items` insert (movement id = line id).                                                                              |
| F-14 | Medium | Inventory           | Opening stock could be seeded by writing balances directly.                                                                                                                                    | Balance-write trigger rejects any balance change that is not exactly one ledger row's quantity; opening stock is an `opening_balance` movement (demonstration B1).          |
| F-15 | Medium | Schema              | Text primary keys without `NOT NULL` accept `NULL` in SQLite; a too-short spare-ID pool could post a row with a `NULL` id.                                                                     | Conventions now require `NOT NULL PRIMARY KEY` (tables.md §1; demonstration FIFO case).                                                                                     |
| F-16 | Low    | Schema wording      | "Typed composite foreign key" was written on child tables (sale lines etc.). The typed composite key applies only to the subtype tables.                                                       | Children are plain foreign keys to `products (item_id)` / `raw_materials (item_id)`; subtype tables carry the typed composite key (tables.md §4.3).                         |
| F-17 | Medium | ER diagrams         | Missing relationships, wrong optionality and cardinalities (section 3 below).                                                                                                                  | Diagrams regenerated from a 103-row foreign-key catalogue and checked mechanically (tables.md §12, er-diagram.md).                                                          |
| F-18 | Medium | Locations           | The earlier revision assumed three factories plus a Head Office were approved, without repository evidence.                                                                                    | Documents are now structure-neutral; the evidence is tabulated and the choice recorded as an open question (README, owner-questions Q-1).                                   |
| F-19 | Low    | Honesty             | The documents implied the database could force "this row must also exist" and force batching.                                                                                                  | Limitations stated: such rules need triggers that create the row, or guards, plus reconciliation (workflows.md §1).                                                         |

## 3. ER diagram verification

- The overview diagram has **103 relationships**, exactly the 103 rows of the catalogue (tables.md §12):
  none missing, none invented, identical optionality and cardinality symbols, every one of the 44 related
  tables present (the 45th table, `batch_guard`, has no relationships).
- Each of diagrams 2-5 was checked as a subset: every edge appears in the catalogue with the same symbols,
  and every catalogue edge between two tables of that diagram is drawn.
- Corrections made:

| Was                                                                                 | Now                                                           |
| ----------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| No `customers -> sale_returns`; no `cash_accounts -> sale_returns` (refund account) | Both drawn (the second is a composite key with `location_id`) |
| No `units` relationships                                                            | `units` linked from every `*unit_id` column                   |
| `items` not linked to transfer or adjustment lines                                  | Linked                                                        |
| `products` not linked to `sale_return_items`                                        | Linked                                                        |
| No `replaces_id` self links                                                         | All 8 drawn                                                   |
| `audit_log` not linked to `sessions` or `locations`; actor drawn as mandatory       | Linked; the actor is optional (`                              | o`) because pre-login events have none |
| `locations` not linked to `user_permission_overrides` in the overview               | Linked, optional                                              |
| Transfer from/to locations missing in the inventory diagram                         | Both drawn and labelled                                       |
| Stock movement source links drawn as mandatory (`                                   |                                                               | `)                                     | Optional (` | o`): each is a nullable key, exactly one is non-null |
| `stock_movements -> stock_balances` drawn as one-to-many                            | One-to-zero-or-one, labelled `last_movement_id`               |
| Sales/purchases drawn as 1..* to lines                                              | 0..* (an `opening_balance` document has no lines)             |
| Composite `(cash_account_id, location_id)` keys unlabelled                          | Labelled "composite with location_id"                         |

- Deliberately **not** drawn: the audit-column keys to `users` (`created_by` and the like) and the
  polymorphic `audit_log.entity_id`. They are listed once in the catalogue notes.

## 4. Area-by-area verification

### 4.1 Customer payments and allocations

| Invariant                                                                 | Enforced by (in the batch)                                                                                   |
| ------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| A payment is posted at most once                                          | `UNIQUE (idempotency_key)`; `doc_no UNIQUE`                                                                  |
| A payment's cash row exists, once, with the right amount/account/location | Auto-ledger trigger; partial unique on cash rows per payment; consistency trigger                            |
| `0 <= unallocated <= amount`                                              | `CHECK`; counters moved only by allocation triggers                                                          |
| An allocation joins the same customer and posted documents                | Allocation trigger                                                                                           |
| An invoice is never over-settled, even by two racing payments             | `CHECK (paid + credited <= total)`; second statement fails, batch rolls back (P3)                            |
| A payment cannot be allocated twice to the same invoice                   | Partial unique `(payment, invoice) WHERE active`                                                             |
| Walk-in payment settles exactly its own sale, in full                     | Postcondition guard (S6, S6b)                                                                                |
| Voiding a payment or invoice never leaves orphan allocations              | Void-dependency triggers; allocations reversed first in the same batch (V1, V2)                              |
| Cross-location payment                                                    | Allowed by design; location of invoice and payment independent; cash lands in the receiving account (P1, P4) |

### 4.2 Supplier payments and allocations

The same set of mechanisms, mirrored (tables.md §6.4): same supplier, posted-only, `CHECK`s on
`purchases.paid_paisa` and `supplier_payments.unallocated_paisa`, auto cash row with a negative amount,
void-dependency triggers, partial unique on active allocations, and a derived supplier balance. The
prototype exercised the customer side; the supplier side is structurally identical but **was not
separately prototyped**.

### 4.3 Invoice outstanding balances

`outstanding = total_paisa - paid_paisa - credited_paisa` is always derived and never stored. `paid_paisa`
equals the sum of active allocations and `credited_paisa` the credit applied by returns; both are
maintained only by triggers and are re-computed by reconciliation queries (the prototype's third invariant
query returned 0 violations). The customer balance is the sum of outstanding over all posted invoices
minus unallocated payment credit.

### 4.4 Inventory

| Invariant                                            | Enforced by                                                                                |
| ---------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| Stock is never negative                              | `CHECK (quantity_milli >= 0)` on `stock_balances` (S2, race test)                          |
| Stock changes only through the ledger                | Ledger insert trigger is the only writer; balance-write trigger refuses anything else (B1) |
| A line issues/receives stock at most once            | Partial unique indexes on `(source line, movement_type)`                                   |
| A movement belongs to the right location, item, sign | Consistency triggers; sale issue created by trigger                                        |
| Voids restore stock exactly                          | Trigger-created reversal rows, `UNIQUE (reverses_movement_id)` (V2)                        |
| Transfers cannot dispatch or receive twice           | Precondition guard + state-machine trigger + unique index (T3, T4)                         |
| Stock is conserved in transfers                      | good + damaged + short = dispatched; in-transit returns to zero                            |
| Balance = sum of movements                           | Reconciliation query (0 violations in the prototype)                                       |

## 5. What is still **not** proven

- Nothing was run on real D1 or against the real schema. The prototype used SQLite and a reduced schema.
- The supplier side, production consumption and the full transfer receive step were reasoned about, not
  prototyped.
- Trigger syntax and limits (for example D1's maximum statements per batch) must be re-verified in the
  implementation phase on a local D1 emulator.
- The database cannot force a client to use a batch (see workflows.md §1, "Honest limitations").
- The fourth part of the review request was cut off after "Invoice outstanding balances"; inventory was
  added to the audit as the obvious companion. Anything further intended there has not been covered.

## 6. Corrections log (this pass)

Only documentation under `docs/phase-1/` changed: `workflows.md` (§1 rewritten, §6 wording, locations),
`access-and-audit.md`, `tables.md` (rules, new §12 catalogue), `er-diagram.md` (regenerated),
`README.md` and `owner-questions.md` (locations, new questions Q-38 and Q-39), and the two new files
`atomicity-demonstration.md` and this audit. No SQL, no migrations, no application code, no Cloudflare
configuration, and no Phase 0 files were changed.
