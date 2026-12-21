# Workflows and business rules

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

### The pattern every posting follows

1. **Worker, before the batch (read-only):** authenticate, resolve the access context, validate input,
   compute totals with the shared integer functions, generate ULIDs (including a **spare-ID pool** for
   rows SQL will create, because SQLite cannot generate ULIDs), take one `now` timestamp, and take the
   browser's `idempotency_key`.
2. **Batch statement 1 — allocate the document number** (`UPDATE document_sequences SET next_number = next_number + 1 ...`).
3. **Insert the header** using that number. A repeated `idempotency_key` hits the `UNIQUE` index and the
   **whole batch rolls back, including the number bump** — so retries and double-clicks neither duplicate
   a document nor leave a gap. The Worker then loads the existing document by key and returns it.
4. **Insert lines** from the JSON parameter.
5. **Insert ledger rows** (stock movements, cash transactions) with `INSERT ... SELECT` from the stored
   lines, so the ledger always matches the document exactly. Triggers update `stock_balances` and the
   paid/unallocated counters. `CHECK` constraints reject anything impossible (negative stock,
   over-allocation).
6. **Guard statements** for rules a plain constraint cannot express (credit limit, walk-in paid in full,
   header total equals line sum, status is still what we expected):

   ```sql
   -- illustrative sketch
   INSERT INTO batch_guard (label)
   SELECT 'credit_limit_exceeded'
   WHERE <the rule is violated>;
   ```

   The trigger on `batch_guard` raises an error carrying the label, which rolls the whole batch back.
   Guards run **last**, after the rows they inspect exist.

7. **Insert the `audit_log` row** in the same batch. No business change exists without its audit row.
8. The Worker maps the error label to a clear message (`insufficient_stock`, `credit_limit_exceeded`,
   `duplicate_document`, ...).

D1 serialises writes, so two Operators posting at the same moment run one after the other; the second
sees the first's committed stock, credit and numbers. The design relies on this plus the constraints,
not on application locks.

## 2. Inventory movement rules

`stock_movements` is the only way stock changes. There is no "update quantity" operation.

| `movement_type`            | Bucket      | Sign     | Source column                  | Location          | Created when                                    |
| -------------------------- | ----------- | -------- | ------------------------------ | ----------------- | ----------------------------------------------- |
| `opening_balance`          | on_hand     | +        | `stock_adjustment_item_id`     | the adjusted one  | Opening-stock adjustment (once per location)    |
| `purchase_receipt`         | on_hand     | +        | `purchase_item_id`             | receiving         | Purchase posted                                 |
| `production_consume`       | on_hand     | −        | `production_material_usage_id` | batch location    | Production posted (actual − wastage)            |
| `production_wastage`       | on_hand     | −        | `production_material_usage_id` | batch location    | Production posted (wastage part)                |
| `production_output`        | on_hand     | +        | `production_batch_id`          | batch location    | Production posted (good output)                 |
| `sale_issue`               | on_hand     | −        | `sale_item_id`                 | selling           | Sale posted                                     |
| `sale_return_restock`      | on_hand     | +        | `sale_return_item_id`          | returning         | Return posted, disposition `restock`            |
| `adjustment_in`            | on_hand     | +        | `stock_adjustment_item_id`     | adjusted          | Adjustment with positive delta                  |
| `adjustment_out`           | on_hand     | −        | `stock_adjustment_item_id`     | adjusted          | Adjustment with negative delta                  |
| `transfer_dispatch`        | on_hand     | −        | `stock_transfer_item_id`       | **from** location | Transfer dispatched                             |
| `transfer_transit_in`      | in_transit  | +        | `stock_transfer_item_id`       | **to** location   | Transfer dispatched (paired with the row above) |
| `transfer_transit_release` | in_transit  | −        | `stock_transfer_item_id`       | to                | Transfer received, for the **good** quantity    |
| `transfer_receipt`         | on_hand     | +        | `stock_transfer_item_id`       | to                | Transfer received, for the **good** quantity    |
| `transfer_shortage`        | in_transit  | −        | `stock_transfer_item_id`       | to                | Transfer received, for the **short** quantity   |
| `transfer_damage`          | in_transit  | −        | `stock_transfer_item_id`       | to                | Transfer received, for the **damaged** quantity |
| `reversal`                 | as original | opposite | same source as the original    | same as original  | Void of any document above                      |

### Rules (enforced by the database unless noted)

| #    | Rule                                                                                                                                                                                                                                                |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| M-1  | **Append-only.** Triggers reject `UPDATE` and `DELETE` on `stock_movements`.                                                                                                                                                                        |
| M-2  | **Exactly one source.** A `CHECK` requires exactly one of the seven source columns. Every movement traces to one document line, and through it to a user and an audit row.                                                                          |
| M-3  | **Type, sign and bucket agree.** A `CHECK` enforces the table above (e.g. `sale_issue` must be negative and `on_hand`).                                                                                                                             |
| M-4  | **No double posting.** Partial unique indexes on `(source column, movement_type)` where `reverses_movement_id IS NULL` make it impossible for a line to issue stock twice.                                                                          |
| M-5  | **Balances are derived by trigger.** An `AFTER INSERT` trigger applies each movement to `stock_balances`. Application code never writes balances.                                                                                                   |
| M-6  | **Stock cannot go negative.** `stock_balances.quantity_milli >= 0` is a `CHECK`. A movement that would breach it aborts the batch — including two simultaneous sales of the last item.                                                              |
| M-7  | **Reversal is exact.** A reversal row is created with `INSERT ... SELECT` as the negative of the original (same location, item, bucket, source) and `reverses_movement_id` set. `UNIQUE` on that column means a movement can be reversed only once. |
| M-8  | **Location eligibility.** Movements are allowed only at a location that is `operational` and has `can_hold_stock` (and `can_produce` for production types).                                                                                         |
| M-9  | **Base unit only.** Ledger quantities are always in the item's base unit; entered unit and factor are kept on the document line.                                                                                                                    |
| M-10 | **Transit conservation.** For a received transfer item: `dispatched = received + damaged + short`, and the in-transit bucket for that transfer returns to zero (enforced by the line `CHECK` and the paired movements).                             |
| M-11 | **Reconciliation.** For every `(location, item, bucket)`, `SUM(movements) = stock_balances.quantity_milli`. A scheduled check reports any difference (see [migration-plan-and-risks.md](migration-plan-and-risks.md)).                              |

**Negative stock.** The proposal forbids it absolutely (M-6). SQLite cannot drop a `CHECK` later, so this
choice is made now: if the owner wants to sell before stock is entered, the alternative is a trigger that
consults a per-location setting instead of the `CHECK`. See [owner-questions.md](owner-questions.md).

**Dates.** `movement_date` is the business date; `created_at` is when it was entered. Backdating limits
come from the `backdate_days_allowed` setting and are enforced by the API.

## 3. Production consumption rules

| #    | Rule                                                                                                                                                                                                                                                                    |
| ---- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| P-1  | A batch happens at **one** location with `can_produce = 1`. It consumes raw materials **from that location's stock** and outputs finished product **to the same location**. Moving materials between units is a stock transfer.                                         |
| P-2  | **Expected usage** = `recipe_items.qty_per_batch_milli × scale / 1000`, copied to `expected_qty_milli` when posting. Later recipe edits never change past batches (recipes are versioned and frozen on first use).                                                      |
| P-3  | The Operator enters **actual usage** per material (default = expected). `actual` is the total taken from stock = **consumed + wastage**.                                                                                                                                |
| P-4  | Posting writes, per material: `production_consume` of `actual − wastage` and `production_wastage` of `wastage` (zero-quantity rows are skipped). Both are negative on-hand movements.                                                                                   |
| P-5  | Posting writes **one** `production_output` movement of the good output (+).                                                                                                                                                                                             |
| P-6  | **Rejected finished pieces** (`rejected_output_milli`) are recorded on the batch for reporting but are **not** added to stock.                                                                                                                                          |
| P-7  | **Variance** (`actual − expected`) is reported per batch and per material. Variance above the recipe's wastage allowance is **flagged**, not blocked (owner may want blocking).                                                                                         |
| P-8  | **Insufficient materials** → the whole batch fails (M-6). Nothing is partially posted. The fix is to record the purchase, transfer or an Admin adjustment first.                                                                                                        |
| P-9  | **Voiding a batch** reverses every consume, wastage and output movement. If the output has already been sold or transferred, reversing it would drive stock negative, the `CHECK` fails, and the void is refused until the downstream documents are voided or returned. |
| P-10 | No work-in-progress or curing stage in this design: output is available the moment the batch is posted. (See owner questions.)                                                                                                                                          |
| P-11 | No costing yet. `unit_cost_paisa` is reserved on movements so costing can be added without rebuilding the ledger.                                                                                                                                                       |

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

Statements in one batch (about 10–14, independent of line count):

1. Allocate the document number.
2. Insert `sales` (status `posted`, `paid_paisa = 0`).
3. Insert all `sale_items` from the JSON parameter.
4. Insert `sale_issue` stock movements from the lines (trigger updates balances; `CHECK` stops overselling).
5. **Guard `total_mismatch`:** the header total must equal the sum of lines.
6. **Guard `credit_limit_exceeded`:** if the sale leaves an unpaid amount, the customer must be
   `credit_allowed`, and their **balance across all locations after this sale** must not exceed
   `credit_limit_paisa` (when set). Because the sale row already exists in the batch, the check sees the
   true post-sale balance, and D1's serialised writes prevent two locations from both slipping under the limit.
7. If money is received now: insert `customer_payments` (receiving location = selling location),
   insert `payment_allocations` (`at_sale`), insert the `cash_transactions` row (`customer_receipt`).
8. **Guard `walk_in_not_paid_in_full`:** if `customer_id IS NULL`, `paid_paisa` must equal `total_paisa`.
9. Insert the `audit_log` row.

### 4.3 Allocation rules

| #    | Rule                                                                                                                                                                                                                     |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| A-1  | The **invoice stays with its selling location forever**. Payments never move an invoice.                                                                                                                                 |
| A-2  | A payment is recorded at the **receiving location** (`customer_payments.location_id`) and its cash lands in a cash account of that same location (composite foreign key).                                                |
| A-3  | An allocation may link a payment to an invoice at **any** location, provided both belong to the **same customer** and are `posted`.                                                                                      |
| A-4  | `amount_paisa` of all active allocations of a payment ≤ the payment amount; of an invoice ≤ its total. Both are `CHECK`s on trigger-maintained counters, so concurrent payments cannot over-settle an invoice.           |
| A-5  | **Default allocation = oldest invoice first** (by `sale_date`, then `id`), across all the customer's locations, computed **inside the batch** so it uses the invoices' state at the moment of posting. Mode `auto_fifo`. |
| A-6  | An Operator **never sees** other locations' invoice details. FIFO runs server-side; the Operator sees only the customer's total balance and the amounts applied.                                                         |
| A-7  | Manual allocation (`allocation_mode = 'manual'`) needs the permission `payments.allocate_manual`. An Operator may choose only among invoices **of their assigned locations**; Admin may choose any.                      |
| A-8  | Any amount not allocated stays in `unallocated_paisa` = **customer credit on account**, and automatically reduces the customer's balance. Later invoices can be settled from it by an allocation (no new cash movement). |
| A-9  | Allocation rows are append-only. Undoing one sets `status = 'reversed'` (with who, when, why); counters move back. Active-only unique index prevents duplicates.                                                         |
| A-10 | A cheque is recorded when received, with `method = 'cheque'` and its number. If it bounces, the payment is **voided** (reversing cash and allocations) with a reason. No separate clearing state in this design.         |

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

| #   | Rule                                                                                                                                                                                                                                                                          |
| --- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| R-1 | A return references the **original invoice** and specific `sale_items`. Returned quantity per line can never exceed the quantity sold (`CHECK` on `returned_base_qty_milli`).                                                                                                 |
| R-2 | The credit total is split into: **applied to the invoice** (reduces its outstanding, never below zero), **cash refund** (negative `cash_transactions` at the returning location), and **credit on account** (a `return_credit` row in `customer_payments`, no cash movement). |
| R-3 | Goods marked `restock` create a `sale_return_restock` movement **at the returning location** (which may differ from the selling location). `damaged_writeoff` creates no stock.                                                                                               |
| R-4 | A walk-in invoice is already paid in full, so a walk-in return can only be a **cash refund** — never credit on account and never applied to the invoice.                                                                                                                      |
| R-5 | Voiding a return reverses its movements, cash row, credit row and counter changes, and is refused if that credit has since been allocated elsewhere (void the allocation first).                                                                                              |

### 4.5 Void rules (summary; full matrix in [access-and-audit.md](access-and-audit.md))

Voiding a sale: allowed only when it has **no active returns**. Active allocations are reversed (the money
becomes unallocated customer credit; it is _not_ auto-refunded), stock is restored by reversal movements,
the invoice becomes `void` and drops out of balances. To correct a mistake the user voids and re-posts a
new invoice that references the old one in `replaces_id`.

### 4.6 What the reports can say (accuracy rule)

| Report                          | Basis                                                                                                                                      |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| Sales / revenue by location     | `sales.location_id` (selling location)                                                                                                     |
| Cash collected by location      | `cash_transactions.location_id` (receiving location)                                                                                       |
| Receivables by selling location | outstanding of invoices grouped by `sales.location_id`                                                                                     |
| **Cross-location collections**  | allocations where `customer_payments.location_id <> sales.location_id` — cash held at one location that settles another location's invoice |
| Customer statement (Admin)      | all invoices, payments, allocations, returns, all locations                                                                                |
| Customer statement (Operator)   | only rows whose location is assigned to the Operator, plus the **total balance** line                                                      |

## 5. Cross-location payment workflow

**Example.** Customer _A_ has invoice `MU1-INV-000123` for **Rs 100,000** issued at Manufacturing Unit 1
(MU1). A week later _A_ pays **Rs 40,000 cash** at the Head Office (HO).

| Step | Who         | What is recorded                                                                                                                                                                                                                                                                                                     |
| ---- | ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | HO Operator | Opens the customer. Sees **total outstanding Rs 100,000** (all locations) but **not** the MU1 invoice lines, because HO is the only assigned location.                                                                                                                                                               |
| 2    | HO Operator | Records a payment: amount Rs 40,000, cash account = HO cash. One batch inserts `customer_payments` (location **HO**), runs the in-batch FIFO allocation, inserts `payment_allocations` (Rs 40,000 to `MU1-INV-000123`, mode `auto_fifo`), and inserts `cash_transactions` (HO cash **+40,000**, `customer_receipt`). |
| 3    | Triggers    | `MU1-INV-000123.paid_paisa` = 40,000 (outstanding 60,000). `customer_payments.unallocated_paisa` = 0.                                                                                                                                                                                                                |
| 4    | System      | `audit_log`: `customer_payment.post`, location HO, actor, summary, plus the allocation details.                                                                                                                                                                                                                      |

**Result**

| View                              | Shows                                                                                                |
| --------------------------------- | ---------------------------------------------------------------------------------------------------- |
| Invoice `MU1-INV-000123`          | Location MU1, total 100,000, paid 40,000 (by payment `HO-RCT-…`, received at HO), outstanding 60,000 |
| HO cash account                   | +40,000                                                                                              |
| MU1 receivables                   | reduced by 40,000                                                                                    |
| MU1 revenue                       | unchanged (100,000)                                                                                  |
| Customer total balance (everyone) | 60,000                                                                                               |
| Cross-location collections report | HO holds Rs 40,000 that settles an MU1 invoice                                                       |

If the payment was a mistake, an authorised user **voids the payment** with a reason: the allocation is
reversed, a negative `cash_transactions` reversal row is written, and MU1's invoice is outstanding again at 100,000.

**What the design does not decide** (needs the owner): whether HO later hands the Rs 40,000 to MU1 (an
inter-location cash settlement), and how that should appear in each location's cash report. See
[owner-questions.md](owner-questions.md).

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

| Step | Action                     | Who (permission, location)                           | Ledger effect (per item, example: 100 boxes)                                                                                                                                                                                                                           |
| ---- | -------------------------- | ---------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | **Request**                | `transfers.request` at either location               | None. Rows in `stock_transfers` / `stock_transfer_items` only.                                                                                                                                                                                                         |
| 2    | **Dispatch**               | `transfers.dispatch`, assigned to the **source**     | Source `on_hand` **−100** (`transfer_dispatch`). Destination `in_transit` **+100** (`transfer_transit_in`). Cannot dispatch more than the source holds.                                                                                                                |
| 3    | **Receive**                | `transfers.receive`, assigned to the **destination** | Enter good / damaged / short with `good + damaged + short = 100`. Example 95 / 3 / 2: destination `in_transit` −95 (`release`) and `on_hand` **+95** (`receipt`); `in_transit` −3 (`transfer_damage`); `in_transit` −2 (`transfer_shortage`). In-transit returns to 0. |
| 4    | **Discrepancy**            | automatic                                            | `has_discrepancy = 1`; `discrepancy_note` required; audit row; shows on the discrepancy report for Admin.                                                                                                                                                              |
| —    | **Cancel before dispatch** | requester or Admin                                   | None.                                                                                                                                                                                                                                                                  |
| —    | **Cancel in transit**      | Admin only, with reason                              | Reversal movements for both dispatch rows: stock returns to the source, in-transit cleared.                                                                                                                                                                            |

Rules:

- **Traceable:** every movement row points at its `stock_transfer_item`; the transfer records who requested, dispatched and received it and when.
- **Auditable:** each step writes an `audit_log` row in the same batch.
- **Atomic and race-safe:** each step changes `status` only `WHERE status = <expected>` and inserts
  movements protected by the `(stock_transfer_item_id, movement_type)` unique index, so a double-click or
  two people acting at once cannot dispatch or receive twice.
- **Conservation:** stock is never created or lost silently. A shortage or damage is a recorded ledger row.
  What happens to damaged goods that physically arrived (written off vs kept as damaged stock) is an
  open owner decision; the proposal writes them off.
- **Overdue:** transfers `dispatched` for more than `transfer_receive_overdue_days` appear on an in-transit report.
- A transfer's source and destination are any two distinct locations that can hold stock and are operational.

## 7. Other posting workflows (same pattern as §1)

| Workflow             | Ledger and counter effects                                                                                                                                               | Guards (besides constraints)                                |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------- |
| **Purchase**         | `purchase_receipt` movements at the receiving location. Optional payment at the same time = supplier payment + allocation + cash row in the same batch.                  | header total = sum of lines; duplicate supplier invoice no. |
| **Supplier payment** | Cash row (negative) at the paying location; allocations to purchases or left unallocated (supplier credit).                                                              | allocation ≤ outstanding; supplier matches                  |
| **Expense**          | One negative cash row at the expense location.                                                                                                                           | cash account belongs to the location                        |
| **Stock adjustment** | `adjustment_in` / `adjustment_out` / `opening_balance` movements. Count corrections store the system quantity at count time.                                             | non-zero delta; reason ≥ 5 chars                            |
| **Opening balances** | Stock: opening adjustment. Customers/suppliers: an `opening_balance` sale/purchase with no lines. Cash: an `opening_balance` cash transaction. All audited and voidable. | one opening stock adjustment per location                   |
| **Void (any)**       | One-way `posted → void` with who/when/why; reversal rows for movements and cash; counters restored by triggers.                                                          | no active dependants (e.g. returns); void reason ≥ 5 chars  |

Void dependency rules, who may void, and time windows are in [access-and-audit.md](access-and-audit.md#audit-and-reversal-design).
