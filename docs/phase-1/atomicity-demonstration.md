# Atomicity demonstration (three throwaway prototypes)

> **Historical: evidence about the superseded 45-table design.** Kept unchanged below. It does not test or prove anything about the 61-table draft of 24 December 2026. Table and column references are to [superseded/tables.md](superseded/tables.md).

**PROPOSAL — evidence, not implementation.** This appendix shows that the posting design in
[workflows.md §1](workflows.md#1-atomic-posting-pattern-d1) prevents partial posting **when every invariant
is enforced inside the batch**, and shows what goes wrong when it is not.

> **Read this first.** Prototypes #1 and #2 model the earlier guard design and are kept as history. The
> current rules are demonstrated by **prototype #3** (last section); where they differ, prototype #3 and
> [tables.md](tables.md) win.

## What was run, and what that does and does not prove

- Two small scratch programs (Python `sqlite3`, SQLite 3.53.1), each with a **reduced** schema. Prototype #1 (this section) covers batch atomicity; prototype #2 (the last section) covers the second correction pass. Prototype #1 describes: sales, lines, stock
  ledger and balances, customer payments, cash ledger, allocations, a transfer table, and the `batch_guard`
  table. It is **not** the real schema and **no SQL file or migration was added to the repository**; it
  lived outside the repo and is described here only through excerpts and results.
- `batch(statements)` emulates D1: it opens one transaction, runs the statements in order, and if **any**
  statement raises an error it rolls back **everything**. A statement that changes zero rows is **not**
  an error (this is also true of D1/SQLite). After each scenario the program compares row counts and
  stock with the state before; "NOTHING changed" means the whole database was identical.
- It demonstrates, **in SQLite only**, the logic of the design (constraints, triggers and guards inside one atomic
  unit). It does **not** show D1 behaviour: D1's SQLite build may differ (the prototype therefore uses one
  literal-message trigger per guard label), D1's request limits and error text were not exercised, and the
  concurrency test serialises writers with a SQLite file lock: whether D1 serialises writes the same way is
  **unverified**, and no SQLite concurrency result establishes D1 concurrency behaviour. The zero-row-`UPDATE` rule
  is SQLite behaviour that the design assumes for D1 (checklist D-2). **Re-run the equivalent tests on real D1 in
  the implementation phase; D1 compatibility is a mandatory gate before any migration.**
- **Evidence status:** all results here are SQLite evidence only; the complete 45-table design has never been run as
  one schema; checklist items D-1 to D-17 and R-1 remain unverified.

## The important point: a check after `db.batch()` cannot roll anything back

By the time `db.batch()` returns successfully, its transaction has **committed**. Inspecting the
returned `meta.changes` / `rows_written` afterwards can only _notice_ a problem; the statements are
already permanent, so the Worker would have to post compensating rows. This design therefore never
treats an after-the-fact count as a safeguard. Likewise a Worker "read, decide, then write" is a race.
Both appear below only as the **naive** cases (T1/T2) that the guarded design replaces.

A related trap was investigated in the tenth commit: a **zero-row `UPDATE`** (for example `... WHERE id = ? AND status = <expected>` that matches nothing) is not an error, so everything else in its batch commits. The safeguard is a statement **inside** the batch, not a count after it; see "Prototype #6" at the end of this file.

## Key parts of the prototype schema (excerpts)

Guards: one trigger per literal label. The guard inserts a row only when the rule is **violated**.

```sql
CREATE TABLE batch_guard(label TEXT NOT NULL);
CREATE TRIGGER g_credit  BEFORE INSERT ON batch_guard WHEN NEW.label='credit_limit_exceeded'     BEGIN SELECT RAISE(ABORT,'credit_limit_exceeded'); END;
CREATE TRIGGER g_walkin  BEFORE INSERT ON batch_guard WHEN NEW.label='walk_in_not_paid_in_full'  BEGIN SELECT RAISE(ABORT,'walk_in_not_paid_in_full'); END;
CREATE TRIGGER g_total   BEFORE INSERT ON batch_guard WHEN NEW.label='total_mismatch'            BEGIN SELECT RAISE(ABORT,'total_mismatch'); END;
CREATE TRIGGER g_state   BEFORE INSERT ON batch_guard WHEN NEW.label='bad_state'                 BEGIN SELECT RAISE(ABORT,'bad_state'); END;
```

Stock: balances are changed only by a trigger on the ledger, floor at zero, and direct edits are refused.

```sql
CREATE TABLE stock_balances(location_id TEXT NOT NULL, item_id TEXT NOT NULL, bucket TEXT NOT NULL,
  quantity_milli INTEGER NOT NULL CHECK(quantity_milli>=0), last_movement_id TEXT NOT NULL, PRIMARY KEY(location_id,item_id,bucket));
CREATE TABLE stock_movements(id TEXT NOT NULL PRIMARY KEY, location_id TEXT NOT NULL, item_id TEXT NOT NULL,
  bucket TEXT NOT NULL, movement_type TEXT NOT NULL, quantity_milli INTEGER NOT NULL CHECK(quantity_milli<>0),
  sale_item_id TEXT REFERENCES sale_items(id), reverses_movement_id TEXT UNIQUE REFERENCES stock_movements(id));
CREATE UNIQUE INDEX ux_mov_sale ON stock_movements(sale_item_id, movement_type)
  WHERE reverses_movement_id IS NULL AND sale_item_id IS NOT NULL;
CREATE TRIGGER trg_mov_balance AFTER INSERT ON stock_movements BEGIN
  INSERT OR IGNORE INTO stock_balances VALUES(NEW.location_id,NEW.item_id,NEW.bucket,0,NEW.id);
  UPDATE stock_balances SET quantity_milli=quantity_milli+NEW.quantity_milli, last_movement_id=NEW.id
   WHERE location_id=NEW.location_id AND item_id=NEW.item_id AND bucket=NEW.bucket;
END;
-- AUTO-LEDGER: a sale line cannot exist without its stock issue (id reused from the line)
CREATE TRIGGER trg_bal_guard BEFORE UPDATE ON stock_balances WHEN NOT (
  NEW.quantity_milli-OLD.quantity_milli = COALESCE((SELECT quantity_milli FROM stock_movements WHERE id=NEW.last_movement_id
    AND location_id=NEW.location_id AND item_id=NEW.item_id AND bucket=NEW.bucket),0)
  AND (NEW.last_movement_id<>OLD.last_movement_id OR OLD.quantity_milli=0))
  BEGIN SELECT RAISE(ABORT,'balance_written_outside_ledger'); END;
CREATE TRIGGER trg_sale_item_issue AFTER INSERT ON sale_items BEGIN
  INSERT INTO stock_movements(id,location_id,item_id,bucket,movement_type,quantity_milli,sale_item_id)
  SELECT NEW.id, s.location_id, NEW.item_id,'on_hand','sale_issue',-NEW.qty_milli,NEW.id FROM sales s WHERE s.id=NEW.sale_id;
END;

```

Payments: the cash row is created by trigger, allocations are validated by triggers, over-settlement and
over-allocation are `CHECK`s on the counters, voids are refused by triggers while dependents exist.

```sql
CREATE TABLE customer_payments(id TEXT NOT NULL PRIMARY KEY, location_id TEXT NOT NULL, customer_id TEXT REFERENCES customers(id),
  amount_paisa INTEGER NOT NULL CHECK(amount_paisa>0),
  unallocated_paisa INTEGER NOT NULL CHECK(unallocated_paisa BETWEEN 0 AND amount_paisa),
  method TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'posted' CHECK(status IN('posted','void')),
  idempotency_key TEXT NOT NULL UNIQUE);
CREATE TABLE cash_transactions(id TEXT NOT NULL PRIMARY KEY, location_id TEXT NOT NULL, amount_paisa INTEGER NOT NULL CHECK(amount_paisa<>0),
  customer_payment_id TEXT NOT NULL REFERENCES customer_payments(id), reverses_transaction_id TEXT UNIQUE);
CREATE UNIQUE INDEX ux_cash_payment ON cash_transactions(customer_payment_id) WHERE reverses_transaction_id IS NULL;
-- AUTO-LEDGER: a payment cannot exist without its cash row; the row is derived from the payment, so it cannot disagree
CREATE TRIGGER trg_pay_new BEFORE INSERT ON customer_payments WHEN NEW.unallocated_paisa<>NEW.amount_paisa
  BEGIN SELECT RAISE(ABORT,'new_payment_must_be_fully_unallocated'); END;
CREATE TRIGGER trg_pay_cash AFTER INSERT ON customer_payments WHEN NEW.method<>'return_credit' BEGIN
  INSERT INTO cash_transactions VALUES(NEW.id,NEW.location_id,NEW.amount_paisa,NEW.id,NULL); END;

CREATE TABLE payment_allocations(id TEXT NOT NULL PRIMARY KEY, customer_payment_id TEXT NOT NULL REFERENCES customer_payments(id),
  sale_id TEXT NOT NULL REFERENCES sales(id), amount_paisa INTEGER NOT NULL CHECK(amount_paisa>0),
  status TEXT NOT NULL DEFAULT 'active' CHECK(status IN('active','reversed')));
CREATE UNIQUE INDEX ux_alloc ON payment_allocations(customer_payment_id,sale_id) WHERE status='active';
CREATE TRIGGER trg_alloc_check BEFORE INSERT ON payment_allocations BEGIN
  SELECT RAISE(ABORT,'allocation_requires_posted_same_customer_documents') WHERE NOT EXISTS (
    SELECT 1 FROM customer_payments p JOIN sales s ON s.id=NEW.sale_id
    WHERE p.id=NEW.customer_payment_id AND p.status='posted' AND s.status='posted' AND p.customer_id IS s.customer_id); END;
CREATE TRIGGER trg_alloc_ins AFTER INSERT ON payment_allocations BEGIN
  UPDATE sales SET paid_paisa=paid_paisa+NEW.amount_paisa WHERE id=NEW.sale_id;
  UPDATE customer_payments SET unallocated_paisa=unallocated_paisa-NEW.amount_paisa WHERE id=NEW.customer_payment_id; END;
CREATE TRIGGER trg_alloc_rev AFTER UPDATE OF status ON payment_allocations WHEN OLD.status='active' AND NEW.status='reversed' BEGIN
  UPDATE sales SET paid_paisa=paid_paisa-OLD.amount_paisa WHERE id=OLD.sale_id;
  UPDATE customer_payments SET unallocated_paisa=unallocated_paisa+OLD.amount_paisa WHERE id=OLD.customer_payment_id; END;

-- VOID DEPENDENCY RULES live in the database, not in a pre-check by the API
CREATE TRIGGER trg_void_sale_dep BEFORE UPDATE OF status ON sales WHEN NEW.status='void' AND OLD.status='posted'
  AND EXISTS(SELECT 1 FROM payment_allocations WHERE sale_id=OLD.id AND status='active')
  BEGIN SELECT RAISE(ABORT,'void_blocked_active_allocations'); END;
CREATE TRIGGER trg_void_pay_dep BEFORE UPDATE OF status ON customer_payments WHEN NEW.status='void' AND OLD.status='posted'
  AND EXISTS(SELECT 1 FROM payment_allocations WHERE customer_payment_id=OLD.id AND status='active')
  BEGIN SELECT RAISE(ABORT,'void_blocked_active_allocations'); END;
CREATE TRIGGER trg_sale_oneway BEFORE UPDATE ON sales WHEN OLD.status='void' OR NEW.total_paisa<>OLD.total_paisa
  OR NEW.doc_no<>OLD.doc_no OR NEW.customer_id IS NOT OLD.customer_id OR NEW.location_id<>OLD.location_id
  BEGIN SELECT RAISE(ABORT,'posted_document_immutable'); END;
CREATE TRIGGER trg_sale_nodelete BEFORE DELETE ON sales BEGIN SELECT RAISE(ABORT,'posted_document_immutable'); END;
CREATE TRIGGER trg_sale_void_ledger AFTER UPDATE OF status ON sales WHEN NEW.status='void' AND OLD.status='posted' BEGIN
  INSERT INTO stock_movements(id,location_id,item_id,bucket,movement_type,quantity_milli,sale_item_id,reverses_movement_id)
  SELECT substr(upper(hex(randomblob(16))),1,26),location_id,item_id,bucket,'reversal',-quantity_milli,sale_item_id,id
  FROM stock_movements WHERE reverses_movement_id IS NULL AND sale_item_id IN (SELECT id FROM sale_items WHERE sale_id=NEW.id); END;

```

## Results (captured output)

```text
Start: {'document_sequences': 1, 'sales': 0, 'sale_items': 0, 'stock_movements': 1, 'customer_payments': 0, 'cash_transactions': 0, 'payment_allocations': 0, 'transfer_moves': 0, 'next_sale_no': 1, 'stock': 5000}

[S1 happy path: credit sale of 2.000 units (Rs 400.00)]
  result : COMMITTED
  changed: {'sales': (0, 1), 'sale_items': (0, 1), 'stock_movements': (1, 2), 'next_sale_no': (1, 2), 'stock': (5000, 3000)}

[S2 OVERSELL: 4.000 units but only 3.000 left -> stock CHECK fires inside the trigger]
  result : ROLLED BACK -> CHECK constraint failed: quantity_milli>=0
  changed: NOTHING (identical to before)

[S3 RETRY / double-click: same idempotency key as S1]
  result : ROLLED BACK -> UNIQUE constraint failed: sales.idempotency_key
  changed: NOTHING (identical to before)

[S4 CREDIT LIMIT: customer C1 limit Rs 1,000.00; this sale pushes balance to Rs 1,400.00 (post-insert guard)]
  result : ROLLED BACK -> credit_limit_exceeded
  changed: NOTHING (identical to before)

[S5 credit not allowed for C2]
  result : ROLLED BACK -> credit_limit_exceeded
  changed: NOTHING (identical to before)

[S6 WALK-IN underpaid (customer NULL, pays 1.00 of 10.00)]
  result : ROLLED BACK -> walk_in_not_paid_in_full
  changed: NOTHING (identical to before)

[S6b WALK-IN paid in full -> commits]
  result : COMMITTED
  changed: {'sales': (1, 2), 'sale_items': (1, 2), 'stock_movements': (2, 3), 'customer_payments': (0, 1), 'cash_transactions': (0, 1), 'payment_allocations': (0, 1), 'next_sale_no': (2, 3), 'stock': (3000, 2500)}

[S7 header total (999) differs from sum of lines (400)]
  result : ROLLED BACK -> total_mismatch
  changed: NOTHING (identical to before)

[P1 payment of Rs 150.00 at ANOTHER location (L2): payment + auto cash row only]
  result : COMMITTED
  changed: {'customer_payments': (1, 2), 'cash_transactions': (1, 2)}

[P2 OVER-ALLOCATE: allocate Rs 200.00 from a Rs 150.00 payment -> unallocated CHECK fails]
  result : ROLLED BACK -> CHECK constraint failed: unallocated_paisa BETWEEN 0 AND amount_paisa
  changed: NOTHING (identical to before)

[P3 OVER-SETTLE invoice: S1 is Rs 400.00; two different payments try to settle Rs 300.00 each]
  result : ROLLED BACK -> CHECK constraint failed: paid_paisa>=0 AND credited_paisa>=0 AND paid_paisa+credited_paisa<=total_paisa
  changed: NOTHING (identical to before)

[B1 buggy code edits a stock balance directly (no ledger row) -> refused]
  result : ROLLED BACK -> balance_written_outside_ledger
  changed: NOTHING (identical to before)

[P4 allocate Rs 150.00 of P1 to S1 (cross-location) -> commits]
  result : COMMITTED
  changed: {'payment_allocations': (1, 2)}

[V1 VOID S1 while it has an active allocation -> trigger refuses (no API pre-check involved)]
  result : ROLLED BACK -> void_blocked_active_allocations
  changed: NOTHING (identical to before)

[V2 reverse allocation THEN void sale, one batch -> commits; stock restored by reversal rows]
  result : COMMITTED
  changed: {'stock_movements': (3, 4), 'stock': (2500, 4500)}

[V3 void the SAME sale again -> refused (one-way)]
  result : ROLLED BACK -> posted_document_immutable
  changed: NOTHING (identical to before)

[V4 DELETE a posted sale -> refused]
  result : ROLLED BACK -> posted_document_immutable
  changed: NOTHING (identical to before)

[V5 edit a posted total -> refused]
  result : ROLLED BACK -> posted_document_immutable
  changed: NOTHING (identical to before)

[T1 NAIVE dispatch (first time)]
  result : COMMITTED
  changed: {'transfer_moves': (0, 1)}

[T2 NAIVE dispatch AGAIN: UPDATE touches 0 rows but that is NOT an error -> the movement is posted twice (the bug)]
  result : COMMITTED
  changed: {'transfer_moves': (1, 2)}

[T3 GUARDED dispatch (precondition guard first)]
  result : COMMITTED
  changed: {'transfer_moves': (0, 1)}

[T4 GUARDED dispatch AGAIN -> guard aborts the whole batch, nothing posted twice]
  result : ROLLED BACK -> bad_state
  changed: NOTHING (identical to before)

[T5 changes() guard placed IMMEDIATELY after the UPDATE (first time)]
  result : COMMITTED
  changed: {'transfer_moves': (0, 1)}

[T6 same again -> changes()=0 -> aborts]
  result : ROLLED BACK -> bad_state
  changed: NOTHING (identical to before)

--- FIFO allocation: invoices A=300.00 B=500.00 C=400.00, payment 600.00 ---
  pool too short (1 id, 2 invoices needed): ROLLED BACK -> NOT NULL constraint failed: payment_allocations.id
  payments/allocations after failed attempt: 0 0
  pool of 5 ids: COMMITTED
  allocations: [('A', 30000), ('B', 30000)] | paid: [('A', 30000), ('B', 30000), ('C', 0)] | unallocated: (0,)

--- CONCURRENCY: two Operators sell the LAST 1.000 unit at the same moment ---
   {'CA': 'COMMITTED', 'CB': 'ROLLED BACK -> CHECK constraint failed: quantity_milli>=0'}
   sales: [('CA', 'INV-000001')] | stock: (0,)

--- LEDGER INVARIANTS after all scenarios ---
   balance != sum(movements) rows: 0
   sales.paid != sum(active allocations): 0
   main db: payments.unallocated != amount-allocated: 0
```

## What each result shows

| Scenario | Failure injected                                                                                                                                                 | Mechanism that stopped it (inside the batch)               | Outcome                                                        |
| -------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------- | -------------------------------------------------------------- |
| S1       | none (happy path)                                                                                                                                                | n/a                                                        | Sale, line, stock movement, number, stock all change together  |
| S2       | Oversell                                                                                                                                                         | `CHECK (quantity_milli >= 0)` fires in the balance trigger | Sale header, line, number bump all rolled back                 |
| S3       | Retry with the same idempotency key                                                                                                                              | `UNIQUE (idempotency_key)`                                 | Nothing changes, **no gap in the number sequence**             |
| S4, S5   | Credit limit exceeded / credit not allowed                                                                                                                       | Postcondition guard `credit_limit_exceeded`                | Everything including stock rolled back                         |
| S6       | Walk-in not paid in full                                                                                                                                         | Guard `walk_in_not_paid_in_full`                           | Everything rolled back                                         |
| S6b      | Walk-in paid in full                                                                                                                                             | n/a                                                        | Sale, payment, cash row, allocation, stock all commit together |
| S7       | Header total differs from the lines                                                                                                                              | Guard `total_mismatch`                                     | Everything rolled back                                         |
| P1       | Payment at another location                                                                                                                                      | Auto-ledger trigger creates the matching cash row          | Payment and cash row commit together                           |
| P2       | Allocate more than the payment holds                                                                                                                             | `CHECK (unallocated_paisa BETWEEN 0 AND amount_paisa)`     | Nothing changes                                                |
| P3       | Two payments both settle the same invoice beyond its total                                                                                                       | `CHECK (paid + credited <= total)`                         | Second allocation fails, whole batch rolled back               |
| B1       | Buggy code edits a stock balance directly                                                                                                                        | Balance-write trigger (must match a ledger row)            | Nothing changes                                                |
| P4       | Valid cross-location allocation                                                                                                                                  | n/a                                                        | Commits                                                        |
| V1       | Void a sale with an active allocation                                                                                                                            | Void-dependency trigger (not an API pre-check)             | Nothing changes                                                |
| V2       | Reverse allocation, then void, in one batch                                                                                                                      | n/a                                                        | Reversal movements restore stock; commits                      |
| V3-V5    | Void twice, delete, or edit a posted sale                                                                                                                        | Immutability triggers                                      | Nothing changes                                                |
| T1, T2   | **Naive** dispatch: `UPDATE ... WHERE status='draft'` then insert (prototype #1 used a placeholder status; the real status is `requested`, used in prototype #2) | **None**: a zero-row update is not an error                | **BUG: the movement is posted twice**                          |
| T3, T4   | Guarded dispatch with a precondition guard first                                                                                                                 | Guard `bad_state`                                          | Second attempt rolls back; nothing duplicated                  |
| T5, T6   | `changes()` guard placed immediately after the `UPDATE`                                                                                                          | Guard `bad_state`                                          | Same result; valid only if nothing runs between                |
| FIFO     | Spare-ID pool too short for the allocation rows                                                                                                                  | `NOT NULL` on the new row's `id`                           | Payment and allocations all rolled back (0 and 0 rows)         |
| Race     | Two Operators sell the last unit at the same time                                                                                                                | Writes are serialised; the second hits the stock `CHECK`   | One sale, one clean error, stock 0, never negative             |
| Ledger   | After all of the above                                                                                                                                           | Reconciliation queries                                     | 0 violating rows for all three invariants                      |

> **Status note (eleventh commit, RV-1).** Rows T1-T6 are the history of prototypes #1 and #2. "Guarded" in T3-T6
> means a `batch_guard` precondition or a `changes()` guard that aborts inside the batch; it is **not** the
> guarded `UPDATE ... AND status = ?` that prototype #6 shows to be unsafe. In v1 neither guard style is used for
> a status change: the mandatory template is the **unguarded** `UPDATE ... WHERE id = ?`, the state-machine
> trigger, and the **read-back audit statement** ([workflows.md](workflows.md) section 1, "Status transitions
> and edits of existing rows: the mandatory template"). The transcript below is kept unchanged as evidence.

## Lessons carried into the design

1. Anything that must hold is a constraint, a trigger or a guard **in the batch**. After-the-fact checks
   are monitoring only.
2. Zero rows is success to SQLite (the T1/T2 bug), so a status change must not rely on an `UPDATE ... WHERE
<expected state>` alone. _Corrected in the eleventh commit:_ the earlier wording said such an update "needs
   a guard"; v1 instead sends the **unguarded** update, lets the state-machine trigger decide, and ends the
   batch with the read-back audit statement (workflows.md section 1).
3. The Worker supplies spare ids for rows that SQL will insert; too few makes the batch fail loudly
   instead of posting a partial allocation.
4. The database cannot force a client to use a batch at all; the Worker must be the only writer, and
   reconciliation queries detect drift (see the limitations in workflows.md §1).
5. Earlier iterations of this prototype exposed three defects in the **prototype itself**, all fixed: a
   `TEXT PRIMARY KEY` without `NOT NULL` let a `NULL` id through (SQLite quirk: so every primary key in the
   real schema must also say `NOT NULL`, which `tables.md` states); the stock upsert used a syntax the
   balance trigger could not combine with the write guard; and the test seeded opening stock directly into
   `stock_balances`, bypassing the ledger, which the reconciliation query correctly flagged (so opening
   stock is always an `opening_balance` ledger movement).

## Prototype #2 (second correction pass)

Run: SQLite 3.53.1, same D1-style batch emulation (one transaction; any error rolls back everything; a
zero-row statement is not an error). **50 scenarios, all behaved as expected.** The reduced schema is
about 400 lines and is **not** in the repository.

Three of the mechanisms, as excerpts (the second hides the full sum expression for length):

Stock balances: valid only if equal to the ledger, never deletable, written only by the movement trigger.

```sql
CREATE TRIGGER bal_ins BEFORE INSERT ON stock_balances BEGIN
  SELECT CASE WHEN NEW.quantity_milli IS NOT <ledger sum for the key>
     OR NEW.last_movement_id IS NOT (SELECT id FROM stock_movements WHERE location_id=NEW.location_id AND item_id=NEW.item_id AND bucket=NEW.bucket ORDER BY rowid DESC LIMIT 1)
   THEN RAISE(ABORT,'balance_not_from_ledger') END;
END;
CREATE TRIGGER bal_upd BEFORE UPDATE ON stock_balances BEGIN
  SELECT CASE WHEN NEW.location_id<>OLD.location_id OR NEW.item_id<>OLD.item_id OR NEW.bucket<>OLD.bucket
     OR NEW.quantity_milli IS NOT <ledger sum for the key>
     OR NEW.last_movement_id IS NOT (SELECT id FROM stock_movements WHERE location_id=NEW.location_id AND item_id=NEW.item_id AND bucket=NEW.bucket ORDER BY rowid DESC LIMIT 1)
   THEN RAISE(ABORT,'balance_not_from_ledger') END;
END;
CREATE TRIGGER bal_del BEFORE DELETE ON stock_balances BEGIN SELECT RAISE(ABORT,'balance_delete_forbidden'); END;
CREATE TRIGGER mov_nochange BEFORE UPDATE ON stock_movements BEGIN SELECT RAISE(ABORT,'ledger_append_only'); END;
CREATE TRIGGER mov_nodelete BEFORE DELETE ON stock_movements BEGIN SELECT RAISE(ABORT,'ledger_append_only'); END;
```

Counters: a counter may only hold the value derived from its source rows.

```sql
CREATE TRIGGER s_ins BEFORE INSERT ON sales WHEN NEW.paid_paisa<>0 OR NEW.credited_paisa<>0 BEGIN SELECT RAISE(ABORT,'counter_forged'); END;
CREATE TRIGGER s_upd BEFORE UPDATE OF paid_paisa,credited_paisa ON sales BEGIN
  SELECT CASE WHEN NEW.paid_paisa IS NOT (SELECT COALESCE(SUM(amount_paisa),0) FROM payment_allocations WHERE sale_id=NEW.id AND status='active')
     OR NEW.credited_paisa IS NOT (SELECT COALESCE(SUM(credit_to_invoice_paisa),0) FROM sale_returns WHERE sale_id=NEW.id AND status='posted')
   THEN RAISE(ABORT,'counter_forged') END;
END;
CREATE TRIGGER cp_ins BEFORE INSERT ON customer_payments WHEN NEW.unallocated_paisa<>NEW.amount_paisa BEGIN SELECT RAISE(ABORT,'counter_forged'); END;
```

Walk-in payments: bound to one sale by column and trigger; the allocation is created by trigger.

```sql
CREATE TRIGGER cp_walk BEFORE INSERT ON customer_payments WHEN NEW.customer_id IS NULL BEGIN
  SELECT CASE WHEN NEW.method='return_credit' OR NOT EXISTS(SELECT 1 FROM sales s WHERE s.id=NEW.walk_in_sale_id AND s.customer_id IS NULL AND s.status='posted' AND s.total_paisa=NEW.amount_paisa AND s.location_id=NEW.location_id)
   THEN RAISE(ABORT,'walk_in_payment_mismatch') END;
END;
CREATE TRIGGER cp_walk_alloc AFTER INSERT ON customer_payments WHEN NEW.customer_id IS NULL BEGIN
  INSERT INTO payment_allocations(id,customer_payment_id,sale_id,amount_paisa) VALUES({RID},NEW.id,NEW.walk_in_sale_id,NEW.amount_paisa);
END;
CREATE TRIGGER cp_cash AFTER INSERT ON customer_payments WHEN NEW.method<>'return_credit' BEGIN
```

### Captured output

```text
== stock_balances protection ==
[B1 direct INSERT of a fake balance] expect=fail: PASS  ROLLED BACK -> balance_not_from_ledger
[B2 direct UPDATE of a balance] expect=balance_not_from_ledger: PASS  ROLLED BACK -> balance_not_from_ledger
[B3 direct DELETE of a balance] expect=balance_delete_forbidden: PASS  ROLLED BACK -> balance_delete_forbidden
[B4 replay an old movement's quantity (UPDATE +10000 again)] expect=balance_not_from_ledger: PASS  ROLLED BACK -> balance_not_from_ledger
[B5 forge a movement row directly with wrong source] expect=movement_inconsistent: PASS  ROLLED BACK -> movement_inconsistent
[B6 edit / delete the ledger] expect=ledger_append_only: PASS  ROLLED BACK -> ledger_append_only
[B6b delete ledger row] expect=ledger_append_only: PASS  ROLLED BACK -> ledger_append_only
   TILE at LA = 10000

== sales & supplier counters ==
[C1 forge sales.paid_paisa] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[C2 forge sales.credited_paisa] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[C3 forge customer_payments.unallocated] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[C4 insert sale with paid already set] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[C5 forge purchases.paid_paisa] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[C6 forge supplier_payments.unallocated] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[C7 legitimate allocation] expect=ok: PASS  COMMITTED
[C8 over-settle invoice with second payment] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: paid_paisa>=0 AND credited_paisa>=0 AND paid_paisa+credited_paisa<=total_paisa
[C9 edit allocation amount] expect=allocation_immutable: PASS  ROLLED BACK -> allocation_immutable
[C10 reverse allocation (legit)] expect=ok: PASS  COMMITTED
   sale paid: (0,) payment unalloc: (15000,)

== walk-in ==
[W1 walk-in payment, correct amount -> auto allocation] expect=ok: PASS  COMMITTED
   W1 paid: (5000,) WP1 unalloc: (0,)
[W2 walk-in payment with wrong amount] expect=walk_in_payment_mismatch: PASS  ROLLED BACK -> walk_in_payment_mismatch
[W3 walk-in payment pointed at a customer sale] expect=walk_in_payment_mismatch: PASS  ROLLED BACK -> walk_in_payment_mismatch
[W4 second payment for the same walk-in sale] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: customer_payments.walk_in_sale_id
[W5 manual allocation of walk-in payment WP1 to another walk-in sale W2 (same total)] expect=fail: PASS  ROLLED BACK -> allocation_not_allowed
[W5b payment with customer AND walk-in sale id] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: (customer_id IS NULL)=(walk_in_sale_id IS NOT NULL)
[W6 walk-in sale with NO payment and NO guard (Worker forgot)] expect=ok: PASS  COMMITTED
[W7 same, WITH the batch guard] expect=walk_in_not_paid_in_full: PASS  ROLLED BACK -> walk_in_not_paid_in_full

== transfers ==
[T1 dispatch without dispatched qty] expect=transfer_incomplete: PASS  ROLLED BACK -> transfer_incomplete
[T2 dispatch properly] expect=ok: PASS  COMMITTED
   LA on_hand 5000 LB in_transit 3000
[T3 repeat dispatch] expect=bad_state: PASS  ROLLED BACK -> bad_state
[T4 rogue duplicate dispatch movement] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: stock_movements.transfer_item_id, stock_movements.movement_type
[T5 rogue movement with wrong quantity] expect=movement_inconsistent: PASS  ROLLED BACK -> movement_inconsistent
[T6 change dispatched qty after dispatch] expect=transfer_item_immutable: PASS  ROLLED BACK -> transfer_item_immutable
[T7 receive with good+damaged+short != dispatched] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: received_qty_milli IS NULL OR received_qty_milli+COALESCE(damaged_qty_milli,0)+COALESCE(short_qty_milli,0)=dispatched_qty_milli
[T8 receive 2850 good, 100 damaged, 50 short] expect=ok: PASS  COMMITTED
   LB on_hand 2850 LB in_transit 0 (must be 0)
   before cancel: LA 4000 LB transit 1000
[T9 cancel in transit -> reversal rows] expect=ok: PASS  COMMITTED
   after cancel: LA 5000 LB transit 0

== production ==
[P1 batch + usage (actual 1200, wastage 200) + good output 800] expect=ok: PASS  COMMITTED
   movements of PB1: [('production_output', 800), ('production_consume', -1000), ('production_wastage', -200)]
[P2 rogue extra consume movement] expect=fail: PASS  ROLLED BACK -> movement_inconsistent
[P3 batch with no materials, no guard (Worker forgot)] expect=ok: PASS  COMMITTED
[P3b same with guard] expect=production_no_materials: PASS  ROLLED BACK -> production_no_materials
[P4 edit posted usage] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[P5 void batch -> reversals] expect=ok: PASS  COMMITTED
   TILE LA 5100 CEMENT LA 51000
[P6 void batch after its output was sold] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: quantity_milli>=0

== supplier side ==
   supplier payment cash row: [(-50000,)]
[S1 allocation to another supplier's purchase] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
[S2 over-allocate beyond the payment] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: unallocated_paisa BETWEEN 0 AND amount_paisa
[S3 allocate 50000 (legit)] expect=ok: PASS  COMMITTED
   PU1 paid (50000,) SP1 unalloc (0,)
[S4 void purchase with active allocation] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[S5 void supplier payment with active allocation] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[S6 reverse allocation, void payment -> cash reversal] expect=ok: PASS  COMMITTED
   SP1 cash rows: [(-50000, 0), (50000, 1)]
[S7 void the payment twice] expect=bad_state: PASS  ROLLED BACK -> bad_state
[S8 void purchase after its stock was used (would go negative)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: quantity_milli>=0
   CEMENT LA 500
[S9 hand-made cash row duplicating the auto row (and with the wrong amount)] expect=fail: PASS  ROLLED BACK -> cash_row_inconsistent
   supplier SUP1 balance (posted purchases - posted payments): 90000

== reconciliation ==
   balance != SUM(ledger): 0
   ledger keys without a balance row: 0
   in_transit != open transfers: 0
   sales.paid != SUM(active allocations): 0
   purchases.paid != SUM(active allocations): 0
   transfer items not fully accounted: 0
   walk-in sales not fully paid (guard-class, expected here: W6/W9 unpaid): 2
   production batches without material rows (guard-class, expected: PB2, PB4): 2

SUMMARY: 50 scenarios, 50 as expected, unexpected: []
```

### What this run proves, and what it does not

| Area                                  | Scenarios     | Result                                                                                                                                                                                                                                                                         | Class |
| ------------------------------------- | ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----- |
| `stock_balances` insert/update/delete | B1-B4         | Fake row, direct update, delete and replayed increment all rejected; the earlier hole (direct INSERT/DELETE accepted) is closed                                                                                                                                                | A     |
| Ledger forgery / edit                 | B5, B6, B6b   | A movement not matching a source row, and any edit or delete of the ledger, rejected                                                                                                                                                                                           | A     |
| Counters                              | C1-C6, C9     | Forged `sales.paid/credited`, `customer_payments.unallocated`, `purchases.paid`, `supplier_payments.unallocated`, a sale inserted with `paid` set, an edited allocation: all rejected                                                                                          | A     |
| Counters, legitimate paths            | C7, C10, C8   | Allocation and reversal update counters correctly; a second payment cannot over-settle an invoice (`CHECK`)                                                                                                                                                                    | A     |
| Walk-in                               | W1-W5b        | Exact payment settles its own sale (allocation created by trigger); wrong amount, customer sale, second payment, reallocation to another walk-in sale, and a payment carrying both a customer and a sale id: all rejected                                                      | A     |
| Walk-in sale paid at all              | W6 vs W7      | **Posts without any payment when the guard is omitted (W6)**; aborts when the guard is included (W7)                                                                                                                                                                           | **B** |
| Transfers                             | T1-T9         | Incomplete dispatch refused; dispatch/receive create exactly the specified movements; repeat refused by the state machine; rogue duplicate and wrong-quantity movements refused; item quantities write-once; 2850/100/50 receive leaves in-transit at 0; cancel restores stock | A     |
| Production                            | P1-P2, P4-P6  | Output, consume and wastage movements created and exact; rogue extra consume refused; usage immutable; void reverses; void after the output was sold refused (stock `CHECK`)                                                                                                   | A     |
| Production completeness               | P3 vs P3b     | **A batch with no material rows posts when the guard is omitted (P3)**; aborts with it (P3b)                                                                                                                                                                                   | **B** |
| Supplier side                         | S1-S9         | Cross-supplier allocation, over-allocation, void with active allocation (purchase and payment), double void refused; payment void writes the cash reversal; purchase void after stock use refused; duplicate hand-made cash row refused                                        | A     |
| Reconciliation                        | final queries | Balance vs ledger, purchases/sales vs allocations, transfer accounting: 0 violations. The two class-B counts (unpaid walk-in sales, batches without materials) are **2 and 2, exactly the rows created by W6 and P3/P4**                                                       | C     |

**Not tested in either prototype** (specified only): `sale_return_restock`, adjustment and opening-stock
movements and their exactness rules; sale returns and `returned_credit_paisa`; `credit_limit` interplay with
counters; the `expenses` and cash-refund cash rows; location-operational triggers; `+V` immutability on every
document type; unit conversions; the `(location, item)` index performance; two writers racing on the
**counter** triggers (the single-writer serialisation was only exercised in prototype #1).

**Not verified against Cloudflare D1** (nothing was run on D1): SQLite build and `RAISE` support, how the
error text reaches the Worker, trigger firing order and nesting limits, migrations containing trigger bodies,
composite foreign keys in batches, whether trigger-fired writes count towards per-invocation limits, and the
cost of the recomputed sums at real volumes. The prototype foreign keys were on (`PRAGMA foreign_keys=ON`);
D1's own foreign-key behaviour was not checked.

---

## Prototype #3 (third pass: sealed posting, returns, voids, concurrency, rounding)

Prototype #3 first ran 98 scenarios; a review then found that an unsealed sale could still hold an allocated payment, the design was changed (the seal creates the receipt) and the prototype had 108 scenarios. A further review asked for three outstanding test groups (receipt fields, unsealed-purchase and supplier-payment ordering, incomplete and mis-ordered Worker batches); they were added and the prototype now has **240 scenarios** (108 earlier + 46 RC + 27 SU + 59 WB), and now also models supplier payments, supplier allocations, `cash_accounts` and the receipt method, account and reference. Prototypes #1 and #2 above model the **earlier guard design** (class B guards, `rowid` ordering, a bare opening
row, `draft` for transfers). Where they disagree with prototype #3, prototype #3 and the current tables.md win.
Prototype #3 replaces the guard rules; it did **not** re-run transfers (still covered by #2). Supplier payments are now modelled in #3 (group 2) in the sealed-purchase form.
Everything was run on SQLite 3.53.1 with the same D1-style batch emulation (one transaction, any error rolls back
everything, a zero-row statement is not an error). The schema is reduced (it models the columns each rule
needs, using the real `business_settings(id, setting_key, location_id, value_json)` shape) and is **not** in the
repository. **Nothing here ran on D1.**

### The seal trigger, as run (sales; excerpt, the long credit expression is shortened)

```sql
CREATE TRIGGER s_state BEFORE UPDATE OF status ON sales
 WHEN NOT((OLD.status='unsealed' AND NEW.status IN('posted','void')) OR (OLD.status='posted' AND NEW.status='void'))
 BEGIN SELECT RAISE(ABORT,'bad_state'); END;                      -- same-status writes abort too
CREATE TRIGGER s_seal BEFORE UPDATE OF status ON sales WHEN OLD.status='unsealed' AND NEW.status='posted' BEGIN
  SELECT CASE
   WHEN NEW.sale_type='sale' AND NOT EXISTS(SELECT 1 FROM sale_items WHERE sale_id=NEW.id) THEN RAISE(ABORT,'sale_has_no_lines')
   WHEN NEW.sale_type='opening_balance' AND EXISTS(SELECT 1 FROM sale_items WHERE sale_id=NEW.id) THEN RAISE(ABORT,'opening_balance_has_lines')
   WHEN NEW.sale_type='sale' AND (NEW.subtotal_paisa<>(SELECT SUM(line_total_paisa+line_discount_paisa) FROM sale_items WHERE sale_id=NEW.id)
        OR NEW.discount_paisa<>(SELECT SUM(line_discount_paisa) FROM sale_items WHERE sale_id=NEW.id)
        OR NEW.total_paisa<>(SELECT SUM(line_total_paisa) FROM sale_items WHERE sale_id=NEW.id)) THEN RAISE(ABORT,'total_mismatch')
   WHEN NEW.customer_id IS NULL AND NEW.receipt_paisa<>NEW.total_paisa THEN RAISE(ABORT,'walk_in_not_paid_in_full')
   -- discounts_disabled, credit_not_allowed, then:
   WHEN <unpaid remainder> AND <balance after this sale> > <credit_limit> AND <credit_limit_mode, location row else company row, default 'block'> = 'block'
        THEN RAISE(ABORT,'credit_limit_exceeded')
   WHEN <same condition> AND NEW.credit_override_reason IS NULL THEN RAISE(ABORT,'credit_override_required')
  END;
END;
CREATE TRIGGER s_seal_pay AFTER UPDATE OF status ON sales WHEN OLD.status='unsealed' AND NEW.status='posted' AND NEW.receipt_paisa>0 BEGIN
  INSERT INTO customer_payments(id,location_id,customer_id,walk_in_sale_id,amount_paisa,unallocated_paisa,idempotency_key)
  VALUES(NEW.receipt_payment_id,NEW.location_id,NEW.customer_id,CASE WHEN NEW.customer_id IS NULL THEN NEW.id END,NEW.receipt_paisa,NEW.receipt_paisa,'SEAL-'||NEW.id);
  INSERT INTO payment_allocations(id,customer_payment_id,sale_id,amount_paisa) SELECT <random id>,NEW.receipt_payment_id,NEW.id,NEW.receipt_paisa WHERE NEW.customer_id IS NOT NULL;
END;      -- allocations and walk-in payments are accepted only for a sale whose status is 'posted'
CREATE TRIGGER s_seal_do AFTER UPDATE OF status ON sales WHEN OLD.status='unsealed' AND NEW.status='posted' BEGIN
  INSERT INTO stock_movements(id,location_id,item_id,bucket,movement_type,quantity_milli,sale_item_id)
  SELECT i.id,NEW.location_id,i.item_id,'on_hand','sale_issue',-i.base_qty_milli,i.id FROM sale_items i WHERE i.sale_id=NEW.id;
END;
```

`stock_movements` uses `seq INTEGER PRIMARY KEY AUTOINCREMENT` and the balance triggers pick the latest movement
with `ORDER BY seq DESC LIMIT 1`.

### Single-writer run (captured output, `output3.txt`)

```text
== SEALED POSTING: sales ==
[SL1 sale with no lines cannot be sealed] expect=sale_has_no_lines: PASS  ROLLED BACK -> sale_has_no_lines
[SL2 header total differs from the lines] expect=total_mismatch: PASS  ROLLED BACK -> total_mismatch
[SL3 direct INSERT with status 'posted' is refused] expect=document_not_unsealed: PASS  ROLLED BACK -> document_not_unsealed
[SL4 line added to an already sealed sale] expect=ok: PASS  COMMITTED
[SL4b ... now try to add a line] expect=document_not_unsealed: PASS  ROLLED BACK -> document_not_unsealed
   after S1 (1.000 tile sold at 40000/unit => 40000): TILE LA = 9000 (expect 9000)
[SL5 Worker forgets the seal: batch commits but the sale is inert] expect=ok: PASS  COMMITTED
   S2 status: unsealed | TILE LA still 9000 (unchanged: an unsealed sale moves no stock) | recon unsealed count: 1
[SL5b seal it later (the same single UPDATE)] expect=ok: PASS  COMMITTED
[SL5c seal again] expect=bad_state: PASS  ROLLED BACK -> bad_state
[US1 Worker forgets the seal on a sale that declares a 4000 receipt] expect=ok: PASS  COMMITTED
   S9: ('unsealed', 0, 4000) | payment rows for P9: 0 | allocations to S9: 0 | cash rows for P9: 0 (all must be 0: nothing was recorded)
[US2 hand-made payment + allocation aimed at the unsealed sale S9] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
[US3 hand-made walk-in payment for an unsealed walk-in sale] expect=walk_in_payment_mismatch: PASS  ROLLED BACK -> walk_in_payment_mismatch
[US4 receipt larger than the sale total (CHECK)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[US4b receipt amount without a payment id (CHECK)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[US5 abandon the unsealed sale S9 (nothing to reverse)] expect=ok: PASS  COMMITTED
[US5b ... and W9] expect=ok: PASS  COMMITTED
[US6 sale with a receipt is sealed: payment, allocation and cash row appear together] expect=ok: PASS  COMMITTED
   S12: ('posted', 4000) | P12 unallocated: 0 | allocations: 1 | cash rows: 1
   US recon: unsealed sales holding payments/allocations: 0
[SL6 walk-in sale with no payment cannot be sealed] expect=walk_in_not_paid_in_full: PASS  ROLLED BACK -> walk_in_not_paid_in_full
[SL7 walk-in sale with its payment seals] expect=ok: PASS  COMMITTED
[SL7b walk-in sale whose declared receipt is not the full total] expect=walk_in_not_paid_in_full: PASS  ROLLED BACK -> walk_in_not_paid_in_full
[SL8 credit sale to a customer without credit] expect=credit_not_allowed: PASS  ROLLED BACK -> credit_not_allowed
[SL8b same customer, paid in full at sale time] expect=ok: PASS  COMMITTED
   C1 limit 100000; posted balance of C1 so far: 0
[SL9 block mode: sale pushing C1 over the limit] expect=credit_limit_exceeded: PASS  ROLLED BACK -> credit_limit_exceeded
[SL9b block mode: a stated override reason does NOT help] expect=credit_limit_exceeded: PASS  ROLLED BACK -> credit_limit_exceeded
[US7 declared receipt counts at the seal: 10000 of 150000 still leaves C1 over the limit] expect=credit_limit_exceeded: PASS  ROLLED BACK -> credit_limit_exceeded
[US7b ... paid in full by the declared receipt there is no credit use, so it posts] expect=ok: PASS  COMMITTED
[SL10 warn mode, no reason] expect=credit_override_required: PASS  ROLLED BACK -> credit_override_required
[SL10b warn mode, reason too short (CHECK)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: credit_override_reason IS NULL OR length(trim(credit_override_reason))>=5
[SL11 warn mode, reason given -> posts (flagged by its reason)] expect=ok: PASS  COMMITTED
[SL12b a per-location row ('warn' for LA) overrides the company-wide 'block'] expect=ok: PASS  COMMITTED
[SL12 back in block mode the same sale is refused] expect=credit_limit_exceeded: PASS  ROLLED BACK -> credit_limit_exceeded
[SL13 discounts switched off, sale carries a discount] expect=discounts_disabled: PASS  ROLLED BACK -> discounts_disabled
[SL14 line discount larger than the line (CHECK line_total>=0)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: line_total_paisa>=0
[SL15 oversell: seal fails, whole batch rolls back, nothing remains] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: quantity_milli>=0
   E10 rows left: 0 (0 = nothing posted, not even the unsealed header)
[SL16 abandon an unsealed sale (void)] expect=ok: PASS  COMMITTED
[SL17 retry with the same idempotency key] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: sales.idempotency_key
[SL18 opening-balance sale that has a line] expect=opening_balance_has_lines: PASS  ROLLED BACK -> opening_balance_has_lines
[SL18b opening-balance sale (no lines) seals] expect=ok: PASS  COMMITTED
[SL19 edit the header of a posted sale] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[SL20 edit a posted line] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[SL20b delete a posted line] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
   -- after sales: all 22 queries return 0

== stock_balances / ledger with explicit seq ==
[B1 direct INSERT into stock_balances] expect=fail: PASS  ROLLED BACK -> balance_not_from_ledger
[B2 direct UPDATE of a balance] expect=balance_not_from_ledger: PASS  ROLLED BACK -> balance_not_from_ledger
[B3 direct DELETE of a balance] expect=balance_delete_forbidden: PASS  ROLLED BACK -> balance_delete_forbidden
[B4 point last_movement_id at an older movement] expect=fail: PASS  ROLLED BACK -> balance_not_from_ledger
[B5 forged movement] expect=movement_inconsistent: PASS  ROLLED BACK -> movement_inconsistent
[B5b movement of type opening_balance without an adjustment document] expect=movement_inconsistent: PASS  ROLLED BACK -> movement_inconsistent
[B5c sale_issue movement duplicated for a posted line] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: stock_movements.sale_item_id, stock_movements.movement_type
[B6 edit / delete the ledger] expect=ledger_append_only: PASS  ROLLED BACK -> ledger_append_only
   seq strictly increasing in insertion order: True | last seq 10

== sale returns, refunds, return credit ==
   R0: total 30000 paid 0
[R1 return without lines] expect=return_has_no_lines: PASS  ROLLED BACK -> return_has_no_lines
[R2 return more than was sold] expect=fail: PASS  ROLLED BACK -> return_exceeds_sold
[R3 line credit not the proportional amount] expect=return_credit_mismatch: PASS  ROLLED BACK -> return_credit_mismatch
[R4 return total differs from the lines] expect=return_total_mismatch: PASS  ROLLED BACK -> return_total_mismatch
[R5 split of the credit does not add up (CHECK)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: total_credit_paisa=credit_to_invoice_paisa+refund_cash_paisa+credit_on_account_paisa
[R6 walk-in sale: credit on account refused (CHECK)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: customer_id IS NOT NULL OR (credit_on_account_paisa=0 AND credit_to_invoice_paisa=0)
[R6b walk-in sale: cash refund only] expect=ok: PASS  COMMITTED
   walk-in refund cash row: [('customer_refund', -2000)] | TILE LA 5250
[R7 valid return: 1.000 back = 10000 -> invoice 4000, cash 3000, credit on account 3000] expect=ok: PASS  COMMITTED
   R0 credited: 4000 | line returned qty/credit: (1000, 10000) | refund cash row: [(-3000,)] | return_credit payment: [(3000, 3000, 'return_credit')]
[R8 forge a return_credit payment by hand (return RT7 already has one)] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: customer_payments.sale_return_id
[R8b forge a return_credit payment for a return with no credit on account] expect=ok: PASS  COMMITTED
[R8c ... then insert a return_credit payment for RT8 by hand] expect=return_credit_mismatch: PASS  ROLLED BACK -> return_credit_mismatch
[R9 hand-made cash row for a refund that is not on the return] expect=fail: PASS  ROLLED BACK -> cash_row_inconsistent
[R10 damaged_writeoff creates no stock] expect=ok: PASS  COMMITTED
   restock movements for RT10: 0 (expect 0)
[R11 allocate the return-credit payment to another invoice of C4] expect=ok: PASS  COMMITTED
[R12 void return RT7 while its credit is partly used] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[R12b reverse the allocation, then void RT7 (one batch)] expect=ok: PASS  COMMITTED
   after RT7 void: R0 credited 0 | line returned (500, 5000) | cash rows RT7: [(-3000,), (3000,)] | return_credit payment status: [('void',)]
[R13 void the return twice] expect=bad_state: PASS  ROLLED BACK -> bad_state
[R14 void a sale that still has a posted return] expect=void_blocked_active_returns: PASS  ROLLED BACK -> void_blocked_active_returns
[R15 return against an unsealed/void sale] expect=return_sale_mismatch: PASS  ROLLED BACK -> return_sale_mismatch
[R16 return with credit on account that stays posted] expect=ok: PASS  COMMITTED
[R16b direct void of its return_credit payment] expect=return_credit_void_via_return: PASS  ROLLED BACK -> return_credit_void_via_return
[R17 setup: 2.000 MUG found at LA] expect=ok: PASS  COMMITTED
[R17b return 1.000 MUG (restock) -> stock 1000] expect=ok: PASS  COMMITTED
   MUG LA 0 (sold on: 0)
[R17c void the return: its restock cannot be reversed (stock would go negative)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: quantity_milli>=0
   -- after returns: all 22 queries return 0
   recon after returns: {}

== customer payment voids and walk-in voids ==
[V1 void a payment that has an active allocation] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[V2 reverse the allocation, then void the payment -> cash reversal] expect=ok: PASS  COMMITTED
   VP1 cash rows: [('customer_receipt', 2000, 0), ('reversal', -2000, 1)] | V1 paid: 0
[V3 void a payment twice] expect=bad_state: PASS  ROLLED BACK -> bad_state
[V4 un-void (void -> posted)] expect=bad_state: PASS  ROLLED BACK -> bad_state
[V5 edit amount of a posted payment] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[V6 void a customer sale with an active allocation] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[V7 void the walk-in payment on its own (sale still posted)] expect=walk_in_payment_void_via_sale: PASS  ROLLED BACK -> walk_in_payment_void_via_sale
[V8 reverse the walk-in allocation on its own] expect=walk_in_allocation_fixed: PASS  ROLLED BACK -> walk_in_allocation_fixed
[V9 void the walk-in sale -> allocation reversed, payment voided, cash reversed, stock restored] expect=ok: PASS  COMMITTED
   W5: ('void', 0) | WP5: ('void', 4000) | WP5 cash: [(4000,), (-4000,)] | W5 stock lines reversed: 1
[V10 void the walk-in sale again] expect=bad_state: PASS  ROLLED BACK -> bad_state
[V10b walk-in sale W2 has a posted return, so it cannot be voided] expect=void_blocked_active_returns: PASS  ROLLED BACK -> void_blocked_active_returns
[V11 walk-in sale with a posted return cannot be voided] expect=void_blocked_active_returns: PASS  ROLLED BACK -> void_blocked_active_returns

== expenses ==
[X1 expense posts and creates its cash row] expect=ok: PASS  COMMITTED
   EX1 cash: [('expense', -2500)]
[X2 hand-made duplicate cash row for the expense] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: cash_transactions.expense_id
[X3 hand-made cash row with the wrong amount] expect=fail: PASS  ROLLED BACK -> cash_row_inconsistent
[X4 edit expense amount] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[X5 void expense -> exact cash reversal] expect=ok: PASS  COMMITTED
   EX1 cash: [('expense', -2500), ('reversal', 2500)]
[X6 void expense twice] expect=bad_state: PASS  ROLLED BACK -> bad_state
[X7 cash reversal for an expense that is NOT void] expect=fail: PASS  ROLLED BACK -> cash_row_inconsistent
[X8 expense with no balance in the cash account (cash may go negative: open question Q-43)] expect=ok: PASS  COMMITTED

== purchases, adjustments, production (sealed) ==
[U1 purchase with no lines cannot be sealed] expect=purchase_has_no_lines: PASS  ROLLED BACK -> purchase_has_no_lines
[U2 purchase header total != lines] expect=total_mismatch: PASS  ROLLED BACK -> total_mismatch
[U3 purchase seals and receives stock] expect=ok: PASS  COMMITTED
   CEMENT LA 48000 (expect 50000-1000 sold? see S4 line -> then +1000)
[U4 void purchase -> reversal] expect=ok: PASS  COMMITTED
[A1 adjustment without lines] expect=adjustment_has_no_lines: PASS  ROLLED BACK -> adjustment_has_no_lines
[A2 second opening-stock document for the same location] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: stock_adjustments.location_id
[A3 opening stock with a negative line] expect=opening_stock_negative: PASS  ROLLED BACK -> opening_stock_negative
[A4 write-off of 100 units (adjustment_out) posts and moves stock] expect=ok: PASS  COMMITTED
[A5 write-off larger than stock] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: quantity_milli>=0
[A6 hand-made adjustment movement for a posted adjustment (duplicate)] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: stock_movements.adjustment_item_id, stock_movements.movement_type
[P1 production batch with no materials cannot be sealed] expect=production_no_materials: PASS  ROLLED BACK -> production_no_materials
[P2 batch + usage (actual 1200, wastage 200) + output 800] expect=ok: PASS  COMMITTED
   PB1 movements: [('production_output', 800), ('production_consume', -1000), ('production_wastage', -200)]
[P3 usage added after seal] expect=document_not_unsealed: PASS  ROLLED BACK -> document_not_unsealed
[P4 void batch after its output was sold] expect=ok: PASS  COMMITTED
[P4b ... void PB2 (output already sold)] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: quantity_milli>=0
[P5 void PB1 -> reversal rows] expect=ok: PASS  COMMITTED

== GROUP 1: receipt fields (amount, payment id, method, account, reference) ==
[RC1 sale with a bank_transfer receipt into the LA bank account, with a reference] expect=ok: PASS  COMMITTED
[RC1b payment, allocation, cash row and counter all carry the declared fields] PASS  payment=('RP1', 'C3', 'LA', 2000, 'bank_transfer', 'CA-LA2', 'TRX-77', 0) cash=[(2000, 'CA-LA2', 'customer_receipt', 'LA')] alloc=[(2000, 'active')]
[RC2.1 receipt method cash] expect=ok: PASS  COMMITTED
[RC2.1b payment carries method, account and reference] PASS  ('cash', 'CA-LA', None)
[RC2.2 receipt method cheque] expect=ok: PASS  COMMITTED
[RC2.2b payment carries method, account and reference] PASS  ('cheque', 'CA-LA', 'CHQ-1042')
[RC2.3 receipt method mobile_wallet] expect=ok: PASS  COMMITTED
[RC2.3b payment carries method, account and reference] PASS  ('mobile_wallet', 'CA-LA2', 'WAL-9')
[RC3 walk-in sale paid by cheque with a reference] expect=ok: PASS  COMMITTED
[RC3b walk-in payment bound to its sale and carrying the fields] PASS  (None, 'RW1', 2000, 'cheque', 'CA-LA', 'CHQ-7')
[RC4 receipt method return_credit is not a receipt method] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_method IN('cash','bank_transfer','cheque','mobile_wallet')
[RC5 unknown method] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_method IN('cash','bank_transfer','cheque','mobile_wallet')
[RC6 amount without method] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC7 amount without cash account] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC8 amount without payment id] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC9 method but no amount] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC10 cash account but no amount] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC11 reference but no amount] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC12 blank reference with an amount] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC13 cash account of another location (composite FK)] expect=fail: PASS  ROLLED BACK -> FOREIGN KEY constraint failed
[RC14 unknown cash account] expect=fail: PASS  ROLLED BACK -> FOREIGN KEY constraint failed
[RC15 receipt larger than the total] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)
    AND (receipt_paisa>0)=(receipt_method IS NOT NULL) AND (receipt_paisa>0)=(receipt_cash_account_id IS NOT NULL)
    AND (receipt_paisa>0 OR receipt_reference_no IS NULL) AND (receipt_reference_no IS NULL OR length(trim(receipt_reference_no))>0)
[RC16 receipt_payment_id equal to an existing payment: seal aborts and the whole batch (sale included) rolls back] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: customer_payments.id
[RC17 receipt_payment_id reused by a second sale] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: sales.receipt_payment_id
[RC18 declare a receipt, forget the seal (header only)] expect=ok: PASS  COMMITTED
[RC19 edit receipt_paisa of the unsealed header] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC19 edit receipt_method of the unsealed header] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC19 edit receipt_cash_account_id of the unsealed header] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC19 edit receipt_reference_no of the unsealed header] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC19 edit receipt_payment_id of the unsealed header] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC20 seal it: the declared fields are used exactly] expect=ok: PASS  COMMITTED
[RC20b payment equals the header as declared before the (forgotten) seal] PASS  (400, 'cheque', 'CA-LA', 'CHQ-1')
[RC21 edit amount_paisa of the posted payment] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC21 edit method of the posted payment] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC21 edit cash_account_id of the posted payment] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC21 edit reference_no of the posted payment] expect=posted_document_immutable: PASS  ROLLED BACK -> posted_document_immutable
[RC22 hand-made payment without a cash account] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: (method='return_credit')=(cash_account_id IS NULL)
[RC23 hand-made payment with another location's account] expect=fail: PASS  ROLLED BACK -> FOREIGN KEY constraint failed
[RC24 hand-made second cash row for a sale payment, other account] expect=fail: PASS  ROLLED BACK -> cash_row_inconsistent
[RC25 hand-made cash row for a sale payment in the wrong account (no original row exists for RX3)] expect=fail: PASS  ROLLED BACK -> cash_row_inconsistent
[RC26 reverse the allocation of RP1 and void the payment] expect=ok: PASS  COMMITTED
[RC26b original and reversal cash rows are in the same account and cancel] PASS  [('customer_receipt', 2000, 'CA-LA2'), ('reversal', -2000, 'CA-LA2')]
[RC27 void the walk-in sale RW1: the cascade reverses the cash row in the cheque's account] expect=ok: PASS  COMMITTED
[RC27b walk-in original and reversal rows share the account] PASS  [('customer_receipt', 2000, 'CA-LA'), ('reversal', -2000, 'CA-LA')]
[RC28 listing: cash rows by account versus receipts declared by posted sales (stand-alone payments are in the cash side only; the asserting check is RC28b)] INFORMATIONAL (not an assertion, not counted)  cash rows by account=[('CA-LA', 164500), ('CA-LA2', 1000)]; declared receipts of posted sales=[('CA-LA', 166400), ('CA-LA2', 3000)]
[RC28b account CA-LA2: cash total equals the receipts declared for it by posted sales] PASS  cash=1000 declared=1000

== GROUP 2: unsealed purchase and supplier-payment ordering ==
[SU1 wrong order: payment and allocation BEFORE the seal -> allocation refused, whole batch rolls back (purchase too)] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
   SP-A exists after the failed batch: 0 (0 = nothing remained)
[SU1b nothing remained after SU1] PASS
[SU2 correct order: purchase, lines, SEAL, then payment and allocation] expect=ok: PASS  COMMITTED
[SU2b purchase posted and paid 700, payment fully allocated, cash row -700 in CA-LA2, one receipt movement] PASS  ('posted:700', 0, [(-700, 'CA-LA2')], 1)
[SU3 seal omitted, payment inserted but no allocation: commits; the purchase is inert, the payment is plain money out] expect=ok: PASS  COMMITTED
[SU3b purchase unsealed, no stock, payment wholly unallocated, no allocation] PASS  ('unsealed', 0, 700, 0)
   supplier balance (posted purchases - posted payments) for SUP1: -700 (the unsealed purchase is not counted; the 700 paid is shown as credit: nothing is tied up)
[SU4 later: allocate that payment to the still-unsealed purchase -> refused] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
[SU5 seal it later, then allocate] expect=ok: PASS  COMMITTED
[SU6 seal omitted and allocation attempted in the same batch -> whole batch refused] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
[SU7 purchase with no lines, then the seal -> refused, and the payment queued after it never runs] expect=purchase_has_no_lines: PASS  ROLLED BACK -> purchase_has_no_lines
[SU8 purchase sealed, payment, allocation larger than the purchase total -> CHECK] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: paid_paisa BETWEEN 0 AND total_paisa
[SU9 allocation larger than the payment -> CHECK] expect=fail: PASS  ROLLED BACK -> CHECK constraint failed: unallocated_paisa BETWEEN 0 AND amount_paisa
[SU10 allocation to another supplier's purchase] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
[SU11 post SP-E properly (sealed; payment 300 allocated)] expect=ok: PASS  COMMITTED
[SU12 forge purchases.paid_paisa] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[SU13 forge supplier_payments.unallocated_paisa] expect=counter_forged: PASS  ROLLED BACK -> counter_forged
[SU14 void SP-E while its allocation is active] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[SU15 void the payment SPY5 while its allocation is active] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[SU16 void the purchase first, reversal of the allocation second (wrong order)] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[SU17 reverse the allocation, void the purchase and void the payment, in the right order (this row asserts only that the batch commits; SU17b and SU17c assert the effects)] expect=ok: PASS  COMMITTED
[SU17b supplier cash original and reversal in the same account] PASS  [('supplier_payment', -300, 'CA-LA'), ('reversal', 300, 'CA-LA')]
[SU17c voiding purchase SP-E reverses its stock: one purchase_receipt +1000 and one reversal -1000, and the purchase is void] PASS  [('purchase_receipt', 1000, 0), ('reversal', -1000, 1)]
[SU18 abandon an unsealed purchase (nothing attached to it)] expect=ok: PASS  COMMITTED
[SU19 supplier payment: cash account of another location (composite FK)] expect=fail: PASS  ROLLED BACK -> FOREIGN KEY constraint failed
[SU20 supplier payment without a cash account] expect=fail: PASS  ROLLED BACK -> NOT NULL constraint failed: supplier_payments.cash_account_id
[SU21 hand-made duplicate cash row for a supplier payment] expect=fail: PASS  ROLLED BACK -> UNIQUE constraint failed: cash_transactions.supplier_payment_id
[SU22 hand-made supplier cash row, wrong account, for a new payment] expect=fail: PASS  ROLLED BACK -> cash_row_inconsistent
[SU23 supplier balance identity holds for every supplier] PASS  [('SUP1', 0, 0), ('SUP2', 0, 0)]

== GROUP 3: incomplete and mis-ordered Worker batches (each registry operation, steps omitted and swapped) ==
   NOT modelled in this prototype (so NOT tested): document-number bump, audit_log row, the idempotency key being omitted (the column is NOT NULL here), permissions, location scope.
[WB1 sale: full batch] expect=ok: PASS  COMMITTED  facts {'status': 'posted', 'pay': 1, 'alloc': 1, 'cash': 1, 'moves': 1}
[WB2 sale: header omitted] expect=fail: PASS  ROLLED BACK -> document_not_unsealed
[WB3 sale: lines omitted] expect=sale_has_no_lines: PASS  ROLLED BACK -> sale_has_no_lines
[WB4 sale: SEAL omitted -> commits, inert, nothing else recorded] expect=ok: PASS  COMMITTED  facts {'status': 'unsealed', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}
[WB5 sale: seal before the lines] expect=sale_has_no_lines: PASS  ROLLED BACK -> sale_has_no_lines
[WB6 sale: lines after the seal] expect=document_not_unsealed: PASS  ROLLED BACK -> document_not_unsealed
[WB7 sale: seal BEFORE the header (0-row UPDATE is silent) -> commits an inert sale] expect=ok: PASS  COMMITTED  facts {'status': 'unsealed', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}
[WB8 sale: seal twice] expect=bad_state: PASS  ROLLED BACK -> bad_state
[WB9 sale on credit, no receipt declared: valid] expect=ok: PASS  COMMITTED  facts {'status': 'posted', 'pay': None, 'alloc': 0, 'cash': None, 'moves': 1}
[WB10a sale left unsealed] expect=ok: PASS  COMMITTED
[WB10b ... abandoned by one void statement, nothing to reverse] expect=ok: PASS  COMMITTED  facts {'status': 'void', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}
[WB11 walk-in: full batch] expect=ok: PASS  COMMITTED  facts {'status': 'posted', 'pay': 1, 'alloc': 1, 'cash': 1, 'moves': 1}
[WB12 walk-in: receipt not declared] expect=walk_in_not_paid_in_full: PASS  ROLLED BACK -> walk_in_not_paid_in_full
[WB13 walk-in: receipt short by 1] expect=walk_in_not_paid_in_full: PASS  ROLLED BACK -> walk_in_not_paid_in_full
[WB14 walk-in: SEAL omitted -> inert, no payment, no cash] expect=ok: PASS  COMMITTED  facts {'status': 'unsealed', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}
[WB15 standalone payment + allocation: full] expect=ok: PASS  COMMITTED  facts {'un': 400, 'cash': 1}
[WB16 standalone payment, allocation omitted -> valid customer credit] expect=ok: PASS  COMMITTED  facts {'un': 500}
[WB17 allocation BEFORE its payment] expect=fail: PASS  ROLLED BACK -> allocation_not_allowed
[WB18 void payment: reversal of its allocation omitted] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[WB19 void payment: void BEFORE the reversal] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[WB20 void payment: right order] expect=ok: PASS  COMMITTED  facts {'st': 'void', 'cash': 2}
[WB21 void payment twice] expect=bad_state: PASS  ROLLED BACK -> bad_state
[WB22a sale with receipt posted (setup)] expect=ok: PASS  COMMITTED
[WB22 void sale: allocation reversal omitted] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[WB23 void sale: void before the reversal] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[WB24 void sale: right order (money becomes customer credit; the payment itself stays posted)] expect=ok: PASS  COMMITTED  facts {'sale': 'void', 'pay_un': 200, 'moves': 2}
[WB25a walk-in sale (setup)] expect=ok: PASS  COMMITTED
[WB25 walk-in void: ONE statement does everything] expect=ok: PASS  COMMITTED  facts {'sale': 'void', 'pay': 'void', 'cash': 2}
[WB26a walk-in sale (setup)] expect=ok: PASS  COMMITTED
[WB26 walk-in: the Worker tries to void the payment first (the 'obvious' order)] expect=walk_in_payment_void_via_sale: PASS  ROLLED BACK -> walk_in_payment_void_via_sale
[WB27 return source sale (setup)] expect=ok: PASS  COMMITTED
[WB28 return: full batch] expect=ok: PASS  COMMITTED  facts {'st': 'posted', 'mv': 1}
[WB29 return: lines omitted] expect=return_has_no_lines: PASS  ROLLED BACK -> return_has_no_lines
[WB30 return: SEAL omitted -> inert (no restock, no cash, and the source sale's credited_paisa counter does not change)] expect=ok: PASS  COMMITTED  facts {'return_status': 'unsealed', 'declared_credit_to_invoice_on_unsealed_return': 400, 'restock_movements': 0, 'source_sale_credited_paisa_counter_after': 400, 'counter_changed_by': 0}
[WB31 return: seal before the lines] expect=return_has_no_lines: PASS  ROLLED BACK -> return_has_no_lines
[WB32 return: line after the seal] expect=document_not_unsealed: PASS  ROLLED BACK -> document_not_unsealed
[WB33 return: more than was sold] expect=return_exceeds_sold: PASS  ROLLED BACK -> return_exceeds_sold
[WB34a return with credit on account (setup)] expect=ok: PASS  COMMITTED
[WB34b use that credit on another invoice (setup)] expect=ok: PASS  COMMITTED
[WB35 void return: reversal of the credit's allocation omitted] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[WB36 void return: void first] expect=void_blocked_active_allocations: PASS  ROLLED BACK -> void_blocked_active_allocations
[WB37 void return: right order] expect=ok: PASS  COMMITTED  facts {'st': 'void', 'cr': 'void'}
[WB38 purchase + payment: full batch] expect=ok: PASS  COMMITTED  facts {'st': 'posted:300', 'un': 0, 'mv': 1}
[WB39 purchase: lines omitted] expect=purchase_has_no_lines: PASS  ROLLED BACK -> purchase_has_no_lines
[WB40 purchase: seal omitted but payment + allocation kept -> whole batch refused] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
[WB41 purchase: payment and allocation before the seal] expect=allocation_not_allowed: PASS  ROLLED BACK -> allocation_not_allowed
[WB42 purchase: allocation omitted -> payment stays unallocated supplier credit (valid)] expect=ok: PASS  COMMITTED  facts {'st': 'posted:0', 'un': 300, 'mv': 1}
[WB43 purchase: payment omitted but allocation kept] expect=fail: PASS  ROLLED BACK -> allocation_not_allowed
[WB44 purchase: seal omitted, no payment -> inert, no stock] expect=ok: PASS  COMMITTED  facts {'st': 'unsealed:0', 'un': -1, 'mv': 0}
[WB45 production: full batch] expect=ok: PASS  COMMITTED  facts {'st': 'posted', 'mv': 3}
[WB46 production: usage omitted] expect=production_no_materials: PASS  ROLLED BACK -> production_no_materials
[WB47 production: seal omitted -> inert] expect=ok: PASS  COMMITTED  facts {'st': 'unsealed', 'mv': 0}
[WB48 production: usage after the seal] expect=document_not_unsealed: PASS  ROLLED BACK -> document_not_unsealed
[WB49 adjustment: full batch] expect=ok: PASS  COMMITTED  facts {'st': 'posted', 'mv': 1}
[WB50 adjustment: lines omitted] expect=adjustment_has_no_lines: PASS  ROLLED BACK -> adjustment_has_no_lines
[WB51 adjustment: seal omitted -> inert] expect=ok: PASS  COMMITTED  facts {'st': 'unsealed', 'mv': 0}
[WB52 expense: posted] expect=ok: PASS  COMMITTED  facts {'cash': 1}
[WB53 expense: void, then void again in the same batch] expect=bad_state: PASS  ROLLED BACK -> bad_state
[WB54 expense: void once] expect=ok: PASS  COMMITTED  facts {'cash': 2}

== final reconciliation of the single-threaded run ==
   -- final: all 22 queries return 0

SINGLE-WRITER SUMMARY: 240 scenarios, 240 as expected, unexpected: []
COMPOSITION: 225 batch scenarios (commit or abort asserted, state unchanged on abort, the 22 reconciliation queries are additionally evaluated after each of the 59 WB scenarios) + 15 value assertions (chk) = 240 asserting results; informational lines not counted: ['RC28 listing: cash rows by account versus receipts declared by posted sales (stand-alone payments are in the cash side only; the asserting check is RC28b)']
```

### Concurrency run (captured output)

Each writer has its own connection to one file database, uses `BEGIN IMMEDIATE` with a busy timeout, and a
barrier releases both writers at once. **SQLite's file lock is a stand-in for D1's serialisation, not a
demonstration of it.** The control experiment removes the over-settlement `CHECK`; it must show violations, which
proves the experiment can fail.

```text
[X1 two payments race for one invoice] rounds=150: exactly one writer committed in 150; both committed 0; neither 0 -> PASS | loser's error: {'CHECK constraint failed': 150}
   invoice paid_paisa values seen: [6000] | recon: all 0
[X2 one payment raced against two invoices] rounds=150: exactly one writer committed in 150; both committed 0; neither 0 -> PASS | loser's error: {'CHECK constraint failed': 150}
   payment unallocated values seen: [2000] | recon: all 0
[X3 last unit sold by two writers] rounds=150: exactly one writer committed in 150; both committed 0; neither 0 -> PASS | loser's error: {'CHECK constraint failed': 150} | negative balances: 0
   leftover unsealed sales (a loser's rolled-back batch leaves nothing): 0 | recon: all 0
[X4 same idempotency key from two writers] rounds=150: exactly one writer committed in 150; both committed 0; neither 0 -> PASS | loser's error: {'UNIQUE constraint failed': 150}
   documents per key: [1] | recon: all 0
[X5 four writers x 250 random operations] outcomes by operation:
   sell          committed  133  rejected by the database    0  (nothing to act on: 0)
   pay           committed  125  rejected by the database    0  (nothing to act on: 0)
   reverse       committed  125  rejected by the database    0  (nothing to act on: 5)
   void_sale     committed   73  rejected by the database   35  (nothing to act on: 1)
   return        committed  119  rejected by the database    3  (nothing to act on: 0)
   void_return   committed  103  rejected by the database    0  (nothing to act on: 19)
   expense       committed  122  rejected by the database    0  (nothing to act on: 0)
   void_payment  committed   87  rejected by the database   46  (nothing to act on: 4)
   rejection reasons: {'void_blocked_active_allocations': 75, 'void_blocked_active_returns': 6, 'return_exceeds_invoice': 3}
   unsealed documents left: 0 | reconciliation after the run: all 22 queries return 0
   committed documents: sales 141 returns 119 payments 158 movements 439
[X1-control, CHECK removed] both writers committed in 60/60 rounds; invoices over-settled: 60 -> violation detected, so the experiment can fail

CONCURRENCY SUMMARY: 6 experiments, 6 as expected, unexpected: []
```

### Rounding and `rowid` results (details in [rounding-vectors.md](rounding-vectors.md))

```text
vectors: 10037 (37 fixed + 10000 random); within proposed bounds (qty<=1e8, price<=1e7): 10034
SQLite integer division vs exact half-up reference : 0 mismatches
JS BigInt vs reference                              : 0 mismatches
JS Number (Math.floor((q*p+500)/1000)) vs reference : 0 mismatches overall; within proposed bounds: 0
  products beyond 2^53 (JS Number unsafe) in the vector set: 3
  largest in-bounds product q*p+500: 1000000000000500 < 2^53 = 9007199254740992
  first out-of-bounds Number mismatches: []
+Q conversion cases: 693; exact ties (remainder exactly half): 79
  current CHECK abs(base*den-entered*num)*2<=den accepts TWO different base values in 79 cases (every exact tie)
  proposed exact CHECK base=(2*e*n+den)/(2*den) differs from the reference in 0 cases
cumulative-difference return credit: 176 random split sets; sum of partial credits != line total in 0
stress in proposed bounds   (n, SQLite, BigInt, Number floor-divide, Number remainder-form mismatches): (90000, 0, 0, 0, 0)
stress beyond 2^53 products (n, SQLite, BigInt, Number floor-divide, Number remainder-form mismatches): (90000, 0, 0, 1778, 16198)

FIXED VECTORS (qty_milli, unit_price_paisa -> expected gross_paisa):
             1          1 -> 0
             1        499 -> 0
             1        500 -> 1
             1        501 -> 1
             1        999 -> 1
             1       1000 -> 1
             2        250 -> 1
             2        249 -> 0
             3        167 -> 1
             3        166 -> 0
             7        143 -> 1
           333          3 -> 1
           500          1 -> 1
           499          1 -> 0
           501          1 -> 1
          1000          1 -> 1
          1000       1000 -> 1000
          1500        333 -> 500
          2500        100 -> 250
           999        999 -> 998
         12345       6789 -> 83810
             1          1 -> 0
           250          2 -> 1
           250          1 -> 0
             1          2 -> 0
             2          1 -> 0
             5        100 -> 1
             5         99 -> 0
     100000000   10000000 -> 1000000000000
     100000000    9999999 -> 999999900000
      99999999   10000000 -> 999999990000
     100000000          1 -> 100000
             1   10000000 -> 10000
     100000000        499 -> 49900000
     999999999   10000000 -> 9999999990000
    1000000000  100000000 -> 100000000000000
    1000000000 1000000000 -> 1000000000000000
```

```text
implicit rowid (TEXT PK table) before VACUUM: [('M1', 1), ('M4', 4), ('M5', 5), ('M6', 6), ('M7', 7)]
                               after VACUUM: [('M1', 1), ('M4', 4), ('M5', 5), ('M6', 6), ('M7', 7)] -> unchanged
explicit seq (INTEGER PRIMARY KEY AUTOINCREMENT) before: [('M1', 1), ('M4', 4), ('M5', 5), ('M6', 6), ('M7', 7)]
                                          after : [('M1', 1), ('M4', 4), ('M5', 5), ('M6', 6), ('M7', 7)] -> unchanged
```

### Prototype #3 results by rule

| Rule (class)                                                             | Scenarios                                               | Result      |
| ------------------------------------------------------------------------ | ------------------------------------------------------- | ----------- |
| Sale seal: lines, totals, forgotten seal, forged `posted`                | SL1-SL5c, SL19-SL20b                                    | as expected |
| Walk-in paid in full, wrong payment amount                               | SL6-SL7b                                                | as expected |
| Credit `block`, `warn`, reason, per-location override                    | SL8-SL12b                                               | as expected |
| Discounts, `line_total >= 0`, oversell rollback                          | SL13-SL15                                               | as expected |
| Abandon, idempotent retry, opening-balance sale                          | SL16-SL18b                                              | as expected |
| Balance equals ledger, forged and duplicate movements                    | B1-B6                                                   | as expected |
| Returns, refunds, return credit, voids                                   | R1-R17c                                                 | as expected |
| Customer payment and walk-in voids                                       | V1-V11                                                  | as expected |
| Expenses                                                                 | X1-X8                                                   | as expected |
| Purchases, adjustments and opening stock, production                     | U1-U4, A1-A6, P1-P5                                     | as expected |
| Concurrency (two-writer counters, last unit, key, 4x250)                 | X1-X5 and control                                       | as expected |
| Group 1: receipt fields (amount, payment id, method, account, reference) | RC1-RC28b (45 asserting results; RC28 is informational) | as expected |
| Group 2: unsealed purchase and supplier-payment ordering                 | SU1-SU23 incl. SU17c (28 asserting results)             | as expected |
| Group 3: incomplete and mis-ordered Worker batches                       | WB1-WB54 (59 asserting results)                         | as expected |

**Total: 240 asserting results** (unchanged from the previous report, but the composition changed: RC28 was
reclassified as informational and removed from the count, and the new assertion SU17c was added). The final
`COMPOSITION` line of the captured output states it: **225 batch scenarios** (a statement list is run as one atomic
batch; the result asserts commit, or abort with a named error and an unchanged database) **+ 15 value assertions**
(`chk`: an explicit comparison of values read back from the database, e.g. RC1b, SU17b, SU17c) **= 240**. One line,
RC28, is printed as `INFORMATIONAL` and is **not counted**. The 6 concurrency experiments are separate. By group:
SL 30, B 8, R 24, V 12, X 8, U 4, A 6, P 6, US 10 (the earlier 108), RC 45 (36 batch + 9 value), SU 28 (22 batch + 6
value), WB 59 (all batch scenarios, each followed by the 22 reconciliation queries).

What a "scenario" asserts is narrower than what a reader may assume: **56 scenarios with `expect=ok` assert only that
the batch committed** (e.g. R8b, a setup step, and SU17); their effects, where claimed, are asserted by a following
value assertion (SU17b, SU17c) or by the reconciliation queries, and are otherwise only indirectly covered. A scenario
with `expect=fail` asserts that the batch was refused for any reason and that the database was unchanged; where the
text claims a specific cause, the expectation is the named error label (otherwise read the captured error).

The 22 reconciliation queries (16 earlier + 6 added) return 0 after the single-writer run (individual results in
[test-registry.md](test-registry.md)). Query 10 was **narrowed** in the final pass: it checks only _unsealed sales_
(sale-line stock movements and non-zero `paid_paisa` / `credited_paisa`); its former title said "unsealed documents",
which its SQL did not cover. Unsealed returns, purchases, adjustments and production batches are covered only by
scenarios (WB30, WB44, WB47, WB51, US-series), not by a reconciliation query. The concurrency script was re-run against
the extended schema (6/6); prototypes #1 (24 labelled scenarios, exits 0) and #2 (50/50) still pass.

### What prototype #3 does not prove

- Nothing ran on D1 (trigger order and recursion, error delivery, migrations containing triggers, limits,
  latency): see [d1-validation-checklist.md](d1-validation-checklist.md).
- The schema is reduced, not the real 45-table schema, and transfers were not re-run.
- SQLite's lock is not D1's write serialisation: **no SQLite concurrency experiment establishes D1 concurrency behaviour.**
- The cost of the recomputed `SUM`s at real volume was not measured (checklist D-8).
- The Worker was not written, so "the Worker calls the seal" is untested. Group 3 simulates a Worker by
  statement lists (omit a step, swap two steps, repeat a step) executed as one atomic batch; it proves what the
  **database** does with an incomplete or mis-ordered batch, not that the future Worker builds the right batch.
  The shape tests in [workflows.md section 8](workflows.md#8-posting-operations-registry-what-each-worker-operation-must-include) must still be written against the real Worker.
- **Group 3 does not test** (not modelled in the prototype, class W): omission of the `audit_log` row, of the
  document-number allocation, or of the idempotency key (the key column is `NOT NULL` here, so a missing key is
  refused, but the Worker's retry behaviour is untested); permissions; location scope; backdating; price
  correctness. A batch that omits any of these still commits in the database.
- **RC6-RC12 test rejection of invalid receipt headers through one combined `CHECK`** (the pairing of
  `receipt_paisa`, `receipt_payment_id`, method, account and reference is a single table `CHECK`, plus a composite
  foreign key for the account). SQLite reports the whole `CHECK` expression, so each of these scenarios proves only that
  _that invalid header was refused_. It is **not** claimed that each individual condition (method required, account
  required, reference only with an amount, and so on) was independently tested: no separate test isolates a clause,
  and the valid headers RC1-RC3 are the only control showing that the same `CHECK` accepts a correct header.
- **Supplier-payment fields `doc_no`, `payment_date` and `notes` are not covered** by any prototype (nor are the
  `+V` void-audit and `+P` audit columns of `supplier_payments`); no test for them was added.
- The complete 45-table design was never executed as one schema in any engine, so foreign-key relationships among all
  104 catalogue rows were not exercised together.
- Several scenarios only assert "refused" (`expect=fail`) and the captured error text shows the actual cause; the
  expected error labels for the others are asserted by name.
- The SQLite warning that an implicit `rowid` may change on `VACUUM` was **not reproduced** (above); `seq` is a precaution.
- A typing finding: `json_extract` returns an INTEGER for a JSON number, so comparing it with `'0'` failed until
  the seal trigger used `CAST(... AS TEXT)`. Settings read by triggers must be tested on D1 (checklist D-11).

### Findings from the three test groups (actual results)

All 132 new scenarios gave the expected result and no reconciliation query was non-zero afterwards. No new defect
was found in the design. What the groups established, and what they show as **inherent** to a Worker-built batch:

1. **Forgotten seal is safe but silent (WB4, WB10, WB14, WB30, WB44, WB47, WB51).** A batch that omits the seal
   commits; the document stays `unsealed`, no payment, allocation, cash row or stock movement exists, and a single
   void statement abandons it (WB10b). The database cannot tell the owner that a seal was forgotten: the Worker
   must always send it, and a periodic "unsealed documents older than N minutes" report is a sensible control
   (not built).
2. **Seal before header is a silent no-op (WB7).** The `UPDATE ... SET status='posted'` matches 0 rows, is not an
   error, and the batch commits an inert sale. _Corrected in the eleventh commit (RV-2):_ the earlier sentence said
   the Worker "must check the number of rows changed"; that wording is **withdrawn**, because a count read after
   the batch cannot undo the commit. The Worker must build the batch in the registry's fixed statement order
   (workflows.md section 8), and the read-back audit statement (workflows.md section 1) is meant to make a seal
   of a missing document abort the batch. **That read-back was not tested for seals** (prototype #6 covers
   transfers only); it is scheduled as follow-up item S-3 in migration-plan-and-risks.md.
3. **Out-of-order or repeated steps abort the whole batch (WB5, WB6, WB8, WB17-WB19, WB22-WB23, WB31-WB32,
   WB35-WB36, WB41, WB43, WB48).** The abort rolls back every earlier statement in the batch (state compared
   before and after, identical).
4. **Purchase and supplier payment (SU1-SU23, WB38-WB44).** A supplier allocation before the seal is refused
   and rolls back the purchase too (SU1, WB41); sealed purchase then payment then allocation commits (SU2); a
   payment without allocation is valid supplier credit (SU3, WB42); an allocation without its payment fails
   (WB43). Voiding in the wrong order is refused (SU14-SU16); the right order reverses cash in the same account
   (SU17b). An unsealed purchase has no stock and cannot be allocated to (SU3b, SU4).
5. **Receipt fields (RC1-RC28b).** Method, account and reference travel from the sale header to the payment,
   the allocation and the cash row unchanged (RC1b, RC2, RC3b); the header is frozen while unsealed (RC19) and
   the payment is frozen afterwards (RC21); void and cascade reversals stay in the original cash account (RC26b,
   RC27b); a hand-made cash row in a different account is refused (RC24, RC25). Cash by account equals the
   receipts declared by posted sales whose payment is still posted (RC28b). A sale whose payment was later
   voided still shows its declared receipt in the header, so the header is the declaration at posting, not the
   current paid amount (`paid_paisa` is).
6. **Test-harness errors found and fixed while building the groups** (not design defects): a wrong column name,
   statement lists passed as lists, a clash of generated ids, and an RC28 expectation that ignored voided
   payments. These were corrected in the scratch scripts before the run reported above.

### Corrections made in the final pass to the evidence itself

- **W-2 (SU17).** The row said "stock reversed" but asserted only that the batch committed. It is now titled for what
  it asserts, and two value assertions carry the effects: **SU17b** (supplier cash original and reversal in the same
  account) and **SU17c** (purchase `SP-E` has exactly one `purchase_receipt +1000` and one `reversal -1000`, and its
  status is `void`). SU17c is new in this pass; its captured output is in the run above.
- **W-3 (RC28).** RC28 only printed two listings and passed unconditionally. It is now printed as `INFORMATIONAL`,
  not counted, and RC28b remains the assertion (account `CA-LA2` only). Totals: **240 asserting results (225 batch
  scenarios + 15 value assertions)**, 1 informational line, 6 concurrency experiments.
- **WB30 (what `credited` meant).** The old output printed `credited: 400` for an _unsealed_ return. Investigation of the
  scratch script showed that the value is the source sale's **`sales.credited_paisa` counter**, which is the sum of the
  `credit_to_invoice_paisa` of that sale's **posted** returns. The 400 was already there **before** the WB30 batch: it comes from
  the posted return of scenario WB28 on the same source sale. The unsealed return's own header declares
  `credit_to_invoice_paisa = 400`, but that is a _declared_ amount on an inert document; it contributes **0** to the
  counter. The old assertion (`credited == 400`) could not distinguish "the unsealed return credited nothing" from
  "400 was credited"; it passed for the right reason only by coincidence of the earlier return. The scratch test now reads the counter
  before the batch and asserts a **delta of 0**, and labels both values: `declared_credit_to_invoice_on_unsealed_return = 400`
  (declared, not posted) and `source_sale_credited_paisa_counter_after = 400` with `counter_changed_by = 0` (posted).
  Resolved: nothing was credited by the unsealed return.
- **Query 10 (reconciliation).** Title narrowed to what its SQL checks (see above).
- **R8b.** The row is named "forge a return_credit payment ... " but is a _setup_ step (a return with a cash refund only,
  expected to commit). The forgery attempt is **R8c**, which is refused. R8b asserts only the commit.

## Prototype #6 (tenth commit): zero-row updates and the read-back audit statement

**What was asked.** If a status-guarded `UPDATE` matches zero rows inside a batch, does the rest of the batch commit, which transfer operations then depend on an affected-row check, and what makes the **batch itself** abort?

**Result (SQLite 3.53.1, reduced schema; D1 unverified).** Yes, the rest commits. A guarded dispatch of a missing transfer, a repeat of an already dispatched one, and a guarded receive of a requested one each committed together with an audit row and another business operation. No stock movement or balance changed, because the movement triggers fire only on a real status change. The audit rows were false (A1-A3), and reconciliation (R11, R12) noticed them only afterwards.

**The safeguard (a statement pattern, not a new table or constraint).**

```sql
UPDATE stock_transfers SET status = 'dispatched' WHERE id = :id;          -- unguarded
INSERT INTO audit_log (id, action, entity_type, entity_id, summary, request_id)
VALUES (:aid, 'transfer.dispatch', 'stock_transfer',
        (SELECT id FROM stock_transfers WHERE id = :id AND status = 'dispatched'),   -- read back
        :summary, :req);
```

Unguarded, the state-machine trigger aborts any invalid, repeated or same-status transition (`bad_state`); only a missing id matches zero rows. The read-back subquery is then `NULL`, `audit_log.entity_id` is `NOT NULL`, and the **whole batch aborts**, including any other operation in it (B2, B2b). Quantity and snapshot updates need no read-back, because the following status step fails `transfer_incomplete` / `transfer_snapshot_missing`; snapshot corrections and line deletes use a read-back / existence statement (B18-B26).

| Kind of protection              | What it covers                                                                                                                                                                                                                                      | Status                                         |
| ------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------- |
| **Database-enforced atomicity** | invalid, repeated and out-of-order transitions; missing quantities, snapshot, lines; failed read-back; no partial movement, balance, audit or other statement                                                                                       | SQLite-tested (#6 B1-B26); D1 unverified (D-1) |
| **Worker preconditions**        | build every transfer batch from the template; collect snapshot and quantities first; permissions; map named errors                                                                                                                                  | specified; Worker does not exist               |
| **Worker affected-row checks**  | none relied on; a count read after the batch cannot undo anything                                                                                                                                                                                   | withdrawn as a safeguard                       |
| **Unavoidable limitations**     | the database cannot detect a batch that omits the read-back statement or uses the guarded form; reconciliation R10/R11/R12 detects it afterwards, cannot undo it; other document types should use the same pattern (not tested here); D1 unverified | recorded                                       |

Full results, source-column coverage, header deletion and the snapshot-factor option are in [test-registry.md](test-registry.md) (Prototype #6) and [integrity-audit.md](integrity-audit.md) section 10.
