# D1 validation checklist

**N-1 to N-13 pass on the local emulator only; none has run on hosted D1.** The previous checklist (D-1 to D-17, R-1) is in
[superseded/d1-validation-checklist.md](superseded/d1-validation-checklist.md). Its general checks (batch
rollback, trigger behaviour, foreign keys, limits, cost) carry over. New or changed checks for this draft:

| #    | Check                                                                                                   | Status |
| ---- | ------------------------------------------------------------------------------------------------------- | ------ |
| N-1  | The 61-table schema can be created, including forward and circular references                           | local  |
| N-2  | A failed seal rolls back the whole batch and leaves no number gap                                       | local  |
| N-3  | Concurrent posting cannot duplicate or skip a number; year rollover and three-day window                | local  |
| N-4  | Invoice numbered `HO` only when more than one unit supplies                                             | local  |
| N-5  | Allocation, receipt and over-receipt limits, including replacement goods                                | local  |
| N-6  | Weighted average: receipt, use, last-unit, reversal and refusal cases                                   | local  |
| N-7  | Advance auto-applied at invoice; concurrent payments cannot over-allocate                               | local  |
| N-8  | Outgoing cheque pending, cleared, bounced effects on supplier balance, expenses, refund credit and bank | local  |
| N-9  | Return credit, refund and replacement; no over-return                                                   | local  |
| N-10 | Expense splits and payment allocations add up                                                           | local  |
| N-11 | A PIN approval is used at most once                                                                     | local  |
| N-12 | Posted rows refuse edits except the listed one-time fields                                              | local  |
| N-13 | Invoice correction with returns and refunds; supplier refund limits                                     | local  |

## Stage A go/no-go checks (26 December 2026, local emulator only)

Run with `npm run test:db` on throwaway probe tables (`apps/api/test/d1`), Wrangler 4.176.0. These preceded the schema.

| #   | Check                                                                                   | Local result |
| --- | --------------------------------------------------------------------------------------- | ------------ |
| G1  | Migrations with multi-statement triggers apply from empty; a second run changes nothing | pass         |
| G2  | A sealed document posts with its stock movement and audit row                           | pass         |
| G3  | A failing last statement rolls back the whole batch and leaves no number gap            | pass         |
| G4  | A trigger abort during posting rolls back the whole batch                               | pass         |
| G5  | Stock cannot go below zero; of two dispatches of the last stock only one succeeds       | pass         |
| G6  | A change that matches no row aborts the batch                                           | pass         |
| G7  | Foreign keys, delete restriction, circular and self references                          | pass         |
| G8  | Numbers stay consecutive under simultaneous and failing postings, and restart by year   | pass         |
| G9  | Posted rows cannot be edited or deleted                                                 | pass         |
| G10 | Only one active allocation per payment and target                                       | pass         |
| G11 | A repeated submission creates one record                                                | pass         |
| G12 | Whole-rupee rounding, overflow detection, safe integer range                            | pass, note 1 |
| G13 | 200 lines inserted with one statement; limits                                           | pass, note 2 |

1. D1 binds a JavaScript number as SQL `REAL`. Cast it, or calculate from an `INTEGER` column; otherwise Rs 100.49
   rounds to 10099 paisa instead of 10000.
2. The emulator refused 101 bound parameters but accepted 60 statements in one batch. The hosted free plan allows
   50 queries per Worker invocation, so that limit is not tested here.

## Stage B schema checks (26 December 2026, local emulator only)

| Check                                                                                  | Local result |
| -------------------------------------------------------------------------------------- | ------------ |
| 61 STRICT tables; columns match tables.md; 241 foreign keys, all restricting deletion  | pass         |
| Every foreign key refuses a missing target and deletion of a referenced row            | pass         |
| Every named CHECK and every unique index refuses bad data                              | pass         |
| 200-line invoice, purchase and receipt, each one batch of 4 or 5 queries               | pass         |
| Trigger-based rules: ledgers, balances, numbering order, no edit or delete, row limits | not built    |

N-1 passed here. N-2 to N-13 were run in Stage C.

## Stage C trigger checks (26 December 2026, local emulator only)

`apps/api/test/d1/rules.test.ts` posts documents through the triggers, and every refusal code in migrations
0009 to 0014 is raised at least once. Year rollover is tested by writing last year's row with the numbering
trigger set aside, because the three-day window forbids back-dating.

| 200-line document         | Queries | Rows read | Rows written |
| ------------------------- | ------- | --------- | ------------ |
| Invoice                   | 3       | 7,429     | 4,812        |
| Order invoice             | 3       | 9,029     | 4,812        |
| Replacement invoice       | 3       | 8,836     | 4,812        |
| Return                    | 3       | 9,083     | 4,027        |
| Invoice correction        | 5       | 219,985   | 7,815        |
| Purchase                  | 4       | 4,405     | 2,006        |
| Goods receipt             | 3       | 172,820   | 4,211        |
| Stock adjustment (reduce) | 3       | 6,623     | 4,010        |

These counts leave out the audit row and any reads the application makes first. Returns and corrections read
every corrected invoice line in history (`v_sale_line_chain`), and the cash balance check reads every cash row of
the account, so these costs grow over time.

Not proven: hosted D1 behaviour, including its handling of trigger statements and its limits.
