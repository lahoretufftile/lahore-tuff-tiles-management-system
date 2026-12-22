# Atomicity demonstration (two throwaway prototypes)

**PROPOSAL — evidence, not implementation.** This appendix shows that the posting design in
[workflows.md §1](workflows.md#1-atomic-posting-pattern-d1) prevents partial posting **when every invariant
is enforced inside the batch**, and shows what goes wrong when it is not.

## What was run, and what that does and does not prove

- Two small scratch programs (Python `sqlite3`, SQLite 3.53.1), each with a **reduced** schema. Prototype #1 (this section) covers batch atomicity; prototype #2 (the last section) covers the second correction pass. Prototype #1 describes: sales, lines, stock
  ledger and balances, customer payments, cash ledger, allocations, a transfer table, and the `batch_guard`
  table. It is **not** the real schema and **no SQL file or migration was added to the repository**; it
  lived outside the repo and is described here only through excerpts and results.
- `batch(statements)` emulates D1: it opens one transaction, runs the statements in order, and if **any**
  statement raises an error it rolls back **everything**. A statement that changes zero rows is **not**
  an error (this is also true of D1/SQLite). After each scenario the program compares row counts and
  stock with the state before; "NOTHING changed" means the whole database was identical.
- It proves the **logic** of the design (constraints, triggers and guards inside one atomic unit).
  It does **not** prove D1 behaviour: D1's SQLite build may differ (the prototype therefore uses one
  literal-message trigger per guard label), D1's request limits and error text were not exercised, and the
  concurrency test serialises writers in the same way D1 does but is not a D1 run. **Re-run the equivalent
  tests on a local D1 emulator in the implementation phase.**

## The important point: a check after `db.batch()` cannot roll anything back

By the time `db.batch()` returns successfully, its transaction has **committed**. Inspecting the
returned `meta.changes` / `rows_written` afterwards can only _notice_ a problem; the statements are
already permanent, so the Worker would have to post compensating rows. This design therefore never
treats an after-the-fact count as a safeguard. Likewise a Worker "read, decide, then write" is a race.
Both appear below only as the **naive** cases (T1/T2) that the guarded design replaces.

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

## Lessons carried into the design

1. Anything that must hold is a constraint, a trigger or a guard **in the batch**. After-the-fact checks
   are monitoring only.
2. Every `UPDATE ... WHERE <expected state>` needs a guard, because zero rows is success to SQLite
   (the T1/T2 bug).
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
