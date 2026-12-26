# Workflows and business rules

> **SUPERSEDED on 24 December 2026. Kept for history only; not an active design.** The current draft is in the parent folder.

**PROPOSAL — not implemented.** SQL shown here is an **illustrative sketch** to explain an idea. It is
not a migration and will be rewritten and tested in the implementation phase.

## 1. Atomic posting pattern (D1)

### What D1 allows (verified against Cloudflare's documentation; re-check before building)

| Fact                                                                                                                                                                       | Consequence for the design                                                                                |
| -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| `BEGIN` / `COMMIT` / `ROLLBACK` are rejected. `db.batch([...])` runs its statements in order as one implicit transaction; if any statement fails, **all** are rolled back. | One business action = one `batch()`. There are no interactive transactions.                               |
| A Worker cannot "read, decide in JavaScript, then write" atomically.                                                                                                       | Decisions that depend on current data are made **inside SQL** (guards, conditional inserts, constraints). |
| 100 bound parameters per statement; 100 KB per SQL statement; 2 MB per row.                                                                                                | Lines are sent as **one JSON parameter** and inserted with `INSERT ... SELECT ... FROM json_each(?)`.     |
| 50 queries per Worker invocation on the free plan (1000 on paid).                                                                                                          | A posting uses a **constant ~10–14 statements regardless of line count**.                                 |
| `ALTER TABLE` is limited (cannot add or drop `CHECK`/`FOREIGN KEY` on an existing table without rebuilding it).                                                            | Constraints must be right in the first migration; later changes mean a table rebuild.                     |
| Free plan: 500 MB per database, 7-day Time Travel (point-in-time restore); paid: 10 GB, 30 days.                                                                           | Current data volume fits easily; backups beyond 7 days need an export routine.                            |

### Principle: the database decides, the Worker only advises

A check made **after** `db.batch()` returns cannot undo anything: the batch has already committed.
Reading an affected-row count afterwards is therefore never a safeguard, and this design does not
rely on one. Likewise a check made **before** the batch (a Worker read followed by a write) is a race:
another request can commit in between.

So the rule is:

- **Every business invariant is enforced by SQL inside the batch.** If it is violated, a statement
  raises an error, D1 rolls back **every** statement of the batch, and nothing is posted.
- **Worker-side validation is advisory.** It exists to give fast, friendly errors and to build the
  batch. If it is wrong, skipped or raced, the database still refuses the bad posting.
- **A zero-row `UPDATE` or `INSERT ... SELECT` is not an error in SQLite or D1.** Any statement whose
  success matters must be accompanied, inside the same batch, by something that fails when it did not
  happen. For a status change or an edit of an existing row that something is the **read-back audit
  statement** (see "Status transitions and edits of existing rows: the mandatory template" below).

### Enforcement mechanisms, strongest first

| #   | Mechanism                         | Used for                                                                                                                                                                                                                                                                                                          |
| --- | --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | `CHECK`, `NOT NULL`, `UNIQUE`, FK | Non-negative stock, `paid + credited <= total`, `0 <= unallocated <= amount`, idempotency keys, one allocation per payment/invoice pair, typed item links                                                                                                                                                         |
| 2   | Triggers (table-level)            | Stock balance upkeep, paid/unallocated counters, immutability of posted rows, void-dependency rules, status state machine, ledger-row consistency                                                                                                                                                                 |
| 3   | **Sealed posting** (class A)      | Documents with lines or postconditions are inserted `unsealed` (inert) and posted by one final `UPDATE ... SET status = 'posted'`; the seal trigger checks every postcondition and creates the ledger rows. Header totals, line presence, walk-in paid in full, credit limit, return totals, production materials |
| 4   | Guards (`batch_guard`)            | Generic mechanism (class B). **No v1 rule depends on it.** Kept for precondition checks that a state-machine trigger does not already cover                                                                                                                                                                       |
| 5   | Auto-ledger triggers              | Ledger rows that are a pure function of their source are created by trigger (movements at seal, cash rows at insert, reversals at void)                                                                                                                                                                           |
| 6   | Reconciliation queries            | Detect drift from anything above (bugs, manual SQL). They report; they do not prevent.                                                                                                                                                                                                                            |

### Guards: how a rule aborts the whole batch

> **Status after the third pass.** A guard protects only the batches that contain it, so every rule that used to be
> a guard (credit limit, walk-in paid in full, header totals, at least one line, production materials, return
> totals) is now enforced by a **seal trigger** (see "Sealed posting" in [tables.md](tables.md)). This section
> describes the guard mechanism as it was prototyped (#1 and #2); it stays available but **nothing in v1 relies on
> it**. Sections 4 and 8 give the current per-operation rules.

`batch_guard` has one trigger **per label**, each with a **literal** message:

```sql
-- illustrative sketch
CREATE TABLE batch_guard (label TEXT NOT NULL);

CREATE TRIGGER batch_guard_credit_limit_exceeded
BEFORE INSERT ON batch_guard WHEN NEW.label = 'credit_limit_exceeded'
BEGIN SELECT RAISE(ABORT, 'credit_limit_exceeded'); END;
-- ...one trigger per label...
```

A guard statement inserts a row only when the rule is **violated**:

```sql
-- illustrative sketch (postcondition guard, placed after the sale lines exist)
INSERT INTO batch_guard (label)
SELECT 'credit_limit_exceeded'
WHERE (SELECT outstanding + this_sale > limit ...) ;
```

One trigger per literal label is used because `RAISE(ABORT, <expression>)` is accepted by newer SQLite
builds but is not guaranteed on D1's build. Rows are never stored in `batch_guard` (the trigger aborts
the insert), so the table stays empty.

### Status transitions and edits of existing rows: the mandatory template

> **Eleventh commit (review finding RV-1).** Earlier revisions of this section showed a `batch_guard` precondition
> in front of a **guarded** `UPDATE ... WHERE id = ? AND status = <expected>`, and §6 called that guard
> "mandatory". That conflicted with the tenth-commit finding that a guarded update matching no row **commits**
> (prototype #6 A1-A3). **The rule below replaces it.** The earlier sketch is kept only as history of prototypes
> #1 and #2 (atomicity-demonstration.md T3-T6) and is **not** a permitted template for any status change in v1.

**Mandatory for every operation that changes or deletes an existing row** (dispatch, receive, cancel, seal,
void, allocation reversal, snapshot or quantity edit, line delete; registry rows 4-6, 8, 10, 11, 13, 15, 16 in §8):

1. **Unguarded** statement, by id only: `UPDATE <table> SET status = '<target>' WHERE id = ?`. Never
   `... AND status = <expected>`. The state-machine trigger decides whether the transition is legal and aborts
   an invalid, repeated, same-status or out-of-order transition (`bad_state`).
2. Effects that are a function of the change (movements, balances, counters, cash rows) are created by
   triggers from the real status change. A statement that matches no row fires nothing.
3. **Read-back audit statement, last:** an `INSERT INTO audit_log` whose `entity_id` is read back from the
   row the change was meant to produce, for example
   `(SELECT id FROM stock_transfers WHERE id = ? AND status = 'dispatched')`.
   If the change did not happen the subquery is `NULL`, which violates `audit_log.entity_id NOT NULL`, and the
   **whole batch aborts** (prototype #6 B2). For a line edit read back the intended values; for a delete place
   an existence read-back **before** the `DELETE` (prototype #6 B18-B26).

```sql
-- illustrative sketch (prototype #6, SQLite only; D1 unverified, checklist D-2 and D-15)
UPDATE stock_transfers SET status = 'dispatched' WHERE id = :id;            -- unguarded
-- ...nothing else for the stock: movements are created by the status trigger...
INSERT INTO audit_log (id, action, entity_type, entity_id, summary, request_id)
VALUES (:aid, 'transfer.dispatch', 'stock_transfer',
        (SELECT id FROM stock_transfers WHERE id = :id AND status = 'dispatched'),  -- read back
        :summary, :req);
```

**What this does and does not give.** Stock and balance correctness do **not** rest on the read-back: the state
machine, the exactness trigger and the unique indexes provide it, and a zero-row update fires no trigger. The
read-back keeps the audit row true and makes anything else in the batch roll back with it. It protects only a
batch that contains it: the database cannot know that a Worker left it out (risk K-23; detected afterwards by
the audit-completeness queries, [integrity-audit.md](../integrity-audit.md) section 11). `audit_log.entity_id NOT NULL`
is **load-bearing** for this pattern ([tables.md](tables.md) `audit_log`).

**Retired for status changes in v1:** the guarded update, the `batch_guard` precondition placed before it, and
the `changes() = 0` guard placed after it. The `batch_guard` mechanism itself stays available (see above) and the
prototype transcripts that use it are historical; no v1 operation relies on it.

**Several allocations reversed in one batch (clarification, twelfth commit).** A void of a sale, customer payment,
sale return, purchase or supplier payment, or a stand-alone allocation reversal (registry rows 4, 5, 6, 8, 10 and
11), may have to reverse more than one `payment_allocations` or `supplier_payment_allocations` row in one batch.
The mandatory template then applies **once per reversed allocation**:

1. Every reversed allocation has its **own** `audit_log` row with action `allocation.reverse` (the `.reverse` row
   of AC-11 in [integrity-audit.md](../integrity-audit.md) section 11). One audit row per batch, one row that lists
   several allocations in its summary, or an audit row that reads back the parent payment, sale or purchase instead
   does **not** satisfy the rule.
2. Its `entity_id` is **read back from that specific allocation**, for example
   `(SELECT id FROM payment_allocations WHERE id = :alloc_id AND status = 'reversed')` (and the same on
   `supplier_payment_allocations`), never a bound parameter or a value copied from the Worker's earlier read.
   The `entity_type` strings are fixed with the action vocabulary (follow-up item S-6).
3. Every one of these audit statements is **in the same batch** as the reversal it describes, after its
   `UPDATE ... SET status = 'reversed' WHERE id = :alloc_id` (unguarded, by id) and before the statement that
   depends on the reversals (the `UPDATE ... SET status = 'void'`). The void then carries its own read-back audit
   row last, as the template requires.
4. **Fail-closed:** if a given reversal did not happen (allocation id missing or not changed to `reversed`), that
   allocation's read-back is `NULL`, violates `audit_log.entity_id NOT NULL`, and the **whole batch** aborts,
   including the other reversals, the void and every other statement.

```sql
-- illustrative sketch (two allocations of one payment, then the void; not run, see the limits below)
UPDATE payment_allocations SET status = 'reversed' WHERE id = :alloc_1;
INSERT INTO audit_log (id, action, entity_type, entity_id, summary, request_id)
VALUES (:aid_1, 'allocation.reverse', 'payment_allocation',
        (SELECT id FROM payment_allocations WHERE id = :alloc_1 AND status = 'reversed'), :summary_1, :req);
UPDATE payment_allocations SET status = 'reversed' WHERE id = :alloc_2;
INSERT INTO audit_log (id, action, entity_type, entity_id, summary, request_id)
VALUES (:aid_2, 'allocation.reverse', 'payment_allocation',
        (SELECT id FROM payment_allocations WHERE id = :alloc_2 AND status = 'reversed'), :summary_2, :req);
UPDATE customer_payments SET status = 'void' WHERE id = :payment_id;
-- ...then the void's own read-back audit row (action 'customer_payment.void'), last
```

**Limits (unchanged by this clarification).** The database cannot know that the Worker left out one allocation's
audit statement, or sent a single audit row for several allocations; the void is still refused by its trigger
while any allocation is active, so the money and stock outcome does not depend on the audit rows, and a missing
or extra `.reverse` row is found afterwards by AC-11 (missing) and AC-16 (duplicates). The per-allocation
read-back has **not** been demonstrated in any prototype (prototype #6 covers transfers only); it is scheduled
as follow-up item S-3 (migration-plan-and-risks.md section 6), and whether D1 aborts the whole batch on it is
checklist items D-2 and D-15 (not run).

### The pattern every posting follows

1. **Worker, before the batch (read-only, advisory):** authenticate, resolve the access context,
   validate input, compute totals with the shared integer functions, generate ULIDs (including a
   **spare-ID pool** for rows SQL will create, because SQLite cannot generate ULIDs), take one `now`
   timestamp and the browser's `idempotency_key`.
2. **Existing rows:** where the action changes an existing row, send the **unguarded** update by id; the
   state-machine and dependency triggers (expected status, no active dependents) decide, and the read-back audit
   statement (step 8) makes a missing target abort the batch. No guarded `UPDATE ... AND status = ?`.
3. **Allocate the document number** (`UPDATE document_sequences SET next_number = next_number + 1 ...`).
4. **Insert the header.** A repeated `idempotency_key` hits the `UNIQUE` index and the **whole batch
   rolls back, including the number bump**, so retries and double-clicks neither duplicate a document
   nor leave a gap. The Worker then loads the existing document by key and returns it.
5. **Insert lines** from one JSON parameter (`json_each`). For a sealed document the header and lines go in as
   `unsealed`; lines are refused once the document is sealed.
6. **Declare, do not insert, anything that needs the document to be posted first.** A payment taken with a sale is
   declared in the sale header and created by the seal; a supplier payment for a purchase is inserted after the
   purchase's seal. Rows that are a pure function of their source (a cash row for a payment) are created by trigger.
7. **Seal:** `UPDATE <document> SET status = 'posted' WHERE id = ?`. The `BEFORE` seal trigger checks every
   postcondition (totals, lines present, walk-in paid, credit limit, return totals, materials present) and aborts
   the whole batch with a labelled error; the `AFTER` seal trigger creates the movements, counters and refund or
   credit rows. `CHECK` constraints reject negative stock and over-allocation. A document that is never sealed
   stays inert.
8. **`audit_log` row** in the same batch. For any step that changes an existing row it is the **read-back audit
   statement** (`entity_id` read back from the changed row), and it comes last.
9. The Worker maps the error label to a message (`insufficient_stock`, `credit_limit_exceeded`,
   `duplicate_document`, ...). Because the error came from a rolled-back batch, the Worker knows
   nothing was posted and can safely show the message or retry with the same idempotency key.

### Enforcement classes: what the database enforces and what the Worker must remember

Not every rule is enforced the same way, and the documents must not blur the difference.

| Class | Mechanism                                                                                                    | Bypassed by a Worker that forgets?                    |
| ----- | ------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------- |
| **A** | Constraint, unique index, foreign key, or trigger on the table that holds the data, **including seal rules** | **No.** Fires on every write path                     |
| **B** | Guard statement in the posting batch (`batch_guard`)                                                         | **Yes.** In v1 no rule is class B                     |
| **C** | Reconciliation query                                                                                         | It prevents nothing; it reports drift                 |
| **W** | Worker-only rule (permissions, location scope, backdating, audit rows, price correctness)                    | **Yes.** Covered by Worker tests, not by the database |

Class A (tested in SQLite prototypes #1, #2 and #3): negative stock; balance equals ledger; counters equal the
sum of their source rows; invoice and payment over-settlement; idempotency and number uniqueness; void
dependencies; state machines (same-status writes abort); immutability; ledger rows equal their source rows and are
created by trigger; walk-in payment bound to its sale; cash rows equal their source; **seal rules**: totals equal
lines, at least one line, walk-in paid in full, credit block or override, return totals and credit, production
materials present, opening stock non-negative.

Class W (see the registry in section 8): who may do what, location scope, `backdate_days_allowed`, price and
unit-factor correctness against the price list, `audit_log` completeness, **calling the seal at all** (fail-closed,
see below), the credit-override permission.

Class C: supplier balance identity; **unsealed documents** (and, as a tripwire that must always return zero, payments or allocations pointing at one); counter and ledger
drift.

**The one thing the database cannot do is make the Worker call the seal.** A forgotten seal leaves an inert
document: no stock, payment, allocation, cash or balance effect. That is fail-closed, not guaranteed. There is **no
residual financial state**, because the payment taken with a sale is created by the seal itself; the class C
query lists unsealed documents so that someone abandons them.

### Why this prevents partial posting

| Failure                                   | What fires (inside the batch)                                  | Class | Run in prototype?                                |
| ----------------------------------------- | -------------------------------------------------------------- | ----- | ------------------------------------------------ |
| Oversell                                  | `CHECK (quantity_milli >= 0)` on `stock_balances`              | A     | Yes (#1 S2, race)                                |
| Double-click / retry                      | `UNIQUE (idempotency_key)`                                     | A     | Yes (#1 S3)                                      |
| Over-allocation of a payment              | `CHECK (unallocated_paisa BETWEEN 0 AND amount)`               | A     | Yes (#1 P2, #2 S2)                               |
| Invoice over-settled by two payments      | `CHECK (paid + credited <= total)`                             | A     | Yes (#1 P3, #2 C8)                               |
| Counter written without its source rows   | `counter_forged` trigger on the counter's own table            | A     | Yes (#2 C1-C6)                                   |
| Balance written outside the ledger        | Insert/update/delete triggers on `stock_balances`              | A     | Yes (#2 B1-B4)                                   |
| Ledger row differing from its source row  | Exactness trigger on `stock_movements`                         | A     | Yes (#2 B5, T5, P2)                              |
| Void while allocations are active         | Void-dependency trigger                                        | A     | Yes (#1 V1, #2 S4-S5)                            |
| Edit / delete of a posted row             | Immutability trigger                                           | A     | Yes (#1 V3-V5, #2 P4)                            |
| Repeated or no-op state change            | State-machine triggers, same-status writes included            | A     | Yes (#1 T3-T6, #2 T3, #3 SL, R, V)               |
| Spare-ID pool too short                   | `NOT NULL` on the new row's `id`                               | A     | Yes (#1 FIFO)                                    |
| Walk-in payment to the wrong sale         | `walk_in_sale_id` + triggers + partial unique index            | A     | Yes (#2 W2-W5)                                   |
| Credit limit exceeded (block mode)        | Seal trigger `credit_limit_exceeded`                           | A     | Yes (#3 SL9-SL12)                                |
| Credit limit exceeded (warn mode)         | Seal trigger `credit_override_required` unless reason recorded | A     | Yes (#3 SL11-SL12b); who may override is class W |
| Walk-in sale never paid                   | Seal trigger `walk_in_not_paid_in_full`                        | A     | Yes (#3 SL6-SL7)                                 |
| Sale without lines, wrong totals          | Seal trigger `sale_has_no_lines`, `total_mismatch`             | A     | Yes (#3 SL1-SL2)                                 |
| Production batch with no material rows    | Seal trigger `production_no_materials`                         | A     | Yes (#3 P1)                                      |
| Return credit not equal to its lines      | Seal trigger `return_total_mismatch`, `return_credit_mismatch` | A     | Yes (#3 R3-R5)                                   |
| Unsealed document used for anything       | Inert by construction: nothing reads it                        | A     | Yes (#3 SL5, SL16, R15)                          |
| Two Operators sell the last unit together | D1 serialises writes; the second hits the `CHECK`              | A     | SQLite threads only (#1)                         |

The prototypes ran on SQLite with an emulation of D1's batch behaviour. None of this was run on D1.
See [atomicity-demonstration.md](../atomicity-demonstration.md) for the output.

### Honest limitations

- **The database cannot force a client to use a batch or to call the seal.** With sealed posting a forgotten
  seal leaves an inert, unposted document (fail-closed), but the Worker must still call it. Mitigations: the Worker
  is the only writer, the mandated batch-shape tests in section 8, and reconciliation (class C).
- "This row must also exist" is handled by creating the row **by trigger** from its source at seal or status
  change: sale issue, purchase receipt, return restock, adjustment and opening stock, production, transfers, cash
  rows and reversals. The Worker never inserts a movement.
- Trigger-generated rows (voids, transfer and production movements, walk-in allocations) cannot use
  time-ordered ULIDs from the Worker; they use a random 26-character hex id (`randomblob`), a deviation from
  the ULID convention (owner-questions Q-38).
- The counter and balance checks recompute sums on each write; the cost on D1 at real volumes is unverified.
- **Not verified on D1:** trigger firing order and nesting, how a `RAISE` message reaches the Worker, migrations
  that contain trigger bodies, composite foreign keys under D1's foreign-key handling, and whether
  trigger-fired statements count towards per-invocation limits. Each is an item in
  [d1-validation-checklist.md](d1-validation-checklist.md). Nothing is claimed compatible with D1 until that
  checklist has been run and its result log filled in.

D1 serialises writes, so two Operators posting at the same moment run one after the other; the second
sees the first's committed stock, credit and numbers. The design relies on this plus the constraints,
not on application locks.

## 2. Inventory movement rules

`stock_movements` is the only way stock changes. There is no "update quantity" operation.

| `movement_type`            | Bucket      | Sign     | Source column                  | Location          | Created when                                        |
| -------------------------- | ----------- | -------- | ------------------------------ | ----------------- | --------------------------------------------------- |
| `opening_balance`          | on_hand     | +        | `stock_adjustment_item_id`     | the adjusted one  | Opening-stock adjustment sealed (once per location) |
| `purchase_receipt`         | on_hand     | +        | `purchase_item_id`             | receiving         | Purchase posted                                     |
| `production_consume`       | on_hand     | −        | `production_material_usage_id` | batch location    | Production posted (actual − wastage)                |
| `production_wastage`       | on_hand     | −        | `production_material_usage_id` | batch location    | Production posted (wastage part)                    |
| `production_output`        | on_hand     | +        | `production_batch_id`          | batch location    | Production posted (good output)                     |
| `sale_issue`               | on_hand     | −        | `sale_item_id`                 | selling           | Sale posted                                         |
| `sale_return_restock`      | on_hand     | +        | `sale_return_item_id`          | returning         | Return sealed, disposition `restock`                |
| `adjustment_in`            | on_hand     | +        | `stock_adjustment_item_id`     | adjusted          | Adjustment with positive delta                      |
| `adjustment_out`           | on_hand     | −        | `stock_adjustment_item_id`     | adjusted          | Adjustment with negative delta                      |
| `transfer_dispatch`        | on_hand     | −        | `stock_transfer_item_id`       | **from** location | Transfer dispatched                                 |
| `transfer_transit_in`      | in_transit  | +        | `stock_transfer_item_id`       | **to** location   | Transfer dispatched (paired with the row above)     |
| `transfer_transit_release` | in_transit  | −        | `stock_transfer_item_id`       | to                | Transfer received, for the **good** quantity        |
| `transfer_receipt`         | on_hand     | +        | `stock_transfer_item_id`       | to                | Transfer received, for the **good** quantity        |
| `transfer_shortage`        | in_transit  | −        | `stock_transfer_item_id`       | to                | Transfer received, for the **short** quantity       |
| `transfer_damage`          | in_transit  | −        | `stock_transfer_item_id`       | to                | Transfer received, for the **damaged** quantity     |
| `reversal`                 | as original | opposite | same source as the original    | same as original  | Void of any document above                          |

### Rules (enforced by the database unless noted)

| #    | Rule                                                                                                                                                                                                                                                                                                            |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| M-1  | **Append-only.** Triggers reject `UPDATE` and `DELETE` on `stock_movements`.                                                                                                                                                                                                                                    |
| M-2  | **Exactly one source.** A `CHECK` requires exactly one of the seven source columns. Every movement traces to one document line, and through it to a user and an audit row.                                                                                                                                      |
| M-3  | **Type, sign, bucket, location, quantity and source agree.** A `CHECK` fixes sign and bucket per type; the exactness trigger (tables.md §11.1) fixes location, item and **exact quantity** against the source row.                                                                                              |
| M-4  | **No double posting.** Partial unique indexes on `(source column, movement_type)` where `reverses_movement_id IS NULL` are designed to refuse a second issue of stock for the same line (SQLite-tested; D1 unverified).                                                                                         |
| M-5  | **Balances are the ledger sum.** The `AFTER INSERT` trigger writes the recomputed `SUM` for the key; `BEFORE INSERT/UPDATE/DELETE` triggers on `stock_balances` reject any value that is not that sum (tables.md §11.2). Code cannot create, change or remove stock outside the ledger.                         |
| M-6  | **Stock cannot go negative.** `stock_balances.quantity_milli >= 0` is a `CHECK` and there is **no** setting to relax it (decision D-14). A movement that would breach it aborts the batch — including two simultaneous sales of the last item.                                                                  |
| M-7  | **Reversal is exact.** A reversal row is created with `INSERT ... SELECT` as the negative of the original (same location, item, bucket, source) and `reverses_movement_id` set. `UNIQUE` on that column means a movement can be reversed only once.                                                             |
| M-8  | **Location eligibility.** Movements are allowed only at a location that is `operational` and has `can_hold_stock` (and `can_produce` for production types).                                                                                                                                                     |
| M-9  | **Base unit only.** Ledger quantities are always in the item's base unit; entered unit and factor are kept on the document line.                                                                                                                                                                                |
| M-10 | **Transit conservation.** For a received transfer item: `dispatched = received + damaged + short` (line `CHECK`), the movements are created by trigger from those columns and must equal them (exactness trigger), each exactly once (unique index), so the in-transit bucket returns to zero (tables.md §9.3). |
| M-11 | **Reconciliation.** For every `(location, item, bucket)`, `SUM(movements) = stock_balances.quantity_milli`. A scheduled check reports any difference (see [migration-plan-and-risks.md](migration-plan-and-risks.md)).                                                                                          |

**Negative stock.** Forbidden absolutely (M-6, decision D-14). The earlier draft also listed an
`allow_negative_stock` setting; that was a contradiction (a setting cannot disable a table `CHECK`) and has been
removed. If the owner wants to sell before stock is entered (owner-questions Q-15, Q-40), the design would have
to change: replace the `CHECK` with a trigger that reads a per-location setting, and accept that reconciliation
then has to tolerate negative balances. That is not done in v1.

**Dates.** `movement_date` is the business date; `created_at` is when it was entered. Backdating limits
come from the `backdate_days_allowed` setting and are enforced by the API.

## 3. Production consumption rules

| #    | Rule                                                                                                                                                                                                                                                                                            |
| ---- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| P-1  | A batch happens at **one** location with `can_produce = 1`. It consumes raw materials **from that location's stock** and outputs finished product **to the same location**. Moving materials between units is a stock transfer.                                                                 |
| P-2  | **Expected usage** = `recipe_items.qty_per_batch_milli × scale / 1000`, copied to `expected_qty_milli` when posting. Later recipe edits never change past batches (recipes are versioned and frozen on first use).                                                                              |
| P-3  | The Operator enters **actual usage** per material (default = expected). `actual` is the total taken from stock = **consumed + wastage**.                                                                                                                                                        |
| P-4  | Posting writes, per material: `production_consume` of `actual − wastage` and `production_wastage` of `wastage` (zero-quantity rows are skipped). Both are negative on-hand movements.                                                                                                           |
| P-5  | Posting writes **one** `production_output` movement of the good output (+). P-4 and P-5 movements are created **by trigger** from the batch and usage rows and must equal them (tables.md §7.4); a batch with no usage row is refused by the seal trigger (`production_no_materials`, class A). |
| P-6  | **Rejected finished pieces** (`rejected_output_milli`) are recorded on the batch for reporting but are **not** added to stock.                                                                                                                                                                  |
| P-7  | **Variance** (`actual − expected`) is reported per batch and per material. Variance above the recipe's wastage allowance is **flagged**, not blocked (owner may want blocking).                                                                                                                 |
| P-8  | **Insufficient materials** → the whole batch fails (M-6). Nothing is partially posted. The fix is to record the purchase, transfer or an Admin adjustment first.                                                                                                                                |
| P-9  | **Voiding a batch** reverses every consume, wastage and output movement. If the output has already been sold or transferred, reversing it would drive stock negative, the `CHECK` fails, and the void is refused until the downstream documents are voided or returned.                         |
| P-10 | No work-in-progress or curing stage in this design: output is available the moment the batch is posted. (See owner questions.)                                                                                                                                                                  |
| P-11 | No costing yet. `unit_cost_paisa` is reserved on movements so costing can be added without rebuilding the ledger.                                                                                                                                                                               |

## 4. Sales and payment allocation rules

### 4.1 Definitions (all derived — nothing stored twice except the guarded counters)

```
invoice outstanding   = total_paisa − paid_paisa − credited_paisa          (posted invoices)
customer balance      = SUM(invoice outstanding over all posted invoices of the customer, ALL locations)
                        − SUM(unallocated_paisa over the customer's posted payments)
                        (a negative result means the customer has credit on account)
available credit      = credit_limit_paisa − customer balance
```

`sales.paid_paisa`, `sales.credited_paisa` and `customer_payments.unallocated_paisa` are counters kept
in step by triggers and protected by `CHECK`s; a reconciliation query recomputes them from
`payment_allocations` and `sale_returns` and reports any drift.

### 4.2 Posting a sale

Statements in one batch, in this order (the same for a customer sale and a walk-in sale; the registry in
section 8 repeats this as the required batch shape):

1. Allocate the document number.
2. Insert `sales` (status `unsealed`, `paid_paisa = 0`; the receipt columns if money is taken now; `credit_override_reason` only in warn mode).
3. Insert all `sale_items` from the JSON parameter (refused unless the sale is `unsealed`).
4. If money is received now, **declare it in the sale header** (`receipt_paisa`, `receipt_payment_id`,
   `receipt_method`, `receipt_cash_account_id`, `receipt_reference_no`, set in step 2). The Worker does **not** insert
   a payment or allocation row for a sale.
5. **Seal:** `UPDATE sales SET status = 'posted' WHERE id = ?`. The seal trigger checks, and aborts the whole
   batch on failure: lines present, totals equal the line sums, discounts allowed, walk-in receipt equals the total,
   credit allowed and within limit counting the declared receipt (section 4.7). The `AFTER` triggers then create the
   **payment** (id `receipt_payment_id`), its **allocation** and its **cash row**, and write the `sale_issue`
   movements; the stock `CHECK` stops overselling.
6. Insert the `audit_log` row.

The seal subtracts the declared receipt from the unpaid remainder, so it sees the true outstanding balance after this
sale and this payment; D1's serialised writes prevent two locations from both slipping under a limit.
**If step 5 is omitted the sale stays `unsealed` and nothing at all is recorded: no payment, allocation, cash row or
stock movement** (prototype #3 US1). Allocations and walk-in payments are refused for any sale that is not
`posted` (US2, US3), so no later statement can attach money to an unsealed sale. The sale can be abandoned with a
single `UPDATE ... SET status = 'void'` (US5).

### 4.3 Allocation rules

| #    | Rule                                                                                                                                                                                                                                                                                                               |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| A-1  | The **invoice stays with its selling location forever**. Payments never move an invoice.                                                                                                                                                                                                                           |
| A-2  | A payment is recorded at the **receiving location** (`customer_payments.location_id`) and its cash lands in a cash account of that same location (composite foreign key).                                                                                                                                          |
| A-3  | An allocation may link a payment to an invoice at **any** location, provided both belong to the **same customer** and are `posted`.                                                                                                                                                                                |
| A-4  | `amount_paisa` of all active allocations of a payment ≤ the payment amount; of an invoice ≤ its total. Both are `CHECK`s on trigger-maintained counters, so concurrent payments cannot over-settle an invoice.                                                                                                     |
| A-5  | **Default allocation = oldest invoice first** (by `sale_date`, then `id`), across all the customer's locations, computed **inside the batch** so it uses the invoices' state at the moment of posting. Mode `auto_fifo`.                                                                                           |
| A-6  | An Operator **never sees** other locations' invoice details. FIFO runs server-side; the Operator sees only the customer's total balance and the amounts applied.                                                                                                                                                   |
| A-7  | Manual allocation (`allocation_mode = 'manual'`) needs the permission `payments.allocate_manual`. An Operator may choose only among invoices **of their assigned locations**; Admin may choose any.                                                                                                                |
| A-8  | Any amount not allocated stays in `unallocated_paisa` = **customer credit on account**, and automatically reduces the customer's balance. Later invoices can be settled from it by an allocation (no new cash movement).                                                                                           |
| A-9  | Allocation rows are append-only. Undoing one sets `status = 'reversed'` (with who, when, why); counters move back. Active-only unique index prevents duplicates.                                                                                                                                                   |
| A-10 | A cheque is recorded when received, with `method = 'cheque'` and its number. If it bounces, the Worker first reverses the payment's active allocations (explicit statements) and then **voids** the payment (cash reversal row by trigger) with a reason. No separate clearing state in this design.               |
| A-11 | **Walk-in payment.** It names its sale (`walk_in_sale_id`), must equal that sale's total at the same location, creates its single allocation by trigger, and cannot be allocated anywhere else. Counters (`paid`, `unallocated`) cannot be written except through allocation rows (`counter_forged`). All class A. |

Sketch of the in-batch FIFO allocation (illustrative; row IDs come from the pre-generated ULID pool):

```sql
-- illustrative sketch only
INSERT INTO payment_allocations (id, customer_payment_id, sale_id, amount_paisa, allocation_mode, created_at, created_by)
SELECT pool.value, :payment_id, o.id, MIN(o.outstanding, :amount - o.paid_before), 'auto_fifo', :now, :user
FROM (
  SELECT id, total_paisa - paid_paisa - credited_paisa AS outstanding,
         COALESCE(SUM(total_paisa - paid_paisa - credited_paisa) OVER (
           ORDER BY sale_date, id ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) AS paid_before,
         ROW_NUMBER() OVER (ORDER BY sale_date, id) - 1 AS n
  FROM sales
  WHERE customer_id = :customer_id AND status = 'posted' AND total_paisa - paid_paisa - credited_paisa > 0
) o JOIN json_each(:id_pool) pool ON pool.key = o.n
WHERE o.paid_before < :amount;
```

If the pool is shorter than the number of invoices needed, a row gets no `id`, the `NOT NULL` fails, and the
batch rolls back safely (the API then retries with a larger pool or asks for manual allocation).

### 4.4 Sale returns

| #   | Rule                                                                                                                                                                                                                                                                                                                                                                             |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| R-1 | A return references the **original posted invoice** and specific `sale_items`, one line per sale item. Returned quantity per line is refused above the quantity sold (SQLite-tested; D1 unverified) (`CHECK` on `returned_base_qty_milli`; seal label `return_exceeds_sold`).                                                                                                    |
| R-2 | The credit total is split into: **applied to the invoice** (reduces its outstanding, never below zero), **cash refund** (negative `cash_transactions` row `customer_refund` at the returning location, created by the seal) and **credit on account** (a `return_credit` row in `customer_payments`, created by the seal, no cash movement). The three must add up to the total. |
| R-3 | Goods marked `restock` create a `sale_return_restock` movement **at the returning location** (which may differ from the selling location), created by the seal. `damaged_writeoff` creates no stock.                                                                                                                                                                             |
| R-4 | A walk-in invoice is already paid in full, so a walk-in return can only be a **cash refund** — never credit on account and never applied to the invoice.                                                                                                                                                                                                                         |
| R-5 | Voiding a return reverses its movements, cash row, credit row and counter changes. It is refused if the return-credit payment has an active allocation (reverse that allocation first), and the restock reversal is refused by the stock `CHECK` if the goods were already sold.                                                                                                 |
| R-6 | A line's credit is computed by the cumulative-difference rule R3 ([rounding-vectors.md](../rounding-vectors.md)); returning every piece, in any number of partial returns, credits exactly the line total.                                                                                                                                                                       |
| R-7 | A cash refund of credit that is already on account (a `return_credit` payment) is **not supported in v1** (owner question Q-45). Purchase returns and supplier credit limits are **deferred from v1**.                                                                                                                                                                           |

### 4.5 Void rules (summary; full matrix in [access-and-audit.md](access-and-audit.md))

Voids never reverse allocations automatically. The database **refuses** a void while a dependent record is
active, and the Worker must reverse the dependents first, with explicit statements in the same batch:

- **Customer sale:** refused while it has an active allocation (`void_blocked_active_allocations`) or a posted
  return (`void_blocked_active_returns`). The Worker reverses each allocation (`UPDATE payment_allocations SET
status = 'reversed' ...`; the money becomes unallocated customer credit and is _not_ auto-refunded), then voids
  the sale; stock is restored by reversal movements. (The earlier text said the void reversed allocations by itself;
  that contradicted the trigger and was wrong.)
- **Walk-in sale:** a single void cascades by trigger (allocation reversed, payment voided, cash reversal written);
  the payment and its allocation cannot be voided or reversed directly. Refused if a return was posted.
- **Customer payment:** allocations reversed first, then void; the cash reversal row is written by trigger.
- **Sale return:** see R-5.
- **Unsealed document:** can be voided (abandoned) with no effect, after reversing any allocation to it.

To correct a mistake the user voids and re-posts a new invoice that references the old one in `replaces_id`.

### 4.6 What the reports can say (accuracy rule)

| Report                          | Basis                                                                                                                                      |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| Sales / revenue by location     | `sales.location_id` (selling location)                                                                                                     |
| Cash collected by location      | `cash_transactions.location_id` (receiving location)                                                                                       |
| Receivables by selling location | outstanding of invoices grouped by `sales.location_id`                                                                                     |
| **Cross-location collections**  | allocations where `customer_payments.location_id <> sales.location_id` — cash held at one location that settles another location's invoice |
| Customer statement (Admin)      | all invoices, payments, allocations, returns, all locations                                                                                |
| Customer statement (Operator)   | only rows whose location is assigned to the Operator, plus the **total balance** line                                                      |

### 4.7 Credit limit modes

Setting `credit_limit_mode` (company-wide, overridable per location; default `block`) is read by the **seal
trigger**, so it is a database rule, not a Worker choice. The seal runs after the sale's own payments are inserted
and considers the sale's unpaid remainder.

| Situation at the seal                                  | `block`                                                | `warn`                                                                                                     |
| ------------------------------------------------------ | ------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------- |
| Unpaid remainder, customer not `credit_allowed`        | abort `credit_not_allowed`                             | abort `credit_not_allowed` (never overridable)                                                             |
| Customer balance after this sale ≤ limit (or no limit) | posts                                                  | posts                                                                                                      |
| Balance after this sale > limit                        | abort `credit_limit_exceeded` (a reason does not help) | aborts `credit_override_required` **unless** `sales.credit_override_reason` (≥ 5 chars) is set, then posts |

So "warn" is not a warning that lets the batch continue silently: the Worker first reads the balance and shows the
Operator a warning; the sale is re-submitted with a reason, and the reason is stored on the sale for audit. The
database guarantees the reason exists; **whether this user may override is class W** (permission
`sales.credit_override`, proposed; owner question Q-44). Prototype #3 SL9-SL12b, including a per-location override.

## 5. Cross-location payment workflow

**Example.** Customer _A_ has invoice `A-INV-000123` for **Rs 100,000** issued at Location A. A week later _A_ pays **Rs 40,000 cash** at the Location B.

| Step | Who                 | What is recorded                                                                                                                                                                                                                                                                                                                           |
| ---- | ------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1    | Location B Operator | Opens the customer. Sees **total outstanding Rs 100,000** (all locations) but **not** the Location A invoice lines, because Location B is the only assigned location.                                                                                                                                                                      |
| 2    | Location B Operator | Records a payment: amount Rs 40,000, cash account = Location B cash. One batch inserts `customer_payments` (location **Location B**), runs the in-batch FIFO allocation, inserts `payment_allocations` (Rs 40,000 to `A-INV-000123`, mode `auto_fifo`), and inserts `cash_transactions` (Location B cash **+40,000**, `customer_receipt`). |
| 3    | Triggers            | `A-INV-000123.paid_paisa` = 40,000 (outstanding 60,000). `customer_payments.unallocated_paisa` = 0.                                                                                                                                                                                                                                        |
| 4    | System              | `audit_log`: `customer_payment.post`, location Location B, actor, summary, plus the allocation details.                                                                                                                                                                                                                                    |

**Result**

| View                              | Shows                                                                                                              |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| Invoice `A-INV-000123`            | Location Location A, total 100,000, paid 40,000 (by payment `B-RCT-…`, received at Location B), outstanding 60,000 |
| Location B cash account           | +40,000                                                                                                            |
| Location A receivables            | reduced by 40,000                                                                                                  |
| Location A revenue                | unchanged (100,000)                                                                                                |
| Customer total balance (everyone) | 60,000                                                                                                             |
| Cross-location collections report | Location B holds Rs 40,000 that settles an Location A invoice                                                      |

If the payment was a mistake, an authorised user **voids the payment** with a reason: the allocation is
reversed, a negative `cash_transactions` reversal row is written, and Location A's invoice is outstanding again at 100,000.

**What the design does not decide** (needs the owner): whether Location B later hands the Rs 40,000 to Location A (an
inter-location cash settlement), and how that should appear in each location's cash report. See
[owner-questions.md](../owner-questions.md).

## 6. Stock dispatch and receiving workflow

```mermaid
stateDiagram-v2
    [*] --> requested : request created
    requested --> dispatched : source dispatches (stock leaves source)
    requested --> cancelled : cancel before dispatch (no stock effect)
    dispatched --> received : destination confirms receipt
    dispatched --> cancelled : Admin cancels in transit (reversal)
    received --> [*]
    cancelled --> [*]
```

A trigger on `stock_transfers` allows only the arrows above. No status can move backwards.

| Step | Action                     | Who (permission, location)                           | Ledger effect (per item, example: 100 boxes)                                                                                                                                                                                                                                        |
| ---- | -------------------------- | ---------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | **Request**                | `transfers.request` at either location               | None. Rows in `stock_transfers` / `stock_transfer_items` only. The line's unit snapshot (`entered_unit_id`, `factor_num`, `factor_den`) may be NULL at this step.                                                                                                                   |
| 2    | **Dispatch**               | `transfers.dispatch`, assigned to the **source**     | Source `on_hand` **−100** (`transfer_dispatch`). Destination `in_transit` **+100** (`transfer_transit_in`). Cannot dispatch more than the source holds. Refused (`transfer_snapshot_missing`) unless every line has its unit snapshot set; the snapshot is frozen from dispatch on. |
| 3    | **Receive**                | `transfers.receive`, assigned to the **destination** | Enter good / damaged / short with `good + damaged + short = 100`. Example 95 / 3 / 2: destination `in_transit` −95 (`release`) and `on_hand` **+95** (`receipt`); `in_transit` −3 (`transfer_damage`); `in_transit` −2 (`transfer_shortage`). In-transit returns to 0.              |
| 4    | **Discrepancy**            | automatic                                            | `has_discrepancy = 1`; `discrepancy_note` required; audit row; shows on the discrepancy report for Admin.                                                                                                                                                                           |
| —    | **Cancel before dispatch** | requester or Admin                                   | None.                                                                                                                                                                                                                                                                               |
| —    | **Cancel in transit**      | Admin only, with reason                              | Reversal movements for both dispatch rows: stock returns to the source, in-transit cleared.                                                                                                                                                                                         |

Rules:

- **Traceable:** every movement row points at its `stock_transfer_item`; the transfer records who requested, dispatched and received it and when.
- **Auditable:** each step writes an `audit_log` row in the same batch.
- **Atomic and race-safe (corrected in the eleventh commit, RV-1):** each step sends the status change
  **unguarded** (`UPDATE stock_transfers SET status = <target> WHERE id = ?`). The trigger-enforced state machine
  moves the status or aborts (`bad_state`); the movements are created by trigger and protected by the
  `(stock_transfer_item_id, movement_type)` unique index; the **read-back audit statement** comes last. A
  double-click or two people acting at once therefore fail inside the batch: the second step is a repeated or
  out-of-order transition and aborts. The earlier "naive versus guarded" dispatch of prototypes #1 and #2
  (T1-T6) is history; a guarded `UPDATE ... AND status = ?` is **not** used because it commits when it matches
  nothing (prototype #6 A1-A3). See "Status transitions and edits of existing rows: the mandatory template" in §1.
- **Unit snapshot lifecycle.** On a `requested` transfer the line's `entered_unit_id`, `factor_num` and `factor_den` may be NULL (all three or none). A dispatch is refused (`transfer_snapshot_missing`, whole batch rolled back, status stays `requested`, no movement written) unless every line has all three set, with `factor_num > 0` and `factor_den > 0` and `entered_unit_id` an existing unit. After dispatch the three columns cannot be changed (`transfer_item_immutable`), whether the change is attempted alone, together with the receive quantities, or together with a cancellation; a **new line cannot be inserted** once the transfer has left `requested` (`transfer_not_requested`). Class A; SQLite scratch test only (prototype #4: late insertion, receiving and both cancellations), D1 unverified; tables.md §9.4. The Worker must still collect the snapshot before it asks for the dispatch.
- **Deletion of lines (ninth commit).** A line can be deleted only while the transfer is `requested` (database trigger, `transfer_not_requested`). Lines of dispatched, received and cancelled transfers cannot be deleted: for lines with movements the foreign key `ON DELETE RESTRICT` also refuses it, and the trigger is what protects the lines of a transfer cancelled before dispatch, which have no movements. A transfer left with no lines cannot be dispatched. Class A; SQLite scratch test only (prototype #5), D1 unverified; tables.md §9.4 point 8.
- **Zero-row updates and the read-back audit statement (tenth commit).** The Worker sends **unguarded** status updates (`UPDATE stock_transfers SET status = <target> WHERE id = <id>`), never `... AND status = <expected>`: a guarded update that matches no row **commits and changes nothing**, and everything else in that batch (the audit row, another operation) commits with it (prototype #6 A1-A3). With the unguarded form the state-machine trigger aborts every invalid, repeated or same-status transition (`bad_state`), so only a **missing transfer id** can still match zero rows. The batch therefore ends each step with an audit row whose `entity_id` is **read back from the database**: `(SELECT id FROM stock_transfers WHERE id = <id> AND status = <target>)`. If the update matched nothing, that subquery is `NULL`, `audit_log.entity_id` is `NOT NULL`, and the **whole batch aborts**. The abort is made by the database inside the batch, not by a check after it. Line edits use the same read-back of the intended values; a delete uses an existence read-back placed before the `DELETE`. The statement order matters (a read-back placed before the update fails closed and refuses a valid step). Class A once the statement is in the batch; SQLite scratch test only, D1 unverified; [atomicity-demonstration.md](../atomicity-demonstration.md) (prototype #6).
- **What the Worker must still do for transfers (not tested; the Worker does not exist).** Compose every transfer batch from this template (database-enforced only if the template is used: the database cannot tell that a batch left out its audit statement, which reconciliation query R10 would report afterwards but cannot undo); collect the unit snapshot and dispatched quantities before the dispatch call; check permissions and locations; turn named database errors (`transfer_snapshot_missing`, `transfer_incomplete`, `transfer_not_requested`, `transfer_item_immutable`, `bad_state`, a `NOT NULL` failure on `audit_log.entity_id`, the stock `CHECK`) into user messages. An affected-row count is **not** used as a safeguard; reading it can improve a message but cannot undo anything.
- **Ledger rows come from the item rows, not from the Worker.** Dispatch, receive and cancel create their movements by trigger from `stock_transfer_items`; the exactness trigger and unique index are designed to refuse a missing, extra or different movement (class A; SQLite-tested only; tables.md §9.3; prototype #2 T1-T9).
- **Conservation:** stock is never created or lost silently. A shortage or damage is a recorded ledger row.
  What happens to damaged goods that physically arrived (written off vs kept as damaged stock) is an
  open owner decision; the proposal writes them off.
- **Overdue:** transfers `dispatched` for more than `transfer_receive_overdue_days` appear on an in-transit report.
- A transfer's source and destination are any two distinct locations that can hold stock and are operational.

## 7. Other posting workflows (same pattern as §1)

| Workflow             | Ledger and counter effects                                                                                                                                                                                                                                                | Guards (besides constraints)                                                     |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| **Purchase**         | Header and lines `unsealed`, then seal: `purchase_receipt` movements at the receiving location. An optional payment at the same time = supplier payment + allocation + cash row in the same batch, **inserted after the seal** (an allocation needs a `posted` purchase). | seal: lines present, totals equal; duplicate supplier invoice no. (unique index) |
| **Supplier payment** | Cash row (negative) created by trigger at the paying location; allocations to purchases or left unallocated (supplier credit). Counters protected by `counter_forged` triggers.                                                                                           | class A: allocation ≤ outstanding (CHECK), supplier matches (trigger)            |
| **Expense**          | One negative cash row, created by trigger, at the expense location. Void writes the exact negative.                                                                                                                                                                       | cash account belongs to the location (composite FK)                              |
| **Stock adjustment** | Lines `unsealed`, then seal: `adjustment_in` / `adjustment_out` / `opening_balance` movements. Count corrections store the system quantity at count time.                                                                                                                 | seal: lines present, opening stock positive; reason ≥ 5 chars                    |
| **Opening balances** | Stock: opening adjustment. Customers/suppliers: an `opening_balance` sale/purchase with no lines (`subtotal = total`, discount 0). Cash: an `opening_balance` cash transaction. All audited and voidable.                                                                 | one opening stock adjustment per location                                        |
| **Void (any)**       | One-way `posted → void` with who/when/why; reversal rows for movements and cash by trigger; counters recomputed. Dependents must be reversed first by the Worker (section 4.5).                                                                                           | no active dependants; void reason ≥ 5 chars                                      |

Void dependency rules, who may void, and time windows are in [access-and-audit.md](access-and-audit.md#audit-and-reversal-design).

---

## 8. Posting operations registry (what each Worker operation must include)

This is the answer to "which Worker operations must include which guard". After sealed posting there are **no
optional guard statements**: each operation below has a fixed **batch shape** (statements in order). The column
"If omitted" says what the database does when the Worker leaves a statement out. "Scenario" cites the prototype
#3 scenario (SQLite only; nothing run on D1; see [atomicity-demonstration.md](../atomicity-demonstration.md)).

Every batch also contains: the document-number bump and the idempotency key on the header (omitting the key
means a retry can post twice: class W, the Worker must always send it), and the `audit_log` row (class W: the
database does not know an audit row is owed). For every row below that updates or deletes an existing row the
audit statement is the **read-back audit statement** of §1 ("Status transitions and edits of existing rows: the
mandatory template"), placed last, so a missing target aborts the batch. Omitting any audit statement is
detected afterwards by the audit-completeness queries (integrity-audit.md section 11), not by the database. Rows 4, 5, 6, 8, 10 and 11 reverse allocations: each reversed allocation needs its own read-back `.reverse` audit row (section 1, "Several allocations reversed in one batch").

| #   | Operation                                               | Required statements, in order                                                                                                                                                                                                          | What the database enforces (class A)                                                                                                                             | If a statement is omitted                                                                            | Scenario                               |
| --- | ------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- | -------------------------------------- |
| 1   | Post customer sale                                      | number bump; insert sale `unsealed` **with its receipt columns if money is taken**; insert lines; **seal**; audit                                                                                                                      | lines present, totals, discounts, credit block or override counting the receipt, stock `CHECK`; the seal creates the payment, allocation, cash row and movements | **Seal omitted:** inert unsealed sale with **nothing else recorded**. **Lines omitted:** seal aborts | SL1-SL2, SL5, SL8-SL12b, SL15, US1-US7 |
| 2   | Post walk-in sale                                       | as 1, with `receipt_paisa` = the total (**required**)                                                                                                                                                                                  | as 1, plus `walk_in_not_paid_in_full`; the payment and its allocation are created by the seal                                                                    | **Receipt omitted or short:** seal aborts. **Seal omitted:** inert sale, nothing recorded            | SL6-SL7b, US1                          |
| 3   | Customer payment (not tied to a sale)                   | number bump; insert payment; allocation rows (manual or FIFO, optional); audit                                                                                                                                                         | cash row by trigger; allocation limits by `CHECK`; same customer and posted documents                                                                            | **Allocations omitted:** the amount stays unallocated credit (valid)                                 | V1-V5                                  |
| 4   | Reverse an allocation                                   | `UPDATE payment_allocations SET status='reversed' ...`; audit                                                                                                                                                                          | one-way `active -> reversed`; counters; walk-in allocations refused (`walk_in_allocation_fixed`)                                                                 | n/a                                                                                                  | V2, V8                                 |
| 5   | Void customer payment                                   | reverse each active allocation; `UPDATE customer_payments SET status='void'`; audit                                                                                                                                                    | refuses while allocations are active; cash reversal by trigger; refuses `return_credit` and walk-in payments                                                     | **Allocation reversal omitted:** void aborts `void_blocked_active_allocations`                       | V1-V5, R16b                            |
| 6   | Void customer sale                                      | reverse each active allocation; `UPDATE sales SET status='void'`; audit                                                                                                                                                                | refuses with active allocations or posted returns; reversal movements by trigger; unsealed sale can be abandoned                                                 | **Allocation reversal omitted:** aborts. Walk-in sale: one statement, cascade by trigger             | V6, V9-V11, R14, SL16                  |
| 7   | Post sale return                                        | number bump; insert return `unsealed`; insert lines (credit by rule R3); **seal**; audit                                                                                                                                               | all return checks, counters recomputed, restock movements, cash refund row, return-credit payment created by the seal                                            | **Seal omitted:** inert return (no stock, cash or credit). **Lines omitted:** seal aborts            | R1-R10, R16-R17b                       |
| 8   | Void sale return                                        | reverse allocations of its return-credit payment; `UPDATE sale_returns SET status='void'`; audit                                                                                                                                       | refuses with active allocations; voids the credit payment; reversal movements (stock `CHECK`); cash reversal; counters                                           | **Allocation reversal omitted:** aborts                                                              | R12-R13, R17c                          |
| 9   | Post purchase                                           | number bump; insert `unsealed`; lines; **seal**; then the optional supplier payment and its allocation (refused for an unsealed purchase); audit                                                                                       | lines present, totals, movements created                                                                                                                         | **Seal omitted:** inert purchase                                                                     | U1-U3                                  |
| 10  | Void purchase                                           | reverse allocations; `UPDATE purchases SET status='void'`; audit                                                                                                                                                                       | refuses with active allocations; reversal movements (stock `CHECK`)                                                                                              | **Allocation reversal omitted:** aborts                                                              | U4 (allocation rule: #2 S4-S5)         |
| 11  | Supplier payment and its void                           | number bump; insert payment; allocations; audit. Void: reverse allocations, then void                                                                                                                                                  | cash row and reversal by trigger; supplier match; counters                                                                                                       | as 3 and 5                                                                                           | #2 S1-S9 (not re-run in #3)            |
| 12  | Post production batch                                   | number bump; insert batch `unsealed`; usage rows; **seal**; audit                                                                                                                                                                      | at least one usage row, movements created, stock `CHECK`                                                                                                         | **Seal omitted:** inert batch. **Usage omitted:** seal aborts                                        | P1-P3                                  |
| 13  | Void production batch                                   | `UPDATE production_batches SET status='void'`; audit                                                                                                                                                                                   | reversal movements; stock `CHECK` refuses if the output was already used                                                                                         | n/a                                                                                                  | P4-P5                                  |
| 14  | Stock adjustment or opening stock                       | number bump; insert `unsealed`; lines; **seal**; audit                                                                                                                                                                                 | lines present; opening stock positive and once per location; movements created                                                                                   | **Seal omitted:** inert document                                                                     | A1-A6                                  |
| 15  | Stock transfer                                          | create `requested`; set dispatched quantities; `UPDATE status='dispatched'`; later set received quantities; `UPDATE status='received'`; **each status step and each line edit or delete is followed by the read-back audit statement** | state machine, completeness (`transfer_incomplete`), movements by trigger, transit conservation                                                                  | a skipped step aborts (`bad_state`, `transfer_incomplete`)                                           | #2 T1-T9 (not re-run in #3)            |
| 16  | Expense and its void                                    | number bump; insert expense; audit. Void: `UPDATE expenses SET status='void'`                                                                                                                                                          | cash row and exact reversal by trigger; immutable                                                                                                                | n/a                                                                                                  | X1-X8                                  |
| 17  | Cash opening balance, manual adjustment                 | insert `cash_transactions` row with a reason; audit                                                                                                                                                                                    | sign and reason rules; one opening per account                                                                                                                   | who may do it is class W                                                                             | (#2 C-series; no #3 scenario)          |
| 18  | Master data (customers, items, prices, users, settings) | normal inserts and updates; audit                                                                                                                                                                                                      | constraints, foreign keys, state rules                                                                                                                           | permissions, location scope, price correctness are class W                                           | n/a                                    |

### Former class B rules, where they are enforced now

| Former class B rule                                    | Mechanism now                                                            | Prototype scenario  |
| ------------------------------------------------------ | ------------------------------------------------------------------------ | ------------------- |
| Credit limit                                           | seal trigger, modes `block` / `warn` (section 4.7)                       | SL9-SL12b           |
| Walk-in sale paid at all                               | seal trigger `walk_in_not_paid_in_full`                                  | SL6-SL7b            |
| Header totals equal the lines                          | seal triggers (`total_mismatch`)                                         | SL2, U2             |
| At least one line                                      | seal triggers                                                            | SL1, U1, R1, A1, P1 |
| At least one production material row                   | seal trigger `production_no_materials`                                   | P1                  |
| Return credit totals                                   | seal trigger `return_total_mismatch`, `return_credit_mismatch`           | R3-R5               |
| "Expected status" before an update                     | state-machine triggers that also refuse same-status writes (`bad_state`) | SL5c, R13, V3, X6   |
| Return restock, adjustment and opening movements exist | created by `AFTER` seal triggers                                         | R17b, A4, A6        |

### Mandated batch-shape tests (specification for the implementation phase)

For each row 1 to 18 the implementation must include tests that (a) run the correct batch shape and check the
resulting rows, (b) run the batch with each required statement omitted in turn and check the result in the "If
omitted" column, and (c) for every operation, also run it with the audit statement omitted and check that the matching
audit-completeness query (integrity-audit.md section 11) returns 1, and run it in the forbidden guarded form
(where one exists) and check that the same queries report it; (d) run `reconcile` queries afterwards (zero unsealed documents, zero allocations to
unsealed sales, all counters and ledgers equal). The database half of these tests has now been **simulated** in prototype #3 by statement lists for registry rows 1-9, 12, 14 (adjustment only) and 16 (scenario ids WB1-WB54, plus SU1-SU23 for rows 9-11, in [atomicity-demonstration.md](../atomicity-demonstration.md)); rows 13 (void production as a batch shape), 15 (transfers), 17, 18 and opening stock are **not** simulated there, and rows 10 and 11 are covered only by the SU scenarios. The tests against the real Worker (which does not exist yet) are specified here and **not yet written**.
