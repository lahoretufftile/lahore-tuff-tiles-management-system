# Test registry and reconciliation results (Phase 1 prototypes)

> **Historical: evidence about the superseded 45-table design.** Kept unchanged below. It does not test or prove anything about the 61-table draft of 24 December 2026. Table and column references are to [superseded/tables.md](superseded/tables.md).

**Starting commit for this registry:** `e53e408d41f3dc2d0f27ad3b1f993f29808ed2c4`. Regenerated in the final correction pass.

> **Evidence status.** Everything below is **SQLite evidence only**: scratch Python `sqlite3` scripts (SQLite 3.53.1), reduced schemas, a D1-style batch emulated with `BEGIN IMMEDIATE ... COMMIT`, foreign keys on. The scripts are **not in the repository** (no SQL, no code was added). Nothing has run on Cloudflare D1; checklist items D-1 to D-17 and R-1 are unverified; the complete 45-table design has never been run as one schema; SQLite concurrency experiments do not establish D1 concurrency behaviour.

## Identifier families (eleventh commit, RV-6)

Several short ids look alike but belong to different families. Historical names in captured output are **not**
renamed; use the long form when there is any doubt.

| Id as written                          | Family (long form)                                                                                                                                                                                | Where                                 |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------- |
| `R1`-`R17c`, `R10`, `R11`, `R12`, ...  | **Scenario ids** of the _returns_ group (prototype #3 group C), e.g. "scenario R12: void a return with credit partly used"                                                                        | section C of this file                |
| `Query 1`-`Query 22`                   | **Reconciliation queries** of prototype #3 (the 22 queries); "query 10" = unsealed sales holding stock or counters                                                                                | "The 22 reconciliation queries" below |
| `R1`-`R9` in prototype #5 output       | **Transfer reconciliation queries** of prototype #5 (nine); "transfer reconciliation R9" = in-transit stock left behind                                                                           | prototype #5 section                  |
| `R1`-`R12` in prototype #6 output      | **Transfer reconciliation queries** of prototype #6 (twelve): R1-R9 as in #5, plus R10 transfer steps without an audit row, R11 audit rows claiming an unsupported step, R12 duplicate audit rows | prototype #6 section                  |
| `R-1`                                  | **Checklist item** "rounding vectors on D1"                                                                                                                                                       | d1-validation-checklist.md            |
| `D-1`-`D-17`                           | **D1 checklist items**                                                                                                                                                                            | d1-validation-checklist.md            |
| `D-14` in README / workflows / tables  | **Design decision** number 14 ("stock refused below zero"), unrelated to checklist item D-14 ("replay the prototypes")                                                                            | README "Key proposed decisions"       |
| `Q-1`-`Q-48`                           | **Owner questions**                                                                                                                                                                               | owner-questions.md                    |
| `AC-1`-`AC-17`                         | **Audit-completeness queries** (new, specified; not part of the 22 and not run on real data)                                                                                                      | integrity-audit.md section 11         |
| `RV-1`-`RV-7`                          | **Review findings** of the independent review of commit 632a7b8                                                                                                                                   | integrity-audit.md section 7          |
| `K-1`-`K-23`, `F-1`-`F-39`, `E-`, `W-` | Risks, audit findings, correction ids                                                                                                                                                             | migration plan, integrity audit       |

Rule for new text: write "scenario R12", "reconciliation query 10", "transfer reconciliation R10", "checklist item
R-1", "design decision D-14" or "checklist item D-14" rather than the bare id. Transfer reconciliation R10-R12 are
the transfer-specific cases of audit completeness; AC-14 to AC-16 generalise them ("R10 = AC-14, R11 = AC-15,
R12 = AC-16, restricted to transfers").

## How to read the counts

- **Prototype #3, single-writer run: 240 asserting results = 225 batch scenarios + 15 value assertions.** No unexpected result.
- A **batch scenario** runs a list of statements as one atomic batch and asserts either _commit_ (`expect=ok`) or _abort with a named error_ / _abort for any reason_ (`expect=fail`), and, on abort, that the whole database is unchanged. Some scenarios with `expect=ok` assert **only** that the batch committed (56 of them); their effects are covered only if a later value assertion or a reconciliation query checks them.
- A **value assertion** (`chk`) compares values read back from the database to expected values (ids ending `b`/`c` in several groups, SU23, RC1b to RC28b).
- **1 line is informational and is not counted** (RC28: a listing).
- Test ids are reused for variants (RC19: five variants, RC21: four); the scenario name is the unique key.
- Group 3 simulates the Worker with statement lists; the Worker does not exist.
- **Prototype #4** (transfer-line unit snapshot lifecycle, late insertion, receiving and cancellation; last section of this file): 66 asserting results, 66 as expected, a separate script; it is **not** included in the 240.
- **Prototype #5** (line deletion and combined transfer integrity, last section of this file): 92 asserting results in the documented design (94 in the variant without the delete trigger), all as expected, a separate script; it is **not** included in the 240.
- **Prototype #6** (zero-row updates, all seven movement source columns, header deletion, snapshot factors; last section of this file): 92 asserting results, all as expected, a separate script; it is **not** included in the 240.
- **Concurrency** (`demo3_conc.py`): 6 experiments, 6 as expected (SQLite file lock; not a D1 run). Prototype #2: 50 of 50. Prototype #1: 24 labelled scenarios, exits 0. #1 and #2 model the earlier guard design and are history; #3 wins where they differ.

## Counts by group

| Group                                                                                         | Asserting results | Batch scenarios | Value assertions |
| --------------------------------------------------------------------------------------------- | ----------------- | --------------- | ---------------- |
| A. Sale sealing, credit, discounts, abandon, idempotency, opening balance (SL1-SL20b)         | 30                | 30              | 0                |
| B. Balance equals ledger; forged and duplicate movements (B1-B6)                              | 8                 | 8               | 0                |
| C. Returns, refunds, return credit (R1-R17c)                                                  | 24                | 24              | 0                |
| D. Customer-payment, walk-in and return-credit voids (V1-V11)                                 | 12                | 12              | 0                |
| E. Expenses (X1-X8)                                                                           | 8                 | 8               | 0                |
| F1. Purchases (U1-U4)                                                                         | 4                 | 4               | 0                |
| F2. Stock adjustments and opening stock (A1-A6)                                               | 6                 | 6               | 0                |
| F3. Production (P1-P5)                                                                        | 6                 | 6               | 0                |
| G. Unsealed sale holds no money (US1-US7b)                                                    | 10                | 10              | 0                |
| TEST GROUP 1. Receipt fields: amount, payment id, method, cash account, reference (RC1-RC28b) | 45                | 36              | 9                |
| TEST GROUP 2. Unsealed purchase and supplier-payment ordering (SU1-SU23, incl. SU17c)         | 28                | 22              | 6                |
| TEST GROUP 3. Incomplete and mis-ordered Worker batches (WB1-WB54)                            | 59                | 59              | 0                |
| **Total**                                                                                     | **240**           | **225**         | **15**           |

Informational, not counted: `RC28 listing: cash rows by account versus receipts declared by posted sales (stand-alone payments are in the cash side only; the asserting check is RC28b)`: cash rows by account=[('CA-LA', 164500), ('CA-LA2', 1000)]; declared receipts of posted sales=[('CA-LA', 166400), ('CA-LA2', 3000)]

## A. Sale sealing, credit, discounts, abandon, idempotency, opening balance (SL1-SL20b): 30 rows

| #   | Id    | Name                                                                  | Kind     | Expect                    | Result | Evidence (actual outcome)                                                                                         |
| --- | ----- | --------------------------------------------------------------------- | -------- | ------------------------- | ------ | ----------------------------------------------------------------------------------------------------------------- |
| 1   | SL1   | sale with no lines cannot be sealed                                   | scenario | sale_has_no_lines         | PASS   | ROLLED BACK -> sale_has_no_lines                                                                                  |
| 2   | SL2   | header total differs from the lines                                   | scenario | total_mismatch            | PASS   | ROLLED BACK -> total_mismatch                                                                                     |
| 3   | SL3   | direct INSERT with status 'posted' is refused                         | scenario | document_not_unsealed     | PASS   | ROLLED BACK -> document_not_unsealed                                                                              |
| 4   | SL4   | line added to an already sealed sale                                  | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 5   | SL4b  | ... now try to add a line                                             | scenario | document_not_unsealed     | PASS   | ROLLED BACK -> document_not_unsealed                                                                              |
| 6   | SL5   | Worker forgets the seal: batch commits but the sale is inert          | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 7   | SL5b  | seal it later (the same single UPDATE)                                | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 8   | SL5c  | seal again                                                            | scenario | bad_state                 | PASS   | ROLLED BACK -> bad_state                                                                                          |
| 9   | SL6   | walk-in sale with no payment cannot be sealed                         | scenario | walk_in_not_paid_in_full  | PASS   | ROLLED BACK -> walk_in_not_paid_in_full                                                                           |
| 10  | SL7   | walk-in sale with its payment seals                                   | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 11  | SL7b  | walk-in sale whose declared receipt is not the full total             | scenario | walk_in_not_paid_in_full  | PASS   | ROLLED BACK -> walk_in_not_paid_in_full                                                                           |
| 12  | SL8   | credit sale to a customer without credit                              | scenario | credit_not_allowed        | PASS   | ROLLED BACK -> credit_not_allowed                                                                                 |
| 13  | SL8b  | same customer, paid in full at sale time                              | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 14  | SL9   | block mode: sale pushing C1 over the limit                            | scenario | credit_limit_exceeded     | PASS   | ROLLED BACK -> credit_limit_exceeded                                                                              |
| 15  | SL9b  | block mode: a stated override reason does NOT help                    | scenario | credit_limit_exceeded     | PASS   | ROLLED BACK -> credit_limit_exceeded                                                                              |
| 16  | SL10  | warn mode, no reason                                                  | scenario | credit_override_required  | PASS   | ROLLED BACK -> credit_override_required                                                                           |
| 17  | SL10b | warn mode, reason too short (CHECK)                                   | scenario | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: credit_override_reason IS NULL OR length(trim(credit_override_reason))>=5 |
| 18  | SL11  | warn mode, reason given -> posts (flagged by its reason)              | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 19  | SL12b | a per-location row ('warn' for LA) overrides the company-wide 'block' | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 20  | SL12  | back in block mode the same sale is refused                           | scenario | credit_limit_exceeded     | PASS   | ROLLED BACK -> credit_limit_exceeded                                                                              |
| 21  | SL13  | discounts switched off, sale carries a discount                       | scenario | discounts_disabled        | PASS   | ROLLED BACK -> discounts_disabled                                                                                 |
| 22  | SL14  | line discount larger than the line (CHECK line_total>=0)              | scenario | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: line_total_paisa>=0                                                       |
| 23  | SL15  | oversell: seal fails, whole batch rolls back, nothing remains         | scenario | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: quantity_milli>=0                                                         |
| 24  | SL16  | abandon an unsealed sale (void)                                       | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 25  | SL17  | retry with the same idempotency key                                   | scenario | fail                      | PASS   | ROLLED BACK -> UNIQUE constraint failed: sales.idempotency_key                                                    |
| 26  | SL18  | opening-balance sale that has a line                                  | scenario | opening_balance_has_lines | PASS   | ROLLED BACK -> opening_balance_has_lines                                                                          |
| 27  | SL18b | opening-balance sale (no lines) seals                                 | scenario | ok                        | PASS   | COMMITTED                                                                                                         |
| 28  | SL19  | edit the header of a posted sale                                      | scenario | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                          |
| 29  | SL20  | edit a posted line                                                    | scenario | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                          |
| 30  | SL20b | delete a posted line                                                  | scenario | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                          |

## B. Balance equals ledger; forged and duplicate movements (B1-B6): 8 rows

| #   | Id  | Name                                                            | Kind     | Expect                   | Result | Evidence (actual outcome)                                                                            |
| --- | --- | --------------------------------------------------------------- | -------- | ------------------------ | ------ | ---------------------------------------------------------------------------------------------------- |
| 1   | B1  | direct INSERT into stock_balances                               | scenario | fail                     | PASS   | ROLLED BACK -> balance_not_from_ledger                                                               |
| 2   | B2  | direct UPDATE of a balance                                      | scenario | balance_not_from_ledger  | PASS   | ROLLED BACK -> balance_not_from_ledger                                                               |
| 3   | B3  | direct DELETE of a balance                                      | scenario | balance_delete_forbidden | PASS   | ROLLED BACK -> balance_delete_forbidden                                                              |
| 4   | B4  | point last_movement_id at an older movement                     | scenario | fail                     | PASS   | ROLLED BACK -> balance_not_from_ledger                                                               |
| 5   | B5  | forged movement                                                 | scenario | movement_inconsistent    | PASS   | ROLLED BACK -> movement_inconsistent                                                                 |
| 6   | B5b | movement of type opening_balance without an adjustment document | scenario | movement_inconsistent    | PASS   | ROLLED BACK -> movement_inconsistent                                                                 |
| 7   | B5c | sale_issue movement duplicated for a posted line                | scenario | fail                     | PASS   | ROLLED BACK -> UNIQUE constraint failed: stock_movements.sale_item_id, stock_movements.movement_type |
| 8   | B6  | edit / delete the ledger                                        | scenario | ledger_append_only       | PASS   | ROLLED BACK -> ledger_append_only                                                                    |

## C. Returns, refunds, return credit (R1-R17c): 24 rows

| #   | Id   | Name                                                                                | Kind     | Expect                          | Result | Evidence (actual outcome)                                                                                                    |
| --- | ---- | ----------------------------------------------------------------------------------- | -------- | ------------------------------- | ------ | ---------------------------------------------------------------------------------------------------------------------------- |
| 1   | R1   | return without lines                                                                | scenario | return_has_no_lines             | PASS   | ROLLED BACK -> return_has_no_lines                                                                                           |
| 2   | R2   | return more than was sold                                                           | scenario | fail                            | PASS   | ROLLED BACK -> return_exceeds_sold                                                                                           |
| 3   | R3   | line credit not the proportional amount                                             | scenario | return_credit_mismatch          | PASS   | ROLLED BACK -> return_credit_mismatch                                                                                        |
| 4   | R4   | return total differs from the lines                                                 | scenario | return_total_mismatch           | PASS   | ROLLED BACK -> return_total_mismatch                                                                                         |
| 5   | R5   | split of the credit does not add up (CHECK)                                         | scenario | fail                            | PASS   | ROLLED BACK -> CHECK constraint failed: total_credit_paisa=credit_to_invoice_paisa+refund_cash_paisa+credit_on_account_paisa |
| 6   | R6   | walk-in sale: credit on account refused (CHECK)                                     | scenario | fail                            | PASS   | ROLLED BACK -> CHECK constraint failed: customer_id IS NOT NULL OR (credit_on_account_paisa=0 AND credit_to_invoice_paisa=0) |
| 7   | R6b  | walk-in sale: cash refund only                                                      | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 8   | R7   | valid return: 1.000 back = 10000 -> invoice 4000, cash 3000, credit on account 3000 | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 9   | R8   | forge a return_credit payment by hand (return RT7 already has one)                  | scenario | fail                            | PASS   | ROLLED BACK -> UNIQUE constraint failed: customer_payments.sale_return_id                                                    |
| 10  | R8b  | forge a return_credit payment for a return with no credit on account                | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 11  | R8c  | ... then insert a return_credit payment for RT8 by hand                             | scenario | return_credit_mismatch          | PASS   | ROLLED BACK -> return_credit_mismatch                                                                                        |
| 12  | R9   | hand-made cash row for a refund that is not on the return                           | scenario | fail                            | PASS   | ROLLED BACK -> cash_row_inconsistent                                                                                         |
| 13  | R10  | damaged_writeoff creates no stock                                                   | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 14  | R11  | allocate the return-credit payment to another invoice of C4                         | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 15  | R12  | void return RT7 while its credit is partly used                                     | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                                                               |
| 16  | R12b | reverse the allocation, then void RT7 (one batch)                                   | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 17  | R13  | void the return twice                                                               | scenario | bad_state                       | PASS   | ROLLED BACK -> bad_state                                                                                                     |
| 18  | R14  | void a sale that still has a posted return                                          | scenario | void_blocked_active_returns     | PASS   | ROLLED BACK -> void_blocked_active_returns                                                                                   |
| 19  | R15  | return against an unsealed/void sale                                                | scenario | return_sale_mismatch            | PASS   | ROLLED BACK -> return_sale_mismatch                                                                                          |
| 20  | R16  | return with credit on account that stays posted                                     | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 21  | R16b | direct void of its return_credit payment                                            | scenario | return_credit_void_via_return   | PASS   | ROLLED BACK -> return_credit_void_via_return                                                                                 |
| 22  | R17  | setup: 2.000 MUG found at LA                                                        | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 23  | R17b | return 1.000 MUG (restock) -> stock 1000                                            | scenario | ok                              | PASS   | COMMITTED                                                                                                                    |
| 24  | R17c | void the return: its restock cannot be reversed (stock would go negative)           | scenario | fail                            | PASS   | ROLLED BACK -> CHECK constraint failed: quantity_milli>=0                                                                    |

## D. Customer-payment, walk-in and return-credit voids (V1-V11): 12 rows

| #   | Id   | Name                                                                                        | Kind     | Expect                          | Result | Evidence (actual outcome)                      |
| --- | ---- | ------------------------------------------------------------------------------------------- | -------- | ------------------------------- | ------ | ---------------------------------------------- |
| 1   | V1   | void a payment that has an active allocation                                                | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations |
| 2   | V2   | reverse the allocation, then void the payment -> cash reversal                              | scenario | ok                              | PASS   | COMMITTED                                      |
| 3   | V3   | void a payment twice                                                                        | scenario | bad_state                       | PASS   | ROLLED BACK -> bad_state                       |
| 4   | V4   | un-void (void -> posted)                                                                    | scenario | bad_state                       | PASS   | ROLLED BACK -> bad_state                       |
| 5   | V5   | edit amount of a posted payment                                                             | scenario | posted_document_immutable       | PASS   | ROLLED BACK -> posted_document_immutable       |
| 6   | V6   | void a customer sale with an active allocation                                              | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations |
| 7   | V7   | void the walk-in payment on its own (sale still posted)                                     | scenario | walk_in_payment_void_via_sale   | PASS   | ROLLED BACK -> walk_in_payment_void_via_sale   |
| 8   | V8   | reverse the walk-in allocation on its own                                                   | scenario | walk_in_allocation_fixed        | PASS   | ROLLED BACK -> walk_in_allocation_fixed        |
| 9   | V9   | void the walk-in sale -> allocation reversed, payment voided, cash reversed, stock restored | scenario | ok                              | PASS   | COMMITTED                                      |
| 10  | V10  | void the walk-in sale again                                                                 | scenario | bad_state                       | PASS   | ROLLED BACK -> bad_state                       |
| 11  | V10b | walk-in sale W2 has a posted return, so it cannot be voided                                 | scenario | void_blocked_active_returns     | PASS   | ROLLED BACK -> void_blocked_active_returns     |
| 12  | V11  | walk-in sale with a posted return cannot be voided                                          | scenario | void_blocked_active_returns     | PASS   | ROLLED BACK -> void_blocked_active_returns     |

## E. Expenses (X1-X8): 8 rows

| #   | Id  | Name                                                                                   | Kind     | Expect                    | Result | Evidence (actual outcome)                                             |
| --- | --- | -------------------------------------------------------------------------------------- | -------- | ------------------------- | ------ | --------------------------------------------------------------------- |
| 1   | X1  | expense posts and creates its cash row                                                 | scenario | ok                        | PASS   | COMMITTED                                                             |
| 2   | X2  | hand-made duplicate cash row for the expense                                           | scenario | fail                      | PASS   | ROLLED BACK -> UNIQUE constraint failed: cash_transactions.expense_id |
| 3   | X3  | hand-made cash row with the wrong amount                                               | scenario | fail                      | PASS   | ROLLED BACK -> cash_row_inconsistent                                  |
| 4   | X4  | edit expense amount                                                                    | scenario | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                              |
| 5   | X5  | void expense -> exact cash reversal                                                    | scenario | ok                        | PASS   | COMMITTED                                                             |
| 6   | X6  | void expense twice                                                                     | scenario | bad_state                 | PASS   | ROLLED BACK -> bad_state                                              |
| 7   | X7  | cash reversal for an expense that is NOT void                                          | scenario | fail                      | PASS   | ROLLED BACK -> cash_row_inconsistent                                  |
| 8   | X8  | expense with no balance in the cash account (cash may go negative: open question Q-43) | scenario | ok                        | PASS   | COMMITTED                                                             |

## F1. Purchases (U1-U4): 4 rows

| #   | Id  | Name                                    | Kind     | Expect                | Result | Evidence (actual outcome)            |
| --- | --- | --------------------------------------- | -------- | --------------------- | ------ | ------------------------------------ |
| 1   | U1  | purchase with no lines cannot be sealed | scenario | purchase_has_no_lines | PASS   | ROLLED BACK -> purchase_has_no_lines |
| 2   | U2  | purchase header total != lines          | scenario | total_mismatch        | PASS   | ROLLED BACK -> total_mismatch        |
| 3   | U3  | purchase seals and receives stock       | scenario | ok                    | PASS   | COMMITTED                            |
| 4   | U4  | void purchase -> reversal               | scenario | ok                    | PASS   | COMMITTED                            |

## F2. Stock adjustments and opening stock (A1-A6): 6 rows

| #   | Id  | Name                                                              | Kind     | Expect                  | Result | Evidence (actual outcome)                                                                                  |
| --- | --- | ----------------------------------------------------------------- | -------- | ----------------------- | ------ | ---------------------------------------------------------------------------------------------------------- |
| 1   | A1  | adjustment without lines                                          | scenario | adjustment_has_no_lines | PASS   | ROLLED BACK -> adjustment_has_no_lines                                                                     |
| 2   | A2  | second opening-stock document for the same location               | scenario | fail                    | PASS   | ROLLED BACK -> UNIQUE constraint failed: stock_adjustments.location_id                                     |
| 3   | A3  | opening stock with a negative line                                | scenario | opening_stock_negative  | PASS   | ROLLED BACK -> opening_stock_negative                                                                      |
| 4   | A4  | write-off of 100 units (adjustment_out) posts and moves stock     | scenario | ok                      | PASS   | COMMITTED                                                                                                  |
| 5   | A5  | write-off larger than stock                                       | scenario | fail                    | PASS   | ROLLED BACK -> CHECK constraint failed: quantity_milli>=0                                                  |
| 6   | A6  | hand-made adjustment movement for a posted adjustment (duplicate) | scenario | fail                    | PASS   | ROLLED BACK -> UNIQUE constraint failed: stock_movements.adjustment_item_id, stock_movements.movement_type |

## F3. Production (P1-P5): 6 rows

| #   | Id  | Name                                                  | Kind     | Expect                  | Result | Evidence (actual outcome)                                 |
| --- | --- | ----------------------------------------------------- | -------- | ----------------------- | ------ | --------------------------------------------------------- |
| 1   | P1  | production batch with no materials cannot be sealed   | scenario | production_no_materials | PASS   | ROLLED BACK -> production_no_materials                    |
| 2   | P2  | batch + usage (actual 1200, wastage 200) + output 800 | scenario | ok                      | PASS   | COMMITTED                                                 |
| 3   | P3  | usage added after seal                                | scenario | document_not_unsealed   | PASS   | ROLLED BACK -> document_not_unsealed                      |
| 4   | P4  | void batch after its output was sold                  | scenario | ok                      | PASS   | COMMITTED                                                 |
| 5   | P4b | ... void PB2 (output already sold)                    | scenario | fail                    | PASS   | ROLLED BACK -> CHECK constraint failed: quantity_milli>=0 |
| 6   | P5  | void PB1 -> reversal rows                             | scenario | ok                      | PASS   | COMMITTED                                                 |

## G. Unsealed sale holds no money (US1-US7b): 10 rows

| #   | Id   | Name                                                                                | Kind     | Expect                   | Result | Evidence (actual outcome)                                                                                                 |
| --- | ---- | ----------------------------------------------------------------------------------- | -------- | ------------------------ | ------ | ------------------------------------------------------------------------------------------------------------------------- |
| 1   | US1  | Worker forgets the seal on a sale that declares a 4000 receipt                      | scenario | ok                       | PASS   | COMMITTED                                                                                                                 |
| 2   | US2  | hand-made payment + allocation aimed at the unsealed sale S9                        | scenario | allocation_not_allowed   | PASS   | ROLLED BACK -> allocation_not_allowed                                                                                     |
| 3   | US3  | hand-made walk-in payment for an unsealed walk-in sale                              | scenario | walk_in_payment_mismatch | PASS   | ROLLED BACK -> walk_in_payment_mismatch                                                                                   |
| 4   | US4  | receipt larger than the sale total (CHECK)                                          | scenario | fail                     | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL) |
| 5   | US4b | receipt amount without a payment id (CHECK)                                         | scenario | fail                     | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL) |
| 6   | US5  | abandon the unsealed sale S9 (nothing to reverse)                                   | scenario | ok                       | PASS   | COMMITTED                                                                                                                 |
| 7   | US5b | ... and W9                                                                          | scenario | ok                       | PASS   | COMMITTED                                                                                                                 |
| 8   | US6  | sale with a receipt is sealed: payment, allocation and cash row appear together     | scenario | ok                       | PASS   | COMMITTED                                                                                                                 |
| 9   | US7  | declared receipt counts at the seal: 10000 of 150000 still leaves C1 over the limit | scenario | credit_limit_exceeded    | PASS   | ROLLED BACK -> credit_limit_exceeded                                                                                      |
| 10  | US7b | ... paid in full by the declared receipt there is no credit use, so it posts        | scenario | ok                       | PASS   | COMMITTED                                                                                                                 |

## TEST GROUP 1. Receipt fields: amount, payment id, method, cash account, reference (RC1-RC28b): 45 rows

| #   | Id     | Name                                                                                                        | Kind      | Expect                    | Result | Evidence (actual outcome)                                                                                                                            |
| --- | ------ | ----------------------------------------------------------------------------------------------------------- | --------- | ------------------------- | ------ | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | RC1    | sale with a bank_transfer receipt into the LA bank account, with a reference                                | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 2   | RC1b   | payment, allocation, cash row and counter all carry the declared fields                                     | assertion | values                    | PASS   | payment=('RP1', 'C3', 'LA', 2000, 'bank_transfer', 'CA-LA2', 'TRX-77', 0) cash=[(2000, 'CA-LA2', 'customer_receipt', 'LA')] alloc=[(2000, 'active')] |
| 3   | RC2.1  | receipt method cash                                                                                         | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 4   | RC2.1b | payment carries method, account and reference                                                               | assertion | values                    | PASS   | ('cash', 'CA-LA', None)                                                                                                                              |
| 5   | RC2.2  | receipt method cheque                                                                                       | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 6   | RC2.2b | payment carries method, account and reference                                                               | assertion | values                    | PASS   | ('cheque', 'CA-LA', 'CHQ-1042')                                                                                                                      |
| 7   | RC2.3  | receipt method mobile_wallet                                                                                | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 8   | RC2.3b | payment carries method, account and reference                                                               | assertion | values                    | PASS   | ('mobile_wallet', 'CA-LA2', 'WAL-9')                                                                                                                 |
| 9   | RC3    | walk-in sale paid by cheque with a reference                                                                | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 10  | RC3b   | walk-in payment bound to its sale and carrying the fields                                                   | assertion | values                    | PASS   | (None, 'RW1', 2000, 'cheque', 'CA-LA', 'CHQ-7')                                                                                                      |
| 11  | RC4    | receipt method return_credit is not a receipt method                                                        | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_method IN('cash','bank_transfer','cheque','mobile_wallet')                                           |
| 12  | RC5    | unknown method                                                                                              | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_method IN('cash','bank_transfer','cheque','mobile_wallet')                                           |
| 13  | RC6    | amount without method                                                                                       | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 14  | RC7    | amount without cash account                                                                                 | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 15  | RC8    | amount without payment id                                                                                   | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 16  | RC9    | method but no amount                                                                                        | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 17  | RC10   | cash account but no amount                                                                                  | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 18  | RC11   | reference but no amount                                                                                     | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 19  | RC12   | blank reference with an amount                                                                              | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 20  | RC13   | cash account of another location (composite FK)                                                             | scenario  | fail                      | PASS   | ROLLED BACK -> FOREIGN KEY constraint failed                                                                                                         |
| 21  | RC14   | unknown cash account                                                                                        | scenario  | fail                      | PASS   | ROLLED BACK -> FOREIGN KEY constraint failed                                                                                                         |
| 22  | RC15   | receipt larger than the total                                                                               | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: receipt_paisa<=total_paisa AND (receipt_paisa>0)=(receipt_payment_id IS NOT NULL)                            |
| 23  | RC16   | receipt_payment_id equal to an existing payment: seal aborts and the whole batch (sale included) rolls back | scenario  | fail                      | PASS   | ROLLED BACK -> UNIQUE constraint failed: customer_payments.id                                                                                        |
| 24  | RC17   | receipt_payment_id reused by a second sale                                                                  | scenario  | fail                      | PASS   | ROLLED BACK -> UNIQUE constraint failed: sales.receipt_payment_id                                                                                    |
| 25  | RC18   | declare a receipt, forget the seal (header only)                                                            | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 26  | RC19   | edit receipt_paisa of the unsealed header                                                                   | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 27  | RC19   | edit receipt_method of the unsealed header                                                                  | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 28  | RC19   | edit receipt_cash_account_id of the unsealed header                                                         | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 29  | RC19   | edit receipt_reference_no of the unsealed header                                                            | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 30  | RC19   | edit receipt_payment_id of the unsealed header                                                              | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 31  | RC20   | seal it: the declared fields are used exactly                                                               | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 32  | RC20b  | payment equals the header as declared before the (forgotten) seal                                           | assertion | values                    | PASS   | (400, 'cheque', 'CA-LA', 'CHQ-1')                                                                                                                    |
| 33  | RC21   | edit amount_paisa of the posted payment                                                                     | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 34  | RC21   | edit method of the posted payment                                                                           | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 35  | RC21   | edit cash_account_id of the posted payment                                                                  | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 36  | RC21   | edit reference_no of the posted payment                                                                     | scenario  | posted_document_immutable | PASS   | ROLLED BACK -> posted_document_immutable                                                                                                             |
| 37  | RC22   | hand-made payment without a cash account                                                                    | scenario  | fail                      | PASS   | ROLLED BACK -> CHECK constraint failed: (method='return_credit')=(cash_account_id IS NULL)                                                           |
| 38  | RC23   | hand-made payment with another location's account                                                           | scenario  | fail                      | PASS   | ROLLED BACK -> FOREIGN KEY constraint failed                                                                                                         |
| 39  | RC24   | hand-made second cash row for a sale payment, other account                                                 | scenario  | fail                      | PASS   | ROLLED BACK -> cash_row_inconsistent                                                                                                                 |
| 40  | RC25   | hand-made cash row for a sale payment in the wrong account (no original row exists for RX3)                 | scenario  | fail                      | PASS   | ROLLED BACK -> cash_row_inconsistent                                                                                                                 |
| 41  | RC26   | reverse the allocation of RP1 and void the payment                                                          | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 42  | RC26b  | original and reversal cash rows are in the same account and cancel                                          | assertion | values                    | PASS   | [('customer_receipt', 2000, 'CA-LA2'), ('reversal', -2000, 'CA-LA2')]                                                                                |
| 43  | RC27   | void the walk-in sale RW1: the cascade reverses the cash row in the cheque's account                        | scenario  | ok                        | PASS   | COMMITTED                                                                                                                                            |
| 44  | RC27b  | walk-in original and reversal rows share the account                                                        | assertion | values                    | PASS   | [('customer_receipt', 2000, 'CA-LA'), ('reversal', -2000, 'CA-LA')]                                                                                  |
| 45  | RC28b  | account CA-LA2: cash total equals the receipts declared for it by posted sales                              | assertion | values                    | PASS   | cash=1000 declared=1000                                                                                                                              |

## TEST GROUP 2. Unsealed purchase and supplier-payment ordering (SU1-SU23, incl. SU17c): 28 rows

| #   | Id    | Name                                                                                                                                                                  | Kind      | Expect                          | Result | Evidence (actual outcome)                                                            |
| --- | ----- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------- | ------------------------------- | ------ | ------------------------------------------------------------------------------------ |
| 1   | SU1   | wrong order: payment and allocation BEFORE the seal -> allocation refused, whole batch rolls back (purchase too)                                                      | scenario  | allocation_not_allowed          | PASS   | ROLLED BACK -> allocation_not_allowed                                                |
| 2   | SU1b  | nothing remained after SU1                                                                                                                                            | assertion | values                          | PASS   |                                                                                      |
| 3   | SU2   | correct order: purchase, lines, SEAL, then payment and allocation                                                                                                     | scenario  | ok                              | PASS   | COMMITTED                                                                            |
| 4   | SU2b  | purchase posted and paid 700, payment fully allocated, cash row -700 in CA-LA2, one receipt movement                                                                  | assertion | values                          | PASS   | ('posted:700', 0, [(-700, 'CA-LA2')], 1)                                             |
| 5   | SU3   | seal omitted, payment inserted but no allocation: commits; the purchase is inert, the payment is plain money out                                                      | scenario  | ok                              | PASS   | COMMITTED                                                                            |
| 6   | SU3b  | purchase unsealed, no stock, payment wholly unallocated, no allocation                                                                                                | assertion | values                          | PASS   | ('unsealed', 0, 700, 0)                                                              |
| 7   | SU4   | later: allocate that payment to the still-unsealed purchase -> refused                                                                                                | scenario  | allocation_not_allowed          | PASS   | ROLLED BACK -> allocation_not_allowed                                                |
| 8   | SU5   | seal it later, then allocate                                                                                                                                          | scenario  | ok                              | PASS   | COMMITTED                                                                            |
| 9   | SU6   | seal omitted and allocation attempted in the same batch -> whole batch refused                                                                                        | scenario  | allocation_not_allowed          | PASS   | ROLLED BACK -> allocation_not_allowed                                                |
| 10  | SU7   | purchase with no lines, then the seal -> refused, and the payment queued after it never runs                                                                          | scenario  | purchase_has_no_lines           | PASS   | ROLLED BACK -> purchase_has_no_lines                                                 |
| 11  | SU8   | purchase sealed, payment, allocation larger than the purchase total -> CHECK                                                                                          | scenario  | fail                            | PASS   | ROLLED BACK -> CHECK constraint failed: paid_paisa BETWEEN 0 AND total_paisa         |
| 12  | SU9   | allocation larger than the payment -> CHECK                                                                                                                           | scenario  | fail                            | PASS   | ROLLED BACK -> CHECK constraint failed: unallocated_paisa BETWEEN 0 AND amount_paisa |
| 13  | SU10  | allocation to another supplier's purchase                                                                                                                             | scenario  | allocation_not_allowed          | PASS   | ROLLED BACK -> allocation_not_allowed                                                |
| 14  | SU11  | post SP-E properly (sealed; payment 300 allocated)                                                                                                                    | scenario  | ok                              | PASS   | COMMITTED                                                                            |
| 15  | SU12  | forge purchases.paid_paisa                                                                                                                                            | scenario  | counter_forged                  | PASS   | ROLLED BACK -> counter_forged                                                        |
| 16  | SU13  | forge supplier_payments.unallocated_paisa                                                                                                                             | scenario  | counter_forged                  | PASS   | ROLLED BACK -> counter_forged                                                        |
| 17  | SU14  | void SP-E while its allocation is active                                                                                                                              | scenario  | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                       |
| 18  | SU15  | void the payment SPY5 while its allocation is active                                                                                                                  | scenario  | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                       |
| 19  | SU16  | void the purchase first, reversal of the allocation second (wrong order)                                                                                              | scenario  | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                       |
| 20  | SU17  | reverse the allocation, void the purchase and void the payment, in the right order (this row asserts only that the batch commits; SU17b and SU17c assert the effects) | scenario  | ok                              | PASS   | COMMITTED                                                                            |
| 21  | SU17b | supplier cash original and reversal in the same account                                                                                                               | assertion | values                          | PASS   | [('supplier_payment', -300, 'CA-LA'), ('reversal', 300, 'CA-LA')]                    |
| 22  | SU17c | voiding purchase SP-E reverses its stock: one purchase_receipt +1000 and one reversal -1000, and the purchase is void                                                 | assertion | values                          | PASS   | [('purchase_receipt', 1000, 0), ('reversal', -1000, 1)]                              |
| 23  | SU18  | abandon an unsealed purchase (nothing attached to it)                                                                                                                 | scenario  | ok                              | PASS   | COMMITTED                                                                            |
| 24  | SU19  | supplier payment: cash account of another location (composite FK)                                                                                                     | scenario  | fail                            | PASS   | ROLLED BACK -> FOREIGN KEY constraint failed                                         |
| 25  | SU20  | supplier payment without a cash account                                                                                                                               | scenario  | fail                            | PASS   | ROLLED BACK -> NOT NULL constraint failed: supplier_payments.cash_account_id         |
| 26  | SU21  | hand-made duplicate cash row for a supplier payment                                                                                                                   | scenario  | fail                            | PASS   | ROLLED BACK -> UNIQUE constraint failed: cash_transactions.supplier_payment_id       |
| 27  | SU22  | hand-made supplier cash row, wrong account, for a new payment                                                                                                         | scenario  | fail                            | PASS   | ROLLED BACK -> cash_row_inconsistent                                                 |
| 28  | SU23  | supplier balance identity holds for every supplier                                                                                                                    | assertion | values                          | PASS   | [('SUP1', 0, 0), ('SUP2', 0, 0)]                                                     |

## TEST GROUP 3. Incomplete and mis-ordered Worker batches (WB1-WB54): 59 rows

| #   | Id    | Name                                                                                                              | Kind     | Expect                          | Result | Evidence (actual outcome)                                                                                                                             |
| --- | ----- | ----------------------------------------------------------------------------------------------------------------- | -------- | ------------------------------- | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | WB1   | sale: full batch                                                                                                  | scenario | ok                              | PASS   | COMMITTED facts {'status': 'posted', 'pay': 1, 'alloc': 1, 'cash': 1, 'moves': 1}                                                                     |
| 2   | WB2   | sale: header omitted                                                                                              | scenario | fail                            | PASS   | ROLLED BACK -> document_not_unsealed                                                                                                                  |
| 3   | WB3   | sale: lines omitted                                                                                               | scenario | sale_has_no_lines               | PASS   | ROLLED BACK -> sale_has_no_lines                                                                                                                      |
| 4   | WB4   | sale: SEAL omitted -> commits, inert, nothing else recorded                                                       | scenario | ok                              | PASS   | COMMITTED facts {'status': 'unsealed', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}                                                                   |
| 5   | WB5   | sale: seal before the lines                                                                                       | scenario | sale_has_no_lines               | PASS   | ROLLED BACK -> sale_has_no_lines                                                                                                                      |
| 6   | WB6   | sale: lines after the seal                                                                                        | scenario | document_not_unsealed           | PASS   | ROLLED BACK -> document_not_unsealed                                                                                                                  |
| 7   | WB7   | sale: seal BEFORE the header (0-row UPDATE is silent) -> commits an inert sale                                    | scenario | ok                              | PASS   | COMMITTED facts {'status': 'unsealed', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}                                                                   |
| 8   | WB8   | sale: seal twice                                                                                                  | scenario | bad_state                       | PASS   | ROLLED BACK -> bad_state                                                                                                                              |
| 9   | WB9   | sale on credit, no receipt declared: valid                                                                        | scenario | ok                              | PASS   | COMMITTED facts {'status': 'posted', 'pay': None, 'alloc': 0, 'cash': None, 'moves': 1}                                                               |
| 10  | WB10a | sale left unsealed                                                                                                | scenario | ok                              | PASS   | COMMITTED                                                                                                                                             |
| 11  | WB10b | ... abandoned by one void statement, nothing to reverse                                                           | scenario | ok                              | PASS   | COMMITTED facts {'status': 'void', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}                                                                       |
| 12  | WB11  | walk-in: full batch                                                                                               | scenario | ok                              | PASS   | COMMITTED facts {'status': 'posted', 'pay': 1, 'alloc': 1, 'cash': 1, 'moves': 1}                                                                     |
| 13  | WB12  | walk-in: receipt not declared                                                                                     | scenario | walk_in_not_paid_in_full        | PASS   | ROLLED BACK -> walk_in_not_paid_in_full                                                                                                               |
| 14  | WB13  | walk-in: receipt short by 1                                                                                       | scenario | walk_in_not_paid_in_full        | PASS   | ROLLED BACK -> walk_in_not_paid_in_full                                                                                                               |
| 15  | WB14  | walk-in: SEAL omitted -> inert, no payment, no cash                                                               | scenario | ok                              | PASS   | COMMITTED facts {'status': 'unsealed', 'pay': 0, 'alloc': 0, 'cash': 0, 'moves': 0}                                                                   |
| 16  | WB15  | standalone payment + allocation: full                                                                             | scenario | ok                              | PASS   | COMMITTED facts {'un': 400, 'cash': 1}                                                                                                                |
| 17  | WB16  | standalone payment, allocation omitted -> valid customer credit                                                   | scenario | ok                              | PASS   | COMMITTED facts {'un': 500}                                                                                                                           |
| 18  | WB17  | allocation BEFORE its payment                                                                                     | scenario | fail                            | PASS   | ROLLED BACK -> allocation_not_allowed                                                                                                                 |
| 19  | WB18  | void payment: reversal of its allocation omitted                                                                  | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                                                                                        |
| 20  | WB19  | void payment: void BEFORE the reversal                                                                            | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                                                                                        |
| 21  | WB20  | void payment: right order                                                                                         | scenario | ok                              | PASS   | COMMITTED facts {'st': 'void', 'cash': 2}                                                                                                             |
| 22  | WB21  | void payment twice                                                                                                | scenario | bad_state                       | PASS   | ROLLED BACK -> bad_state                                                                                                                              |
| 23  | WB22a | sale with receipt posted (setup)                                                                                  | scenario | ok                              | PASS   | COMMITTED                                                                                                                                             |
| 24  | WB22  | void sale: allocation reversal omitted                                                                            | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                                                                                        |
| 25  | WB23  | void sale: void before the reversal                                                                               | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                                                                                        |
| 26  | WB24  | void sale: right order (money becomes customer credit; the payment itself stays posted)                           | scenario | ok                              | PASS   | COMMITTED facts {'sale': 'void', 'pay_un': 200, 'moves': 2}                                                                                           |
| 27  | WB25a | walk-in sale (setup)                                                                                              | scenario | ok                              | PASS   | COMMITTED                                                                                                                                             |
| 28  | WB25  | walk-in void: ONE statement does everything                                                                       | scenario | ok                              | PASS   | COMMITTED facts {'sale': 'void', 'pay': 'void', 'cash': 2}                                                                                            |
| 29  | WB26a | walk-in sale (setup)                                                                                              | scenario | ok                              | PASS   | COMMITTED                                                                                                                                             |
| 30  | WB26  | walk-in: the Worker tries to void the payment first (the 'obvious' order)                                         | scenario | walk_in_payment_void_via_sale   | PASS   | ROLLED BACK -> walk_in_payment_void_via_sale                                                                                                          |
| 31  | WB27  | return source sale (setup)                                                                                        | scenario | ok                              | PASS   | COMMITTED                                                                                                                                             |
| 32  | WB28  | return: full batch                                                                                                | scenario | ok                              | PASS   | COMMITTED facts {'st': 'posted', 'mv': 1}                                                                                                             |
| 33  | WB29  | return: lines omitted                                                                                             | scenario | return_has_no_lines             | PASS   | ROLLED BACK -> return_has_no_lines                                                                                                                    |
| 34  | WB30  | return: SEAL omitted -> inert (no restock, no cash, and the source sale's credited_paisa counter does not change) | scenario | ok                              | PASS   | COMMITTED facts {'return_status': 'unsealed', 'declared_credit_to_invoice_on_unsealed_return': 400, 'restock_movements': 0, 'source_sale_credited_pai |
| 35  | WB31  | return: seal before the lines                                                                                     | scenario | return_has_no_lines             | PASS   | ROLLED BACK -> return_has_no_lines                                                                                                                    |
| 36  | WB32  | return: line after the seal                                                                                       | scenario | document_not_unsealed           | PASS   | ROLLED BACK -> document_not_unsealed                                                                                                                  |
| 37  | WB33  | return: more than was sold                                                                                        | scenario | return_exceeds_sold             | PASS   | ROLLED BACK -> return_exceeds_sold                                                                                                                    |
| 38  | WB34a | return with credit on account (setup)                                                                             | scenario | ok                              | PASS   | COMMITTED                                                                                                                                             |
| 39  | WB34b | use that credit on another invoice (setup)                                                                        | scenario | ok                              | PASS   | COMMITTED                                                                                                                                             |
| 40  | WB35  | void return: reversal of the credit's allocation omitted                                                          | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                                                                                        |
| 41  | WB36  | void return: void first                                                                                           | scenario | void_blocked_active_allocations | PASS   | ROLLED BACK -> void_blocked_active_allocations                                                                                                        |
| 42  | WB37  | void return: right order                                                                                          | scenario | ok                              | PASS   | COMMITTED facts {'st': 'void', 'cr': 'void'}                                                                                                          |
| 43  | WB38  | purchase + payment: full batch                                                                                    | scenario | ok                              | PASS   | COMMITTED facts {'st': 'posted:300', 'un': 0, 'mv': 1}                                                                                                |
| 44  | WB39  | purchase: lines omitted                                                                                           | scenario | purchase_has_no_lines           | PASS   | ROLLED BACK -> purchase_has_no_lines                                                                                                                  |
| 45  | WB40  | purchase: seal omitted but payment + allocation kept -> whole batch refused                                       | scenario | allocation_not_allowed          | PASS   | ROLLED BACK -> allocation_not_allowed                                                                                                                 |
| 46  | WB41  | purchase: payment and allocation before the seal                                                                  | scenario | allocation_not_allowed          | PASS   | ROLLED BACK -> allocation_not_allowed                                                                                                                 |
| 47  | WB42  | purchase: allocation omitted -> payment stays unallocated supplier credit (valid)                                 | scenario | ok                              | PASS   | COMMITTED facts {'st': 'posted:0', 'un': 300, 'mv': 1}                                                                                                |
| 48  | WB43  | purchase: payment omitted but allocation kept                                                                     | scenario | fail                            | PASS   | ROLLED BACK -> allocation_not_allowed                                                                                                                 |
| 49  | WB44  | purchase: seal omitted, no payment -> inert, no stock                                                             | scenario | ok                              | PASS   | COMMITTED facts {'st': 'unsealed:0', 'un': -1, 'mv': 0}                                                                                               |
| 50  | WB45  | production: full batch                                                                                            | scenario | ok                              | PASS   | COMMITTED facts {'st': 'posted', 'mv': 3}                                                                                                             |
| 51  | WB46  | production: usage omitted                                                                                         | scenario | production_no_materials         | PASS   | ROLLED BACK -> production_no_materials                                                                                                                |
| 52  | WB47  | production: seal omitted -> inert                                                                                 | scenario | ok                              | PASS   | COMMITTED facts {'st': 'unsealed', 'mv': 0}                                                                                                           |
| 53  | WB48  | production: usage after the seal                                                                                  | scenario | document_not_unsealed           | PASS   | ROLLED BACK -> document_not_unsealed                                                                                                                  |
| 54  | WB49  | adjustment: full batch                                                                                            | scenario | ok                              | PASS   | COMMITTED facts {'st': 'posted', 'mv': 1}                                                                                                             |
| 55  | WB50  | adjustment: lines omitted                                                                                         | scenario | adjustment_has_no_lines         | PASS   | ROLLED BACK -> adjustment_has_no_lines                                                                                                                |
| 56  | WB51  | adjustment: seal omitted -> inert                                                                                 | scenario | ok                              | PASS   | COMMITTED facts {'st': 'unsealed', 'mv': 0}                                                                                                           |
| 57  | WB52  | expense: posted                                                                                                   | scenario | ok                              | PASS   | COMMITTED facts {'cash': 1}                                                                                                                           |
| 58  | WB53  | expense: void, then void again in the same batch                                                                  | scenario | bad_state                       | PASS   | ROLLED BACK -> bad_state                                                                                                                              |
| 59  | WB54  | expense: void once                                                                                                | scenario | ok                              | PASS   | COMMITTED facts {'cash': 2}                                                                                                                           |

## The 22 reconciliation queries and their results

Each query counts violating rows; **0 means consistent**. Results are from the end of the 240-result single-writer run. The same 22 queries were also evaluated after each of the 59 WB scenarios (a non-zero value would have failed the scenario). They run on the reduced prototype schema. Apart from the concurrency control run (which shows over-settled invoices being detected), the queries were **not** themselves mutation-tested against injected corruption.

| #   | Check (title)                                                                                                           | Violating rows | SQL                                                                                                                                                                                                                                                                                                                                                                                                                             |
| --- | ----------------------------------------------------------------------------------------------------------------------- | -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | balance != SUM(ledger)                                                                                                  | **0**          | `SELECT COUNT(*) FROM stock_balances b WHERE b.quantity_milli<>(SELECT SUM(quantity_milli) FROM stock_movements m WHERE m.location_id=b.location_id AND m.item_id=b.item_id AND m.bucket=b.bucket)`                                                                                                                                                                                                                             |
| 2   | balance.last_movement is not the max-seq movement of its key                                                            | **0**          | `SELECT COUNT(*) FROM stock_balances b WHERE b.last_movement_id<>(SELECT id FROM stock_movements m WHERE m.location_id=b.location_id AND m.item_id=b.item_id AND m.bucket=b.bucket ORDER BY seq DESC LIMIT 1)`                                                                                                                                                                                                                  |
| 3   | ledger keys without a balance row                                                                                       | **0**          | `SELECT COUNT(*) FROM (SELECT DISTINCT location_id,item_id,bucket FROM stock_movements) k WHERE NOT EXISTS(SELECT 1 FROM stock_balances b WHERE b.location_id=k.location_id AND b.item_id=k.item_id AND b.bucket=k.bucket)`                                                                                                                                                                                                     |
| 4   | negative stock balances                                                                                                 | **0**          | `SELECT COUNT(*) FROM stock_balances WHERE quantity_milli<0`                                                                                                                                                                                                                                                                                                                                                                    |
| 5   | sales.paid != SUM(active allocations)                                                                                   | **0**          | `SELECT COUNT(*) FROM sales s WHERE paid_paisa<>(SELECT COALESCE(SUM(amount_paisa),0) FROM payment_allocations WHERE sale_id=s.id AND status='active')`                                                                                                                                                                                                                                                                         |
| 6   | sales.credited != SUM(posted returns credit_to_invoice)                                                                 | **0**          | `SELECT COUNT(*) FROM sales s WHERE credited_paisa<>(SELECT COALESCE(SUM(credit_to_invoice_paisa),0) FROM sale_returns WHERE sale_id=s.id AND status='posted')`                                                                                                                                                                                                                                                                 |
| 7   | payments.unallocated != amount - SUM(active allocations)                                                                | **0**          | `SELECT COUNT(*) FROM customer_payments p WHERE unallocated_paisa<>amount_paisa-(SELECT COALESCE(SUM(amount_paisa),0) FROM payment_allocations WHERE customer_payment_id=p.id AND status='active')`                                                                                                                                                                                                                             |
| 8   | sale_items.returned_* != SUM(posted return lines)                                                                       | **0**          | `SELECT COUNT(*) FROM sale_items i WHERE returned_base_qty_milli<>(SELECT COALESCE(SUM(ri.base_qty_milli),0) FROM return_items ri JOIN sale_returns r ON r.id=ri.sale_return_id WHERE ri.sale_item_id=i.id AND r.status='posted') OR returned_credit_paisa<>(SELECT COALESCE(SUM(ri.line_credit_paisa),0) FROM return_items ri JOIN sale_returns r ON r.id=ri.sale_return_id WHERE ri.sale_item_id=i.id AND r.status='posted')` |
| 9   | posted sale lines without their sale_issue movement                                                                     | **0**          | `SELECT COUNT(*) FROM sale_items i JOIN sales s ON s.id=i.sale_id WHERE s.status='posted' AND NOT EXISTS(SELECT 1 FROM stock_movements m WHERE m.sale_item_id=i.id AND m.movement_type='sale_issue')`                                                                                                                                                                                                                           |
| 10  | unsealed SALES holding sale_issue/sale-line stock movements or non-zero paid_paisa/credited_paisa counters (sales only) | **0**          | `SELECT (SELECT COUNT(*) FROM stock_movements m JOIN sale_items i ON i.id=m.sale_item_id JOIN sales s ON s.id=i.sale_id WHERE s.status='unsealed')+(SELECT COUNT(*) FROM sales WHERE status='unsealed' AND (paid_paisa<>0 OR credited_paisa<>0))`                                                                                                                                                                               |
| 11  | posted customer payments (not return_credit) without exactly one original cash row                                      | **0**          | `SELECT COUNT(*) FROM customer_payments p WHERE p.method<>'return_credit' AND (SELECT COUNT(*) FROM cash_transactions c WHERE c.customer_payment_id=p.id AND c.reverses_transaction_id IS NULL)<>1`                                                                                                                                                                                                                             |
| 12  | void customer payments without a cash reversal                                                                          | **0**          | `SELECT COUNT(*) FROM customer_payments p WHERE p.status='void' AND p.method<>'return_credit' AND NOT EXISTS(SELECT 1 FROM cash_transactions c WHERE c.customer_payment_id=p.id AND c.reverses_transaction_id IS NOT NULL)`                                                                                                                                                                                                     |
| 13  | return_credit payments missing for a posted return with credit on account                                               | **0**          | `SELECT COUNT(*) FROM sale_returns r WHERE r.status='posted' AND r.credit_on_account_paisa>0 AND NOT EXISTS(SELECT 1 FROM customer_payments p WHERE p.sale_return_id=r.id AND p.status='posted')`                                                                                                                                                                                                                               |
| 14  | payments or allocations pointing at an unsealed sale                                                                    | **0**          | `SELECT (SELECT COUNT(*) FROM payment_allocations a JOIN sales s ON s.id=a.sale_id WHERE s.status='unsealed')+(SELECT COUNT(*) FROM customer_payments p JOIN sales s ON s.id=p.walk_in_sale_id WHERE s.status='unsealed')`                                                                                                                                                                                                      |
| 15  | sale-created payments that differ from their sale header (amount, method, account, reference, customer, location)       | **0**          | `SELECT COUNT(*) FROM sales s JOIN customer_payments p ON p.id=s.receipt_payment_id WHERE s.status<>'unsealed' AND (p.amount_paisa<>s.receipt_paisa OR p.method<>s.receipt_method OR p.cash_account_id<>s.receipt_cash_account_id OR p.reference_no IS NOT s.receipt_reference_no OR p.customer_id IS NOT s.customer_id OR p.location_id<>s.location_id)`                                                                       |
| 16  | posted sales declaring a receipt whose payment is missing                                                               | **0**          | `SELECT COUNT(*) FROM sales s WHERE s.status='posted' AND s.receipt_paisa>0 AND NOT EXISTS(SELECT 1 FROM customer_payments p WHERE p.id=s.receipt_payment_id)`                                                                                                                                                                                                                                                                  |
| 17  | purchases.paid != SUM(active supplier allocations)                                                                      | **0**          | `SELECT COUNT(*) FROM purchases u WHERE paid_paisa<>(SELECT COALESCE(SUM(amount_paisa),0) FROM supplier_payment_allocations WHERE purchase_id=u.id AND status='active')`                                                                                                                                                                                                                                                        |
| 18  | supplier_payments.unallocated != amount - SUM(active allocations)                                                       | **0**          | `SELECT COUNT(*) FROM supplier_payments p WHERE unallocated_paisa<>amount_paisa-(SELECT COALESCE(SUM(amount_paisa),0) FROM supplier_payment_allocations WHERE supplier_payment_id=p.id AND status='active')`                                                                                                                                                                                                                    |
| 19  | supplier allocations pointing at an unsealed or void-without-reversal purchase                                          | **0**          | `SELECT COUNT(*) FROM supplier_payment_allocations a JOIN purchases u ON u.id=a.purchase_id WHERE a.status='active' AND u.status<>'posted'`                                                                                                                                                                                                                                                                                     |
| 20  | posted supplier payments without exactly one original cash row                                                          | **0**          | `SELECT COUNT(*) FROM supplier_payments p WHERE (SELECT COUNT(*) FROM cash_transactions c WHERE c.supplier_payment_id=p.id AND c.reverses_transaction_id IS NULL)<>1`                                                                                                                                                                                                                                                           |
| 21  | walk-in sales posted but not paid in full                                                                               | **0**          | `SELECT COUNT(*) FROM sales WHERE customer_id IS NULL AND status='posted' AND paid_paisa<total_paisa`                                                                                                                                                                                                                                                                                                                           |
| 22  | production batches posted without material rows                                                                         | **0**          | `SELECT COUNT(*) FROM production_batches b WHERE status='posted' AND NOT EXISTS(SELECT 1 FROM production_material_usage u WHERE u.batch_id=b.id)`                                                                                                                                                                                                                                                                               |

Query 10 was narrowed in the final pass: it covers **unsealed sales only** (sale-line stock movements and non-zero `paid_paisa`/`credited_paisa`). It does not cover unsealed returns, purchases, adjustments or production batches. Query 15 (payments equal their sale header) and query 16 (declared receipt has a payment) cover the receipt link; unsealed sales holding payments or allocations are query 14.

## Prototype #4: transfer-line unit snapshot lifecycle (seventh and eighth commits)

A separate scratch script (`transfer_snapshot.py`, outside the repository, not committed), **SQLite 3.53.1, reduced schema** (`units`, `stock_transfers`, `stock_transfer_items`, a minimal movement table, the `sti_step`, `st_state`, `sti_no_late_insert` triggers and minimal dispatch, receive and cancel movement triggers), `PRAGMA foreign_keys=ON`, each scenario run as `BEGIN IMMEDIATE ... COMMIT`/`ROLLBACK`. **It is not part of the 240 results above and not a D1 run.** It tests the lifecycle in tables.md §9.4.

Result: **66 asserting results (54 batch scenarios + 12 value assertions), 66 as expected, 0 unexpected.** Command: `python3 -I transfer_snapshot.py`; exit 0. The first 22 (TS1-TS18) are the seventh-commit results, unchanged; LI, RV and CN are new in the eighth commit.

| Condition                                                          | Scenarios                  | Result (SQLite, reduced schema)                                                                                                    |
| ------------------------------------------------------------------ | -------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| Requested transfer created without snapshot                        | TS1, TS1b                  | passed                                                                                                                             |
| Dispatch without snapshot refused (whole batch)                    | TS2, TS2b, TS16            | passed (`transfer_snapshot_missing`; stays `requested`, no movement)                                                               |
| Valid dispatch succeeds                                            | TS8-TS10b                  | passed                                                                                                                             |
| Invalid snapshot refused while requested                           | TS3-TS7, LI3, LI4          | passed (named CHECK, foreign key, factor CHECKs, also on insert)                                                                   |
| Snapshot change after dispatch refused                             | TS11-TS14, TS18            | passed (`transfer_item_immutable`)                                                                                                 |
| Unit used by a dispatched line cannot be deleted                   | TS15, TS15b                | passed (foreign key `RESTRICT`)                                                                                                    |
| Line insertion allowed while requested                             | LI1, LI2                   | passed (with and without snapshot)                                                                                                 |
| Line insertion refused after dispatch, received, cancelled         | LI6, LI7, LI8, LI10, LI12  | passed (`transfer_not_requested`); LI10b: the cancelled transfer keeps its two original lines                                      |
| Insertion with a missing parent                                    | LI13                       | passed (foreign key)                                                                                                               |
| Receiving preserves the snapshot                                   | RV1b, RV10, RV10b          | passed                                                                                                                             |
| Receiving cannot change, clear, make partial or invalidate it      | RV2-RV8b                   | passed. All are refused by the immutability trigger, so after dispatch the CHECK and foreign key are never reached for these cases |
| Incomplete receive refused; snapshot frozen after receive          | RV9, RV11, RV12, RV13      | passed (`transfer_incomplete`, `transfer_item_immutable`, `bad_state`)                                                             |
| Cancel a requested transfer (with and without snapshot)            | CN1, CN2, CN2b             | passed; snapshot unchanged                                                                                                         |
| Cancel cannot modify or clear a snapshot (requested or in transit) | CN3, CN5, CN6, CN7, CN7b   | passed; the whole batch aborts, the transfer keeps its status and snapshot                                                         |
| Valid cancel in transit preserves the snapshot                     | CN8, CN8b, CN8c, CN9, CN10 | passed (one reversal row per dispatch row; snapshot frozen; second cancel `bad_state`)                                             |

**Specified but untested:** `factor_num`/`factor_den` equal to the item's `item_unit_conversions` entry (not a database rule in this design); deleting a transfer line (tested in prototype #5, ninth commit; not modelled in this script); the full seal, quantity and movement exactness rules for transfers are covered only by prototype #2 (no snapshot columns); behaviour on D1.

**Honest notes on first runs.** (1) Seventh commit: the first run reported 9 unexpected results because a scenario (TS9) did not set `dispatched_qty_milli`; the script was corrected, no trigger or constraint was changed. (2) Eighth commit: the first run reported 1 unexpected result (CN7b) because the value-assertion SQL concatenated a status string into a `WHERE` comparison; the assertion was rewritten, no trigger or constraint was changed. Two scenario names (LI8, LI9) were also reworded because they described the steps wrongly.

```text
== request: snapshot fields may be NULL ==
[TS1 create requested transfer with a line and no snapshot] expect=ok: PASS  COMMITTED
[TS1b the stored snapshot is NULL/NULL/NULL] value assertion: expected 1, got 1: PASS
== dispatch without snapshot is refused ==
[TS2 dispatch: quantity set, snapshot missing] expect=transfer_snapshot_missing: PASS  ROLLED BACK: transfer_snapshot_missing
[TS2b refused dispatch left the transfer 'requested' and wrote no movement] value assertion: expected 1, got 1: PASS
== invalid snapshots are refused ==
[TS3 unit only, factors missing (partial snapshot)] expect=ck_sti_snapshot_all_or_none: PASS  ROLLED BACK: CHECK constraint failed: ck_sti_snapshot_all_or_none
[TS4 unit not in units (foreign key)] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[TS5 factor_num = 0] expect=CHECK: PASS  ROLLED BACK: CHECK constraint failed: factor_num>0
[TS6 factor_den negative] expect=CHECK: PASS  ROLLED BACK: CHECK constraint failed: factor_den>0
[TS7 NULL unit with factors present] expect=ck_sti_snapshot_all_or_none: PASS  ROLLED BACK: CHECK constraint failed: ck_sti_snapshot_all_or_none
== snapshot may change while requested; valid dispatch succeeds ==
[TS8 set snapshot while requested] expect=ok: PASS  COMMITTED
[TS9 correct snapshot while still requested, and set the dispatched quantity] expect=ok: PASS  COMMITTED
[TS10 valid dispatch] expect=ok: PASS  COMMITTED
[TS10b one dispatch movement of -3000 was created] value assertion: expected 'transfer_dispatch-3000', got 'transfer_dispatch-3000': PASS
== snapshot is immutable after dispatch ==
[TS11 change unit after dispatch] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[TS12 change factor_num after dispatch] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[TS13 change factor_den after dispatch] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[TS14 clear the snapshot after dispatch (set all NULL)] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[TS15 delete the unit a dispatched line uses] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[TS15b snapshot unchanged after the refused attempts] value assertion: expected 'BOX144/100', got 'BOX144/100': PASS
== multi-line and cancel (carried over from the seventh commit) ==
[TS16 second transfer: two lines, only one has a snapshot -> dispatch refused as a whole] expect=transfer_snapshot_missing: PASS  ROLLED BACK: transfer_snapshot_missing
[TS17 cancel a requested transfer that has no snapshot] expect=ok: PASS  COMMITTED
[TS18 snapshot edit on a cancelled transfer] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
== late insertion (new in the eighth commit) ==
[LI1 insert a line while the transfer is requested] expect=ok: PASS  COMMITTED
[LI2 insert a second line, with a full snapshot, while requested] expect=ok: PASS  COMMITTED
[LI3 insert a partial snapshot while requested] expect=ck_sti_snapshot_all_or_none: PASS  ROLLED BACK: CHECK constraint failed: ck_sti_snapshot_all_or_none
[LI4 insert a line with an unknown unit while requested] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[LI5 set up: complete line 'L1a' and dispatch] expect=ok: PASS  COMMITTED
[LI6 insert a line with a full snapshot after dispatch] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[LI7 insert a line with no snapshot after dispatch] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[LI8 cancel the dispatched transfer, then insert a line in the same batch] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[LI9 set-up: cancel the dispatched transfer L1 in transit] expect=ok: PASS  COMMITTED
[LI10 insert into a cancelled transfer] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[LI10b the cancelled transfer still has exactly its two original lines] value assertion: expected 2, got 2: PASS
[LI11 insert into a received transfer] expect=ok: PASS  COMMITTED
[LI12 insert a line into the received transfer] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[LI13 insert a line whose parent does not exist] expect=fail: PASS  ROLLED BACK: FOREIGN KEY constraint failed
== receiving a dispatched transfer ==
[RV1 set up and dispatch R1 (2 lines, full snapshots)] expect=ok: PASS  COMMITTED
[RV1b snapshot recorded at dispatch] value assertion: expected 'R1a:BOX144/100,R1b:SQM1/1', got 'R1a:BOX144/100,R1b:SQM1/1': PASS
[RV2 receive while also changing a unit] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[RV3 receive while also changing factor_num] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[RV4 receive while also changing factor_den] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[RV5 receive while clearing the snapshot] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[RV6 receive while introducing a partial snapshot (unit only)] expect=fail: PASS  ROLLED BACK: transfer_item_immutable
[RV7 receive while introducing an unknown unit] expect=fail: PASS  ROLLED BACK: transfer_item_immutable
[RV8 receive while introducing factor 0] expect=fail: PASS  ROLLED BACK: transfer_item_immutable
[RV8b nothing changed by the refused attempts] value assertion: expected 'R1a:BOX144/100,R1b:SQM1/1', got 'R1a:BOX144/100,R1b:SQM1/1': PASS
[RV9 receive status without all lines received] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
[RV10 valid receive (good, damaged and short)] expect=ok: PASS  COMMITTED
[RV10b snapshot preserved after receiving] value assertion: expected 'R1a:BOX144/100,R1b:SQM1/1', got 'R1a:BOX144/100,R1b:SQM1/1': PASS
[RV11 change the snapshot after receiving] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[RV12 clear the snapshot after receiving] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[RV13 cancel a received transfer] expect=bad_state: PASS  ROLLED BACK: bad_state
== cancellation ==
[CN1 cancel a requested transfer with no snapshot] expect=ok: PASS  COMMITTED
[CN2 cancel a requested transfer that has a snapshot] expect=ok: PASS  COMMITTED
[CN2b the snapshot of the cancelled requested line is unchanged] value assertion: expected 'C2a:BOX144/100', got 'C2a:BOX144/100': PASS
[CN3 cancel a requested transfer while clearing its snapshot (same batch)] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[CN4 set up and dispatch C4] expect=ok: PASS  COMMITTED
[CN5 cancel in transit and clear the snapshot (same batch)] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[CN6 cancel in transit and change the unit (same batch)] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[CN7 clear the snapshot first, then cancel (same batch)] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[CN7b the refused batches left C4 dispatched with its snapshot] value assertion: expected 'C4a:BOX144/100dispatched', got 'C4a:BOX144/100dispatched': PASS
[CN8 valid cancel in transit] expect=ok: PASS  COMMITTED
[CN8b snapshot preserved after cancel in transit] value assertion: expected 'C4a:BOX144/100', got 'C4a:BOX144/100': PASS
[CN8c cancel in transit wrote one reversal row for the one dispatch row] value assertion: expected 'transfer_dispatch-800,reversal800', got 'transfer_dispatch-800,reversal800': PASS
[CN9 change the snapshot after cancellation] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[CN10 cancel an already cancelled transfer] expect=bad_state: PASS  ROLLED BACK: bad_state

TOTAL 66 asserting results: 66 as expected, 0 unexpected
```

## Prototype #5: line deletion and combined transfer integrity (ninth commit)

A separate scratch script (`transfer_combined.py`, outside the repository, not committed), **SQLite 3.53.1, reduced schema, `PRAGMA foreign_keys=ON`**, each scenario run as `BEGIN IMMEDIATE ... COMMIT`/`ROLLBACK`. It puts **in one schema**: the transfer tables with the unit snapshot (prototype #4), the quantity, dispatch, receive, cancel and movement-exactness rules of prototype #2 (balances derived from the ledger, append-only ledger, partial unique indexes, reversal rows), and the **actual** foreign key `stock_movements.transfer_item_id -> stock_transfer_items(id) ON DELETE RESTRICT`. **Reduced schema:** only the transfer source column of the seven movement source columns exists; sales, purchases, production, payments and audit are not modelled. **It is not part of the 240 results and not a D1 run.**

Two variants were run: **with** the new line-delete trigger (the design as documented) and **without** it (to show what the foreign key alone does).

| Variant                                       | Asserting results | As expected | Unexpected | Exit |
| --------------------------------------------- | ----------------- | ----------- | ---------- | ---- |
| with `sti_no_late_delete` (documented design) | 92                | 92          | 0          | 0    |
| without it (foreign key only)                 | 94                | 94          | 0          | 0    |

Composition of the 92 (documented design): **54 batch scenarios** (commit, or abort with a named error and an unchanged state fingerprint over movements, balances, transfers and lines), **16 value assertions**, **14 reconciliation checks** (6 end-of-section "all 9 transfer queries return 0", plus 8 "clean copy reconciles" before each mutation) and **8 mutation detections** (a corruption is injected into a copy with its triggers dropped and the matching query must return more than 0). The variant without the trigger has one more scenario (the control run) and one more value assertion.

**Deletion results (what is allowed or refused, and why)**

| Deleted line belongs to a transfer that is... | Movements | Without the delete trigger (foreign key only)     | With the delete trigger (documented design) |
| --------------------------------------------- | --------- | ------------------------------------------------- | ------------------------------------------- |
| requested (D5)                                | none      | allowed                                           | allowed                                     |
| cancelled before dispatch (D4)                | none      | **allowed - the gap**: nothing restricts it       | refused, `transfer_not_requested`           |
| dispatched (D1)                               | 2         | refused by the foreign key (`ON DELETE RESTRICT`) | refused by the trigger (fires first)        |
| received (D2)                                 | 6         | refused by the foreign key                        | refused by the trigger                      |
| cancelled in transit (D3)                     | 4         | refused by the foreign key                        | refused by the trigger                      |

Also tested: deleting a transfer header that still has lines (D7) is refused by the `stock_transfer_id` foreign key; deleting or updating a stock movement is refused (D8, D9, M14); deleting the unit a line uses is refused (D10); dispatching a requested transfer whose lines were all deleted is refused (D6). **Control (D12, `PRAGMA foreign_keys=OFF`, no trigger):** the dispatched line is deleted and its two movements remain orphaned, which shows that the foreign key, not another rule, is what refused D1-D3 in the variant without the trigger. Because the trigger fires before the foreign key, the documented design's refusals D1-D3 are **not** evidence for the foreign key; the variant without the trigger is.

**Combined-integrity results (documented design).** Dispatch refused for missing quantities or snapshot (C2, C3); a dispatch whose second line exceeds the stock is refused as a whole and the first line's movements are rolled back (C4, C4b); a valid two-line dispatch moves exactly the expected balances with two movements per line (C5-C5d); **missing, duplicate, incorrect and mismatched movements** are all refused with no state change (M1-M16: duplicate dispatch / transit_in, wrong quantity, wrong location, wrong bucket, wrong item, receipt while only dispatched, no source line, nonexistent line, one line's quantity on another line, movement for a requested transfer, reversals with wrong quantity or wrong line, update of a movement, forged balance); receive with incomplete or unbalanced quantities, or a snapshot change, is refused, a batch where line 2 is invalid rolls back line 1 (V1-V4b); a valid receive leaves in-transit at 0 and preserves the snapshot (V5-V5e); repeat receive, cancel after receive, late edits and late insertion are refused (V6-V11); cancelling in transit with a snapshot change is refused as a whole, a wrong hand-made reversal is refused, the valid cancel restores stock, writes one reversal per movement and keeps the snapshot (K1-K10). **Worker-visible behaviour:** a status update guarded by `WHERE status = <expected>` that matches no row **commits and changes nothing** (C6a): the Worker must use the read-back audit statement of prototype #6, not an affected-row check; the unguarded repeat is refused with `bad_state` (C6, V8, V9, K6).

**Not demonstrated (at the ninth commit; the six other source columns and header deletion were tested in prototype #6, tenth commit).** The six other movement source columns and their foreign keys; deleting a transfer header with no lines; whether the factors equal the item's conversion entry; the Worker; D1 (batch atomicity, foreign-key and trigger behaviour are unverified, D-1 to D-14 and R-1 at the ninth commit; D-17 items now defined). The mutation test shows that each of the 8 injected corruptions is detected by one of the 9 transfer reconciliation queries; it does not show that the queries are complete.

**Honest notes on first runs.**

1. **Design defect (fixed):** lines of a transfer cancelled before dispatch could be deleted when only the foreign key protected them (D4, variant without the trigger). The `BEFORE DELETE` trigger was added. This is a finding of the test design, not a test-script error.
2. **Test-script errors (no design change):** the first complete run reported 3 unexpected results (C6, V8, K6) because those tests used the status-guarded `UPDATE ... WHERE status = <expected>`, which matches zero rows and commits; the script was changed to use unguarded statements for the `bad_state` checks, and C6a was added to record the zero-row behaviour. The same run crashed in the mutation part (MU6) because a table `CHECK` cannot be dropped; the script now sets `PRAGMA ignore_check_constraints=ON` for the corrupted copy. One scenario name (M9) was corrected to say that the exactness trigger, not the foreign key, refuses a movement for a nonexistent line. No trigger or constraint was changed to obtain a pass other than the delete trigger in item 1.

Deletion lines of the variant without the trigger (for comparison):

```text
design variant: WITHOUT the line-delete guard (sti_no_late_delete)
[D1 delete a line of a dispatched transfer] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[D2 delete a line of a received transfer] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[D3 delete a line of a transfer cancelled in transit] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[D4 delete a line of a transfer cancelled BEFORE dispatch (no movements exist)] expect=ok: PASS  COMMITTED
[D12 CONTROL (foreign_keys=OFF, no guard): delete a dispatched line] expect=ok: PASS  COMMITTED
[D12b CONTROL: the dispatched line is gone while its movements remain (orphans)] value assertion: expected '0,2', got '0,2': PASS
TOTAL 94 asserting results: 94 as expected, 0 unexpected
```

Full output of the documented-design run (`python3 -I transfer_combined.py`):

```text
design variant: WITH the line-delete guard (sti_no_late_delete)

== PART 1: deletion of transfer lines (real FK stock_movements.transfer_item_id -> stock_transfer_items ON DELETE RESTRICT) ==
[D0 fixture: movements per line (REQ,PRE,DIS,RCV,TRC) = 0,0,2,6,4] value assertion: expected '0,0,2,6,4', got '0,0,2,6,4': PASS
[D1 delete a line of a dispatched transfer] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[D2 delete a line of a received transfer] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[D3 delete a line of a transfer cancelled in transit] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[D4 delete a line of a transfer cancelled BEFORE dispatch (no movements exist)] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[D5 delete a line of a requested transfer] expect=ok: PASS  COMMITTED
[D6 dispatch the now empty requested transfer] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
[D7 delete the header of a dispatched transfer that has lines] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[D8 delete a stock movement of a dispatched line] expect=ledger_append_only: PASS  ROLLED BACK: ledger_append_only
[D9 delete a movement while also deleting its line (same batch)] expect=ledger_append_only: PASS  ROLLED BACK: ledger_append_only
[D10 delete the unit used by a dispatched line] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[D11 reconciliation after Part 1] all 9 transfer reconciliation queries return 0: PASS

== PART 2: combined transfer integrity ==
[C1 request transfer TA with two lines (no snapshot, no quantities)] expect=ok: PASS  COMMITTED
[C1b a requested transfer holds no movements and changes no balance] value assertion: expected '2,10000', got '2,10000': PASS
[C2 dispatch with neither quantities nor snapshot] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
[C3 dispatch with quantities but no snapshot] expect=transfer_snapshot_missing: PASS  ROLLED BACK: transfer_snapshot_missing
[C4 set quantities and full snapshots, but line 2 exceeds the stock (2000 held, 2500 asked): whole dispatch refused, line 1 movements rolled back] expect=fail: PASS  ROLLED BACK: CHECK constraint failed: quantity_milli>=0
[C4b after the refused dispatch: transfer still requested, 2 movements, LA TILE 10000, no in-transit row] value assertion: expected 'requested,2,10000,0', got 'requested,2,10000,0': PASS
[C5 prepare TA: set quantities 3000/500 and full snapshots, valid dispatch] expect=ok: PASS  COMMITTED
[C5b dispatch moved stock: LA TILE 7000, LB TILE in_transit 3000, LA GROUT 1500, LB GROUT in_transit 500] value assertion: expected '7000,3000,1500,500', got '7000,3000,1500,500': PASS
[C5c exactly 2 movements per line (dispatch + transit_in)] value assertion: expected '2,2', got '2,2': PASS
[C5d reconciliation after dispatch] all 9 transfer reconciliation queries return 0: PASS
[C6 dispatch again, unguarded UPDATE (status already dispatched)] expect=bad_state: PASS  ROLLED BACK: bad_state
[C6a dispatch again with the status guard in the WHERE clause: a 0-row UPDATE COMMITS (Worker must check affected rows)] expect=ok: PASS  COMMITTED
[C6a-b ... and changed nothing] value assertion: expected 1, got 1: PASS
[C6b force the status back to requested] expect=bad_state: PASS  ROLLED BACK: bad_state
-- missing, duplicate, incorrect and mismatched movements (each must be refused and leave no change) --
[M1 duplicate dispatch movement (same line, same type)] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.transfer_item_id, stock_movements.movement_type
[M2 duplicate transit_in movement] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.transfer_item_id, stock_movements.movement_type
[M3 dispatch movement with wrong quantity] expect=fail: PASS  ROLLED BACK: movement_inconsistent
[M4 wrong location (to-location instead of from-location)] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M5 wrong bucket for a receipt on a dispatched transfer] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M6 wrong item (GROUT movement tied to the TILE line)] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M7 receipt movement while the transfer is only dispatched] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M8 transfer movement with no source line] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M9 movement pointing at a line that does not exist (refused by the exactness trigger, which runs before the foreign key is evaluated)] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M10 quantity of line TA2 attached to line TA1 (mismatch between lines)] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M11 dispatch movement for a line whose transfer is still requested] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M12 reversal that does not match the movement it reverses (wrong quantity)] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M13 reversal pointing at the right movement but a different line] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[M14 update a movement quantity] expect=ledger_append_only: PASS  ROLLED BACK: ledger_append_only
[M15 forge a balance directly] expect=balance_not_from_ledger: PASS  ROLLED BACK: balance_not_from_ledger
[M16 forge a balance row for a new key] expect=fail: PASS  ROLLED BACK: balance_not_from_ledger
[M17 reconciliation after all the refused movement attempts] all 9 transfer reconciliation queries return 0: PASS
-- receiving --
[V1 receive without received quantities on line TA2] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
[V2 received+damaged+short <> dispatched] expect=fail: PASS  ROLLED BACK: CHECK constraint failed: received_qty_milli IS NULL OR received_qty_milli+COALESCE(damaged_qty_milli,0)+COALESCE(short_qty_milli,0)=dispatched_qty_milli
[V3 valid quantities but the snapshot is changed in the same batch] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[V4 line 1 valid, line 2 invalid in the same batch: whole batch refused, line 1 rolled back] expect=fail: PASS  ROLLED BACK: CHECK constraint failed: received_qty_milli IS NULL OR received_qty_milli+COALESCE(damaged_qty_milli,0)+COALESCE(short_qty_milli,0)=dispatched_qty_milli
[V4b line TA1 shows no received quantity after the refused batch] value assertion: expected 1, got 1: PASS
[V5 valid receive of both lines (TA1: 2850 good, 100 damaged, 50 short; TA2: 500 good)] expect=ok: PASS  COMMITTED
[V5b LB TILE on_hand 2850; LB in_transit TILE 0 and GROUT 0] value assertion: expected '2850,0,0', got '2850,0,0': PASS
[V5c movement counts per line after receive: TA1 = 2 dispatch + 2 release/receipt + shortage + damage = 6; TA2 = 4] value assertion: expected '6,4', got '6,4': PASS
[V5d snapshot preserved through dispatch and receive] value assertion: expected 'BOX144/100,BOX144/100', got 'BOX144/100,BOX144/100': PASS
[V5e reconciliation after receive] all 9 transfer reconciliation queries return 0: PASS
[V6 duplicate receipt movement after receive] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.transfer_item_id, stock_movements.movement_type
[V7 receipt with a different quantity after receive] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[V8 receive again, unguarded UPDATE] expect=bad_state: PASS  ROLLED BACK: bad_state
[V9 cancel a received transfer, unguarded UPDATE] expect=bad_state: PASS  ROLLED BACK: bad_state
[V10 change a received quantity after receiving] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[V11 insert a new line into the received transfer] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
-- cancellation --
[K1 transfer TC: request, set quantity and snapshot, dispatch 1000 TILE] expect=ok: PASS  COMMITTED
[K1b in transit 1000, LA TILE 6000 (7000 - 1000)] value assertion: expected '1000,6000', got '1000,6000': PASS
[K2 cancel in transit while clearing the snapshot (same batch)] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[K2b after the refused cancel: still dispatched, 2 movements, snapshot intact, LA 6000] value assertion: expected 'dispatched,2,BOX144/100,6000', got 'dispatched,2,BOX144/100,6000': PASS
[K3 hand-made reversal with the wrong quantity, then a valid cancel in the same batch] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[K4 valid cancel in transit] expect=ok: PASS  COMMITTED
[K4b stock restored: LA TILE 7000, LB in transit 0] value assertion: expected '7000,0', got '7000,0': PASS
[K4c TC1 has 4 movements: dispatch, transit_in and one reversal of each] value assertion: expected '4,2', got '4,2': PASS
[K4d snapshot preserved after cancel in transit] value assertion: expected 'BOX144/100', got 'BOX144/100': PASS
[K4e reconciliation after cancel in transit] all 9 transfer reconciliation queries return 0: PASS
[K5 duplicate reversal of the dispatch movement] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.reverses_movement_id
[K6 cancel again, unguarded UPDATE] expect=bad_state: PASS  ROLLED BACK: bad_state
[K7 receive a cancelled transfer] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[K8 request and cancel a transfer before dispatch (with snapshot)] expect=ok: PASS  COMMITTED
[K9 change the snapshot of a transfer cancelled before dispatch] expect=transfer_item_immutable: PASS  ROLLED BACK: transfer_item_immutable
[K9b a transfer cancelled before dispatch has no movements] value assertion: expected 0, got 0: PASS
[K10 reconciliation at the end of Part 2] all 9 transfer reconciliation queries return 0: PASS

== PART 3: do the reconciliation queries detect corruption? (triggers dropped on a COPY, then corrupted) ==
[MU1 missing transit_in movement-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU1 missing transit_in movement] after corruption, query 'R3' returns 1 (>0 expected): PASS
[MU2 missing receipt movement-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU2 missing receipt movement] after corruption, query 'R4' returns 1 (>0 expected): PASS
[MU3 wrong dispatch quantity in the ledger-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU3 wrong dispatch quantity in the ledger] after corruption, query 'R6' returns 1 (>0 expected): PASS
[MU4 forged balance-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU4 forged balance] after corruption, query 'R1' returns 1 (>0 expected): PASS
[MU5 snapshot cleared on a received line-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU5 snapshot cleared on a received line] after corruption, query 'R8' returns 1 (>0 expected): PASS
[MU6 quantities that do not add up-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU6 quantities that do not add up] after corruption, query 'R7' returns 1 (>0 expected): PASS
[MU7 movement attached to a requested transfer-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU7 movement attached to a requested transfer] after corruption, query 'R5' returns 6 (>0 expected): PASS
[MU8 in-transit stock left behind-pre clean copy reconciles] all 9 transfer reconciliation queries return 0: PASS
[MU8 in-transit stock left behind] after corruption, query 'R9' returns 1 (>0 expected): PASS

TOTAL 92 asserting results: 92 as expected, 0 unexpected
```

> **Annotation (eleventh commit, RV-2).** The captured line `C6a ... (Worker must check affected rows)` is
> **historical output of the ninth-commit script and is left exactly as captured; the result (a 0-row guarded
> UPDATE commits) is unchanged and is still correct.** The parenthesis is **withdrawn wording**: the design does
> not rely on a Worker check of affected rows (a count read after `db.batch()` cannot undo a commit). The
> safeguard is the unguarded update plus the read-back audit statement (prototype #6, workflows.md section 1).
> Likewise the captured names `transfer_item_id` in prototypes #2 to #5 are the scratch column name; the
> documented name is `stock_transfer_item_id` (prototype #6 uses it).

## Prototype #6: zero-row updates, source columns, header deletion, snapshot factors (tenth commit)

A separate scratch script (`transfer_atomic.py`, outside the repository, not committed), **SQLite 3.53.1, reduced schema, `PRAGMA foreign_keys=ON`**, each scenario run as `BEGIN IMMEDIATE ... COMMIT`/`ROLLBACK`: the schema of prototype #5 plus an `audit_log` (`entity_id NOT NULL`, append-only), a stand-in table for "another business operation", and **all seven** `stock_movements` source columns with real foreign keys (`ON DELETE RESTRICT`), an exactly-one-source `CHECK` and one partial unique index per source. **Not part of the 240 results and not a D1 run.** Exactness (quantity, location, bucket) is modelled for the transfer types only; for the other six source types the movement trigger checks only that the matching source column is set (**structural coverage, not exactness**).

Result: **92 asserting results (80 batch scenarios, 7 value assertions, 5 reconciliation checks), 92 as expected, 0 unexpected**, exit 0. The variant without the new header-delete trigger (`--no-header-guard`) also gives 92 of 92.

| Question                                                           | Scenarios                          | Result                                                                                                                                                                                                                                                 |
| ------------------------------------------------------------------ | ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Does a zero-row guarded `UPDATE` let the rest of the batch commit? | A1-A3                              | **Yes.** A guarded dispatch of a missing transfer, of an already dispatched one, and a guarded receive of a requested one all committed with an audit row and another operation. No movement or balance changed. The audit rows were false.            |
| Does reconciliation notice the false rows afterwards?              | A4                                 | Yes (R11 and R12), but only after the commit.                                                                                                                                                                                                          |
| Does the read-back audit statement abort the batch?                | B2, B19, B20, B25                  | Yes: a `NULL` read-back violates `audit_log.entity_id NOT NULL`; the other operation in the batch does not survive (B2b).                                                                                                                              |
| Valid operations still succeed                                     | B1, B3, B6, B9, B12, B21, B23, B26 | Yes, with correct balances, movements, audit rows and other operations (B3b, B9b).                                                                                                                                                                     |
| Duplicate dispatch, receipt, cancellation                          | B4, B7, B8, B10-B13                | All refused with `bad_state`; no partial effect.                                                                                                                                                                                                       |
| Every invalid status transition (12 combinations)                  | B14                                | All refused with `bad_state`, with another operation in the same batch, state unchanged.                                                                                                                                                               |
| Steps that check themselves                                        | B5, B22, B24                       | A dispatch or receive after a zero-row quantity update is refused by the trigger (`transfer_incomplete`) with no read-back.                                                                                                                            |
| Limits the database cannot see                                     | B15, B16, B16b, B17                | A bare unguarded update of a missing id commits and changes nothing (B15). A dispatch committed without its audit statement is flagged only afterwards (R10, B16b). A read-back placed before the update refuses a valid dispatch (fails closed, B17). |

**Source columns (S1-S10), structural only.** For each of the six other columns: a movement with a nonexistent parent is refused by the foreign key; one with an existing parent commits; a duplicate (source, type) is refused by the unique index; deleting the parent row that has a movement is refused by `ON DELETE RESTRICT` (these parent tables have no delete trigger, so the foreign key is the barrier). Two sources, or a type that does not match its column, are refused (S5, S7, S8); a movement with no source is refused by the exactness trigger before the `CHECK` is reached (S6). The seventh column (transfer line) is covered by S9 and prototype #5. **Not demonstrated:** exactness of the six types in the same schema as transfers (prototype #3 covers them separately), reversals for the six types, and real parent-table definitions.

**Header deletion (H1-H5).** A header with lines cannot be deleted (foreign key). A requested header whose lines were all removed can be deleted (H2). An empty requested transfer cannot be dispatched (H5). Variant **without** the new `BEFORE DELETE` trigger on `stock_transfers`:

```text
header-delete guard: ABSENT (baseline variant)
[H1 delete a header that still has a line] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[H2 delete the line, then the header, of a requested transfer (header has no line)] expect=ok: PASS  COMMITTED
[H3 delete the header of a transfer cancelled before dispatch whose lines were removed] expect=ok: PASS  COMMITTED
[H4 delete the header of a dispatched transfer (it has lines and movements)] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[H5 an empty requested transfer cannot be dispatched] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
TOTAL 92 asserting results: 92 as expected, 0 unexpected
```

With the trigger (the documented design), H3 (a cancelled header with no lines) is refused with `transfer_not_requested`; without it H3 is **allowed** (the gap; nothing else restricts it) and H4 is refused only by the foreign key.

**Snapshot factors versus `item_unit_conversions` (F1-F6), option only.** In a separate database with an optional dispatch-time trigger: a snapshot equal to the item's conversion (or the base unit at 1/1) dispatches; a differing factor, or a base unit with another factor, is refused; and, **as a drawback**, a snapshot that was valid when requested is refused if the conversion is edited before dispatch (F5). Without the trigger (the current design) a differing snapshot is accepted (F6), and an informational Class C query reports it (F6b). The trigger is **not adopted**: every other `+Q` line copies its factor with no database link to the conversion table, and the policy is owner question Q-48.

**Honest notes on first runs.** The first complete run reported 3 unexpected results, all **test-script errors**: (1) A2b expected a second dispatch audit row, but the set-up dispatch had been written without an audit row; (2) A4 therefore found no duplicate audit row; (3) S6 expected the `CHECK` message, but the exactness trigger runs first. The script was corrected (set-up uses the template; S6 expects `movement_inconsistent`). No trigger or constraint was changed to obtain a pass. **A documentation error was also found:** the ninth-commit text said the Worker "must check the affected-row count", which contradicts the design principle that a count read after `db.batch()` is never a safeguard; that text was withdrawn and replaced by the read-back audit statement.

Full output (`python3 -I transfer_atomic.py`):

```text
header-delete guard: present

== PART A: a status-guarded UPDATE that matches zero rows, followed by another operation ==
[A1 guarded dispatch of a transfer id that does not exist, then an audit row and another operation] expect=ok: PASS  COMMITTED
[A1b the batch COMMITTED: 'transfer.dispatch' audit row for NOPE and the other operation both exist, and no transfer NOPE exists] value assertion: expected '1,1,0', got '1,1,0': PASS
[A2 guarded dispatch of an already dispatched transfer (WHERE status='requested'), audit row, another operation] expect=ok: PASS  COMMITTED
[A2b ... committed: a second 'transfer.dispatch' audit row exists for TA, movements unchanged (2)] value assertion: expected '2,2', got '2,2': PASS
[A3 guarded receive of a transfer that is still requested (WHERE status='dispatched'), audit row] expect=ok: PASS  COMMITTED
[A3b ... committed: audit claims a receive, the transfer is still 'requested'] value assertion: expected '1,requested', got '1,requested': PASS
[A4 reconciliation sees the false audit rows (R11 and R12 non-zero)] reconciliation (12 queries) non-zero: {'R11 audit rows claiming a transfer step that its status does not support': 2, 'R12 duplicate audit rows for one transfer step': 1}: PASS
   -> stock movements and balances were NOT affected (the triggers fire only on a real status change), but the audit trail and any other statement in the batch committed.

== PART B: database-level safeguard (unguarded UPDATE + read-back audit row) ==
[B1 request transfer TB with one line, plus another operation] expect=ok: PASS  COMMITTED
[B2 safe dispatch of a NON-EXISTENT transfer, with another operation in the same batch] expect=NULL: PASS  ROLLED BACK: NOT NULL constraint failed: audit_log.entity_id
[B2b nothing from that batch survived (no audit row, no other operation)] value assertion: expected '0,1', got '0,1': PASS
[B3 valid safe dispatch of TB with another operation] expect=ok: PASS  COMMITTED
[B3b stock moved (LA TILE 7000, LB in transit 3000), 2 movements, 1 audit row, other op present] value assertion: expected '7000,3000,2,1,1', got '7000,3000,2,1,1': PASS
-- duplicates --
[B4 duplicate dispatch (same request replayed)] expect=bad_state: PASS  ROLLED BACK: bad_state
[B5 dispatched transfer: receive without received quantities] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
[B6 valid receive (2850 good, 100 damaged, 50 short) with the quantity updates in the same batch] expect=ok: PASS  COMMITTED
[B7 duplicate receive] expect=bad_state: PASS  ROLLED BACK: bad_state
[B8 cancel after receive] expect=bad_state: PASS  ROLLED BACK: bad_state
[B9 valid cancel in transit] expect=ok: PASS  COMMITTED
[B9b cancel in transit restored the source (LA TILE back to 7000 after TB's 3000 left) and the in-transit net of TC is 0] value assertion: expected '0,7000', got '0,7000': PASS
[B10 duplicate cancel] expect=bad_state: PASS  ROLLED BACK: bad_state
[B11 dispatch a cancelled transfer] expect=bad_state: PASS  ROLLED BACK: bad_state
[B12 valid cancel of a requested transfer] expect=ok: PASS  COMMITTED
[B13 duplicate cancel of a requested-then-cancelled transfer] expect=bad_state: PASS  ROLLED BACK: bad_state
-- every invalid status transition aborts the whole batch (state fingerprint unchanged) --
[B14 invalid transition requested -> requested, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition requested -> received, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition dispatched -> requested, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition dispatched -> dispatched, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition received -> requested, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition received -> dispatched, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition received -> received, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition received -> cancelled, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition cancelled -> requested, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition cancelled -> dispatched, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition cancelled -> received, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
[B14 invalid transition cancelled -> cancelled, unguarded UPDATE + another operation] expect=bad_state: PASS  ROLLED BACK: bad_state
-- Worker omissions the database cannot see (remaining limitations) --
[B15 Worker sends only the unguarded UPDATE for a missing transfer and nothing else] expect=ok: PASS  COMMITTED
[B16 Worker dispatches TE but forgets the audit statement] expect=ok: PASS  COMMITTED
[B16b reconciliation flags the missing audit row (R10 only)] reconciliation (12 queries) non-zero: {'R10 transfer steps without their audit row': 1}: PASS
[B17 wrong order: the read-back audit row placed BEFORE the status UPDATE aborts a valid dispatch (fails closed)] expect=NOT NULL: PASS  ROLLED BACK: NOT NULL constraint failed: audit_log.entity_id
-- edits and deletes that match zero rows --
[B18 naive snapshot edit of a line id that does not exist (plain audit row): commits, the edit never happened] expect=ok: PASS  COMMITTED
[B19 same edit with the read-back audit row: aborts] expect=NOT NULL: PASS  ROLLED BACK: NOT NULL constraint failed: audit_log.entity_id
[B20 edit with a wrong transfer id in the WHERE clause (line exists but belongs to TG): aborts] expect=NOT NULL: PASS  ROLLED BACK: NOT NULL constraint failed: audit_log.entity_id
[B21 valid snapshot edit with the read-back audit row] expect=ok: PASS  COMMITTED
[B22 dispatch after a zero-row quantity update is refused by the dispatch trigger itself (no read-back needed)] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
[B23 valid quantity update and dispatch] expect=ok: PASS  COMMITTED
[B24 receive after a zero-row received-quantity update is refused by the receive trigger itself] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete
[B25 delete of a line id that does not exist, with an existence pre-check audit row BEFORE the DELETE: aborts] expect=NOT NULL: PASS  ROLLED BACK: NOT NULL constraint failed: audit_log.entity_id
[B26 valid line delete with the pre-check audit row (requested transfer)] expect=ok: PASS  COMMITTED
[B27 reconciliation after Part B: only R10 is non-zero, caused by the deliberate omission in B16] reconciliation (12 queries) non-zero: {'R10 transfer steps without their audit row': 1}: PASS
[B28 reconciliation of the invalid-transition fixture] reconciliation (12 queries) all 0: PASS

== PART C1: all seven stock_movements source columns (structural coverage only; exactness of the six other types is NOT tested here) ==
[S1 sale_item_id: movement with a nonexistent parent row] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S2 sale_item_id: valid movement with an existing parent row] expect=ok: PASS  COMMITTED
[S3 sale_item_id: duplicate (source, type) among originals] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.sale_item_id, stock_movements.movement_type
[S4 sale_item_id: delete the parent row that has a movement] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S1 sale_return_item_id: movement with a nonexistent parent row] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S2 sale_return_item_id: valid movement with an existing parent row] expect=ok: PASS  COMMITTED
[S3 sale_return_item_id: duplicate (source, type) among originals] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.sale_return_item_id, stock_movements.movement_type
[S4 sale_return_item_id: delete the parent row that has a movement] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S1 purchase_item_id: movement with a nonexistent parent row] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S2 purchase_item_id: valid movement with an existing parent row] expect=ok: PASS  COMMITTED
[S3 purchase_item_id: duplicate (source, type) among originals] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.purchase_item_id, stock_movements.movement_type
[S4 purchase_item_id: delete the parent row that has a movement] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S1 production_batch_id: movement with a nonexistent parent row] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S2 production_batch_id: valid movement with an existing parent row] expect=ok: PASS  COMMITTED
[S3 production_batch_id: duplicate (source, type) among originals] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.production_batch_id, stock_movements.movement_type
[S4 production_batch_id: delete the parent row that has a movement] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S1 production_material_usage_id: movement with a nonexistent parent row] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S2 production_material_usage_id: valid movement with an existing parent row] expect=ok: PASS  COMMITTED
[S3 production_material_usage_id: duplicate (source, type) among originals] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.production_material_usage_id, stock_movements.movement_type
[S4 production_material_usage_id: delete the parent row that has a movement] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S1 stock_adjustment_item_id: movement with a nonexistent parent row] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S2 stock_adjustment_item_id: valid movement with an existing parent row] expect=ok: PASS  COMMITTED
[S3 stock_adjustment_item_id: duplicate (source, type) among originals] expect=UNIQUE: PASS  ROLLED BACK: UNIQUE constraint failed: stock_movements.stock_adjustment_item_id, stock_movements.movement_type
[S4 stock_adjustment_item_id: delete the parent row that has a movement] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[S5 two source columns set on one movement] expect=ck_mov_exactly_one_source: PASS  ROLLED BACK: CHECK constraint failed: ck_mov_exactly_one_source
[S6 no source column set (refused by the exactness trigger, which runs before the CHECK)] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[S7 movement type does not match its source column (sale_issue carrying a purchase item)] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[S8 transfer movement carrying a sale item instead of a transfer line] expect=movement_inconsistent: PASS  ROLLED BACK: movement_inconsistent
[S9 delete the transfer line that has movements (seventh source column, real foreign key)] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[S10 reconciliation after the source-column tests] reconciliation (12 queries) all 0: PASS

== PART C2: deleting a transfer header ==
[H1 delete a header that still has a line] expect=FOREIGN KEY: PASS  ROLLED BACK: FOREIGN KEY constraint failed
[H2 delete the line, then the header, of a requested transfer (header has no line)] expect=ok: PASS  COMMITTED
[H3 delete the header of a transfer cancelled before dispatch whose lines were removed] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[H4 delete the header of a dispatched transfer (it has lines and movements)] expect=transfer_not_requested: PASS  ROLLED BACK: transfer_not_requested
[H5 an empty requested transfer cannot be dispatched] expect=transfer_incomplete: PASS  ROLLED BACK: transfer_incomplete

== PART C3: must snapshot factors match item_unit_conversions? (option tested in a separate database; NOT adopted) ==
[F1 option ON: snapshot equals the item's current conversion (BOX 144/100) - dispatch] expect=ok: PASS  COMMITTED
[F2 option ON: base unit with 1/1 - dispatch] expect=ok: PASS  COMMITTED
[F3 option ON: snapshot factor differs from the conversion (BOX 150/100) - dispatch refused] expect=transfer_snapshot_conversion_mismatch: PASS  ROLLED BACK: transfer_snapshot_conversion_mismatch
[F4 option ON: base unit with a factor other than 1/1 - refused] expect=transfer_snapshot_conversion_mismatch: PASS  ROLLED BACK: transfer_snapshot_conversion_mismatch
[F5 option ON, DRAWBACK: the conversion was edited after the request, so a previously valid snapshot is now refused at dispatch] expect=transfer_snapshot_conversion_mismatch: PASS  ROLLED BACK: transfer_snapshot_conversion_mismatch
[F6 option OFF (current design): a snapshot that differs from the conversion (BOX 150/100) is accepted at dispatch] expect=ok: PASS  COMMITTED
[F6b informational query: lines whose snapshot differs from the current conversion (Class C, would report 1)] value assertion: expected 1, got 1: PASS

TOTAL 92 asserting results: 92 as expected, 0 unexpected
```
