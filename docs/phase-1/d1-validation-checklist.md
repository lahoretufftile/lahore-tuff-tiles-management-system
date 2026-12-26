# D1 validation checklist

**All items are "not run".** The previous checklist (D-1 to D-17, R-1) is in
[superseded/d1-validation-checklist.md](superseded/d1-validation-checklist.md). Its general checks (batch
rollback, trigger behaviour, foreign keys, limits, cost) carry over. New or changed checks for this draft:

| #    | Check                                                                                                   | Status  |
| ---- | ------------------------------------------------------------------------------------------------------- | ------- |
| N-1  | The 61-table schema can be created, including forward and circular references                           | not run |
| N-2  | A failed seal rolls back the whole batch and leaves no number gap                                       | not run |
| N-3  | Concurrent posting cannot duplicate or skip a number; year rollover and three-day window                | not run |
| N-4  | Invoice numbered `HO` only when more than one unit supplies                                             | not run |
| N-5  | Allocation, receipt and over-receipt limits, including replacement goods                                | not run |
| N-6  | Weighted average: receipt, use, last-unit, reversal and refusal cases                                   | not run |
| N-7  | Advance auto-applied at invoice; concurrent payments cannot over-allocate                               | not run |
| N-8  | Outgoing cheque pending, cleared, bounced effects on supplier balance, expenses, refund credit and bank | not run |
| N-9  | Return credit, refund and replacement; no over-return                                                   | not run |
| N-10 | Expense splits and payment allocations add up                                                           | not run |
| N-11 | A PIN approval is used at most once                                                                     | not run |
| N-12 | Posted rows refuse edits except the listed one-time fields                                              | not run |
| N-13 | Invoice correction with returns and refunds; supplier refund limits                                     | not run |
