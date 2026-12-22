# Questions that need the owner's decision

**Please answer these before any migration is written.** Each has a **proposed default**; replying
"accept all defaults" is a valid answer. Priority:

- **Schema** — the answer changes tables or constraints and is expensive to change later (SQLite `ALTER` is limited). Answer first.
- **Logic** — changes application rules only; easy to change later.
- **Later** — no effect on this design; can wait.

## Already confirmed (recorded, no action needed)

| #   | Confirmed rule                                                                                                                                           |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-1 | Locations are data, not code, and any number of them must be supported. (The **specific** list of locations is _not_ treated as confirmed: see Q-1.)     |
| C-2 | Admin sees all customer balances and transactions across locations.                                                                                      |
| C-3 | Operators see a customer's **total** outstanding balance across all locations, but invoice and transaction **detail** only for assigned locations.       |
| C-4 | A customer may pay an invoice at a different location. The invoice stays with the selling location; the payment is recorded where the money is received. |
| C-5 | Stock transfers use dispatch → in transit → receive, with shortages, damage and discrepancies recorded and a full audit trail.                           |

These answer Phase 0 open questions 1, 2 and 3.

## A. Locations

| #   | Question                                                                                                                                                                                                                                                        | Priority | Proposed default                                                                                                   |
| --- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------------------------------------------------------------------------------------------------------------------ |
| Q-1 | **Which locations exist at the start?** Candidate A: one Factory and one Outlet/Shop (Phase 0, merged). Candidate B: Manufacturing Units 1-3 plus a Head Office, no outlet (Phase 1 kickoff message only). Please confirm one, with codes, names and addresses. | Logic    | Candidate A until confirmed. See the evidence table in the README.                                                 |
| Q-2 | For each location (and for an office-type location if one exists): may it hold cash, pay expenses, receive customer payments, hold stock, sell, produce?                                                                                                        | Logic    | Factory: all yes. Outlet: cash, receive payments, stock, sell = yes; produce = no. Office: cash and payments only. |
| Q-3 | If there is more than one factory: do they sell directly to customers, or only produce and transfer?                                                                                                                                                            | Logic    | Every factory can produce, hold stock and sell.                                                                    |
| Q-4 | Document-number prefixes: one sequence per location (`A-INV-…`) or one company-wide sequence?                                                                                                                                                                   | Logic    | Per location, per document type.                                                                                   |

## B. Customers and money

| #    | Question                                                                                                                                                                                       | Priority | Proposed default                                                                                           |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ---------------------------------------------------------------------------------------------------------- |
| Q-5  | When a customer pays, which invoices does it settle by default: oldest first across **all** locations, the receiving location's invoices first, the Operator's choice, or leave it on account? | Logic    | Oldest first across all locations (FIFO); Admin or an authorised user can allocate manually.               |
| Q-6  | When one location receives cash for another location's invoice, must the cash be formally handed over and recorded between locations?                                                          | Schema   | Not in v1: report "cross-location collections" only. A settlement document can be added later.             |
| Q-7  | Credit limits: per customer? Hard block or warning? Any limit on how many days an invoice may stay unpaid? Who can override?                                                                   | Logic    | Per-customer limit across all locations; hard block; only Admin raises limits. No overdue-days rule in v1. |
| Q-8  | Discounts: allowed at all? Per line, per invoice or both? Maximum percentage? Which users?                                                                                                     | Logic    | Disabled. When enabled: per-user maximum, Admin-granted.                                                   |
| Q-9  | May customers pay in advance (credit on account)? Do you ever refund that credit in cash?                                                                                                      | Schema   | Advances allowed. Cash refund of on-account credit is not in v1 (only refunds on sale returns).            |
| Q-10 | Cheques: do you need post-dated, cleared and bounced states, or is "record when received; void if it bounces" enough?                                                                          | Schema   | Record when received; void if bounced.                                                                     |
| Q-11 | Walk-in buyers: do you need their name or phone on the invoice?                                                                                                                                | Logic    | Optional free-text name only.                                                                              |
| Q-12 | Do invoices need sales tax / GST lines (even without FBR integration)?                                                                                                                         | Schema   | No tax lines in v1.                                                                                        |
| Q-13 | Do you need CNIC / NTN numbers for customers?                                                                                                                                                  | Schema   | No — collect only name, phone, address (less personal data to protect).                                    |

## C. Products, units and stock

| #    | Question                                                                                                                                                                             | Priority | Proposed default                                                                                            |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------- | ----------------------------------------------------------------------------------------------------------- |
| Q-14 | For each product and raw material: the base unit and the selling/buying units with exact conversions (e.g. 1 box = N pieces = X sq ft). Are 3 decimal places enough?                 | Schema   | Quantities in thousandths of the base unit; conversions per item.                                           |
| Q-15 | May stock go negative (selling before production or purchase is entered)?                                                                                                            | Schema   | No. Sales that exceed recorded stock are refused. (If "yes", the design changes to a per-location setting.) |
| Q-16 | Transfers: does a request need Admin approval before dispatch? Can one transfer be received in several deliveries? After how many days should an unreceived transfer raise an alert? | Schema   | No approval step (source Operator dispatches); one receipt per transfer; alert after 3 days.                |
| Q-17 | Goods that arrive damaged: write them off, or keep them as a separate "damaged stock" you may sell cheaply? Who bears the loss?                                                      | Schema   | Write off and report the discrepancy to Admin.                                                              |
| Q-18 | Stock counts and write-offs: Admin only? Do you do periodic physical counts?                                                                                                         | Logic    | Admin only; counts recorded as adjustments with a reason.                                                   |
| Q-19 | Do you buy **finished** tiles or products from others for resale, or only raw materials?                                                                                             | Schema   | Raw materials only.                                                                                         |
| Q-20 | Opening balances: what cut-over date? Where do the starting stock, customer balances, supplier balances and cash figures come from?                                                  | Logic    | One cut-over date; entered as opening documents; reconciled before go-live.                                 |
| Q-21 | Prices: one standard price per product? Different prices by location, or wholesale/dealer price lists?                                                                               | Schema   | One standard price, optional per-location override; tiers reserved for later.                               |

## D. Production

| #    | Question                                                                                                                                                 | Priority | Proposed default                                                                              |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | --------------------------------------------------------------------------------------------- |
| Q-22 | Recipes: is there one recipe per product? If actual material use differs a lot from the recipe, should posting be blocked or only flagged for the Admin? | Logic    | One active recipe version per product; flag, do not block.                                    |
| Q-23 | Do tiles cure or dry for days before they can be sold? Should that waiting stage be tracked?                                                             | Schema   | No: output is available when the batch is posted.                                             |
| Q-24 | Rejected or second-grade tiles: scrap them, or sell them as a separate "second grade" product?                                                           | Schema   | Scrap, recorded on the batch but not stocked. (Second grade can be a separate product later.) |
| Q-25 | Do you want production cost and profit reports (material cost, labour, electricity)? If yes, which costing method (e.g. weighted average)?               | Schema   | Not yet. Purchase costs can be captured; a column is reserved on stock movements.             |
| Q-26 | Do you need to record shifts, machines or workers on a batch?                                                                                            | Later    | No.                                                                                           |

## E. Documents and controls

| #    | Question                                                                                                                   | Priority | Proposed default                                                                 |
| ---- | -------------------------------------------------------------------------------------------------------------------------- | -------- | -------------------------------------------------------------------------------- |
| Q-27 | Invoice and receipt numbering: format, and does it restart each financial year (July–June)? Must it be gap-free?           | Logic    | `MU1-INV-2026-27-000123`, restarts each July, gap-free.                          |
| Q-28 | Who may void or reverse documents, and within how many days?                                                               | Logic    | Admin only, any time, with a reason. (Operator voiding can be enabled per user.) |
| Q-29 | How many days back may entries be dated? Do you want a daily or monthly "close" that locks a period?                       | Logic    | 3 days; no formal period close in v1.                                            |
| Q-30 | Invoice content and language: English, Urdu or both? A4 and thermal printer width (58 mm or 80 mm)? Footer text and terms? | Later    | English first; A4 and 80 mm thermal.                                             |
| Q-31 | Expense categories and any approval thresholds?                                                                            | Later    | Admin maintains the category list; no approvals in v1.                           |
| Q-32 | Cash accounts: one cash drawer per location, plus bank or mobile-wallet accounts? Do you do an end-of-day cash handover?   | Logic    | One cash account per location plus optional bank; no formal handover in v1.      |

## F. Security and operations

| #    | Question                                                                                                                                          | Priority | Proposed default                                                |
| ---- | ------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | --------------------------------------------------------------- |
| Q-33 | How should people sign in: username + password, a PIN, a phone one-time code? Extra protection for Admins?                                        | Logic    | Username + password; stronger Admin protection added later.     |
| Q-34 | Roughly how many users and Operators, and do people share devices or computers?                                                                   | Logic    | A handful; one account per person, no sharing.                  |
| Q-35 | Is an internet-only system acceptable at the factories (no offline mode)? How reliable is connectivity and power?                                 | Schema   | Online only; retries are safe because every post is idempotent. |
| Q-36 | How long must records be kept, and who owns backups and exports?                                                                                  | Later    | Keep everything; periodic export delivered to the owner.        |
| Q-37 | If the free Cloudflare limits become a problem (login CPU time, daily writes), is moving to a paid plan acceptable, or must everything stay free? | Logic    | Stay free until a limit is proven; ask again before spending.   |

## Known gaps (not yet designed; say if any must be in v1)

Refunding customer credit in cash; returning goods to a supplier (purchase returns); cheque clearing
states; formal cash settlement between locations; work-in-progress stages; tax lines on invoices.

## G. Added in the correction passes

| #    | Question                                                                                                                                                                                                                                                                      | Priority | Proposed default                                                                                             |
| ---- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | ------------------------------------------------------------------------------------------------------------ |
| Q-38 | Rows created **by a database trigger** (reversal rows, transfer and production movements, walk-in allocations) cannot use Worker-made time-ordered ULIDs. May they use a random 26-character hex id, or must every id be a ULID (which needs a spare-ID pool for every void)? | Schema   | Random hex id for trigger-created reversal rows; ULID everywhere else. Cosmetic: only sort order is lost.    |
| Q-39 | Header-level discounts: v1 supports **line** discounts only (header discount = sum of line discounts). Is a separate whole-invoice discount needed?                                                                                                                           | Logic    | No. Add later as a distributed allocation across lines if needed.                                            |
| Q-40 | Confirm that stock may **never** be negative (no backorders; a sale beyond recorded stock is refused). The `allow_negative_stock` setting was removed because it contradicted the `CHECK`.                                                                                    | Schema   | Confirmed as never negative; revisit only if you need to sell before stock is entered (Q-15).                |
| Q-41 | Upper bounds on one line: quantity up to 100,000 units (`entered_qty_milli <= 100000000`) and unit price up to PKR 100,000 (`unit_price_paisa <= 10000000`)? These keep every calculation exact in JavaScript and are rounding-vectors.md R4.                                 | Schema   | Accept those bounds; nothing in tile or raw-material trading approaches them.                                |
| Q-42 | Expected volumes for the D1 cost test (checklist D-8): sales documents and lines per month, movements per item per year, how many items and customers?                                                                                                                        | Schema   | Assume 2,000 sales a month, 8 lines each, 300 items, 1,000 customers, 5 years of history.                    |
| Q-43 | May a cash account balance go **negative** (an expense or refund larger than the money recorded)? The design allows it and reports it, because real cash is often entered late.                                                                                               | Logic    | Allow, and show it on the reconciliation report.                                                             |
| Q-44 | Credit limit **warn** mode (Q-7): confirm that the sale then posts only with a written reason, and say **who** may override (Admin only, or also an Operator with a permission). Block mode never accepts a reason.                                                           | Logic    | Default stays `block`. In `warn` mode the override needs the permission `sales.credit_override`, Admin only. |
| Q-45 | Refunding **credit already on account** in cash is not supported in v1 (only the cash refund chosen at return time). Needed in v1?                                                                                                                                            | Logic    | Not in v1; the customer uses the credit on a later invoice.                                                  |
| Q-46 | Documents that are saved but never sealed (a Worker or browser failure) stay inert and are listed on a daily report. Who clears them, and after how long are they voided as abandoned?                                                                                        | Later    | Admin reviews the report; abandoned documents are voided after 7 days with reason "abandoned".               |
