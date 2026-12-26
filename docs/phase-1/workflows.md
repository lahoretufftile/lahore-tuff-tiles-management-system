# Workflows and business rules

**Design approved by the owner on 26 December 2026. Not implemented. Items marked Proposed are not approved.** Tables are defined in
[tables.md](tables.md). The previous workflows are in [superseded/workflows.md](superseded/workflows.md).
Rules marked **Proposed** are not owner decisions.

## 1. How anything is posted

1. A name is selected on the signed-in session. Without it nothing can be saved.
2. If the action is on the PIN list, the owner enters the PIN and one `pin_approvals` row is created for that record.
3. One database batch: insert the document as `unsealed`, insert its lines, mark it `posted`, write `audit_log`.
4. On `posted`, triggers check totals and limits and create the stock and cash rows. Any failure rolls back the whole batch.

The database must enforce the rules; checks in the Worker only give friendlier messages. A change that matches
no row must abort the batch (the audit statement reads the changed row back). **Nothing here is proven on D1.**

## 2. Order, dispatch and invoice

```mermaid
stateDiagram-v2
    [*] --> Pending
    Pending --> InProduction
    Pending --> Ready
    InProduction --> Ready
    Ready --> Delivered: all quantity dispatched and confirmed
    Delivered --> Ready: correction leaves quantity outstanding
    Pending --> Cancelled
    InProduction --> Cancelled
    Ready --> Cancelled
```

- An order moves no stock and creates no due. It can be cancelled after production starts; it keeps its history.
- **Each physical delivery is one invoice.** Posting it is the dispatch: stock leaves each supplying unit and the
  customer's due starts.
- One vehicle loading from several units is one invoice numbered `HO`. Separate trips from JC and from PH are two
  invoices, `JC` and `PH`. Example: `JC-INV-2027-000001`.
- A counter sale with no order is an invoice with no `sales_order_id`.
- "Delivered" is confirmed afterwards on the invoice. Customer pickup can be confirmed at once.
- An order with some deliveries made stays in its status until all quantity is dispatched; remaining quantity =
  ordered minus quantity on posted invoices. Returns do not reopen an order.
- **No dispatch above the order (X-128).** Posted invoices for an order line never exceed its ordered quantity;
  cancelled invoices do not count. To send more, increase the order first. Every product line on an order invoice
  names its order line. The delivery charge needs none. Extra goods go on a separate invoice.

**Correcting an invoice (X-101).** The original is cancelled with a reason and kept with its history. The
replacement is a new invoice with a new number, linked to the original (details in section 10).

**Rounding (X-103).** Each invoice line and invoice-discount share is a whole number of rupees, stored in paisa.
Half a rupee rounds up (X-107): Rs 100.50 becomes Rs 101. Each line's gross value, its discounts and the
delivery charge are whole rupees, so the invoice total never carries paisa.

**Invoice total** = lines at rate, less line discounts, less the invoice discount, plus the delivery charge.
**Price on a new line.** Head Office creates every invoice (X-9), so every invoice uses the active Head Office
list ([price-list-ho.md](price-list-ho.md)), including goods supplied by JC, PH or PL under a unit or `HO` number
(X-99). No separate unit price is used. Each line records its actual supplying unit, and posting reduces stock
from that unit only. The rate is copied to the line, per square foot or per piece, so a changed list never alters
a saved invoice. Customer prices and discounts, and changing a price on the invoice, remain available.
**An invoice for an order uses the price agreed on the order (X-109)**, not a later list price. Goods not on an
order take the active list price.
**Proposed:** a customer's own price comes before the list; a back-dated invoice takes the price in effect on its
date.

**Proposed:** the order's delivery charge goes on the delivery it belongs to; an order discount rate carries to
each invoice (a fixed amount off is entered on the invoice itself); cancelling a part-delivered order leaves the
posted invoices in place.

## 3. Customer money

```mermaid
flowchart LR
    O[Order] -->|advance| P[Customer payment]
    P -->|applied when the delivery is invoiced| I[Invoice]
    I -->|unpaid part| D[Customer due]
    R[Return] -->|return credit| P
    P -->|unused money or credit| F[Refund]
```

- One payment can cover many invoices, and one invoice can take many payments.
- An advance is held against its order. When a delivery invoice posts, the unused advance of that order is applied
  to it automatically, up to the amount due.
- **Due** = invoice total, plus any return adjustment, minus active allocations. An advance is applied up to that amount. **Customer balance** = total dues minus unused money and credit.
- Cancelled order: the unused advance is refunded, with approval and audit history.
- Cash received at a unit is recorded against that unit's cash box. Head Office acknowledges it. Until then the
  invoice shows "paid, not yet acknowledged" and is not treated as fully paid (X-15).
- Bank transfers and deposits go to a Head Office bank account.

### No balance below zero (X-126)

Money going out never exceeds the account balance less its pending cheques. This applies to supplier and expense
payments, refunds, worker advances, loans given, withdrawals, transfers, and to voiding money received. There is
no PIN override. A written cheque reserves its amount until it clears, bounces or is voided, so the account named
on it is fixed. A receipt that has been spent cannot simply be voided; see section 10. Opening balances are
entered before any payment.

### Cheques (outgoing only)

Customers do not pay by cheque (X-108): their payments are cash or bank transfer. The business's own cheques pay
suppliers, expenses and customer refunds.

```mermaid
stateDiagram-v2
    [*] --> Pending: cheque written
    Pending --> Cleared: bank cash row is created
    Pending --> Bounced: stops counting as paid
```

The bank balance changes only when a cheque clears. While pending it counts as paid: against the supplier
balance (X-105), the expense, or the customer's credit (X-106). A bounce deletes nothing:

| Bounced cheque for | Effect                                                             |
| ------------------ | ------------------------------------------------------------------ |
| Supplier payment   | Allocations are reversed; it is neither a payment nor an advance   |
| Expense payment    | The expense is unpaid again                                        |
| Customer refund    | Balance restored: the amount is owed to the customer again (X-111) |

**Proposed:** reversal of a cheque that bounces after clearing, through the normal void with PIN.

## 4. Returns

Stock comes back only when goods physically arrive at a unit. The return is numbered for that unit. It creates a
return credit, applied first to the unpaid part of the same invoice.

| Chosen per return | What happens to the rest of the credit                                                             |
| ----------------- | -------------------------------------------------------------------------------------------------- |
| Refund            | Paid back at once as a `customer_refunds` row                                                      |
| Credit            | Stays on the customer's account                                                                    |
| Replacement       | Stays as credit; a new delivery invoice for the replacement goods uses it and points at the return |

- `sellable` goods return to finished stock. `damaged` goods are recorded and not stocked.
- The original invoice is not changed. A line cannot be returned more than it was sold.
- Credit uses the line's net value after discounts. **Proposed:** the delivery charge is not credited.
- A replacement is a new invoice linked to the return, paid from the return credit (X-102).
- An exchange for a different product is a Credit return; the new product is sold on a separate invoice paid from
  the credit.
- Replacement goods (X-128) need a return settled as Replacement. Per product, the posted replacement invoices
  never exceed the returned quantity. They do not count against the order. A return with a posted replacement
  cannot be cancelled until that invoice is.
- Return credits are whole rupees and all returns of a line never exceed its net value (X-110).

## 5. Purchasing

```mermaid
flowchart LR
    PU[Purchase at Head Office] --> AL[Allocation per unit]
    AL --> RC[Receipt at the unit]
    RC -->|material| ST[Stock and average cost]
    RC -->|supply| EX[Expense in profit and loss]
    RC -->|asset| AS[Asset register]
    PU --> PY[Supplier payment]
    RC --> CN[Return or credit note]
    CN --> SR[Supplier refund, cash or bank]
```

- A purchase can be recorded before arrival. One purchase can arrive in several receipts.
- Allocations of each line add up to the line. A wrong one is reversed with a reason and a new one entered. After a
  part receipt, the allocation is closed and only the remainder is allocated elsewhere.
- Stock changes only on receipt. This replaces the X-60 wording that stock rises when the purchase is posted.
- Payments are separate, many to many. An unused payment is the supplier advance.
- Returns and later price reductions are credit notes. A return of material also takes it out of stock. A price
  reduction applies to received goods only; before receipt, the purchase is voided and entered again.
- Transport and unloading are ordinary expenses.
- **Money returned by a supplier (X-114, X-118)** is received by cash or bank transfer and linked to the original
  payment, and to the return or price reduction when there is one. Only money not covering received goods can come
  back: a refund is never more than the supplier is still holding from that payment.
  - **Overpaid purchase (X-119, X-121):** the refund may be taken against either payment, up to the total actual
    excess. It names the purchase; one refund covers one purchase. An advance not linked to a purchase needs none.
    Example: payments of Rs 30,000 and Rs 20,000 on a Rs 50,000 purchase with Rs 40,000 received leave Rs 10,000
    refundable, from either payment or as Rs 6,000 and Rs 4,000.
  - With a note: Rs 10,000 of paid goods are returned; the supplier may refund Rs 4,000 now and Rs 6,000 later.
  - Without a note: Rs 50,000 is paid in advance and nothing has arrived; a refund of Rs 20,000 leaves a Rs 30,000
    advance.

**Supplier balance (X-100).** Liability begins when goods are physically received. A part receipt owes only its
share of the discounted line total, and a full receipt owes exactly that total. A purchase with nothing received
owes nothing. Money paid before receipt is a supplier advance, even when already allocated to that purchase. The
balance is receipt values plus opening due, less credit notes and payments that have not bounced or been voided,
plus refunds received from the supplier. A negative result is the advance. A replacement receipt is not a receipt value for this purpose.

**Replacing defective goods.** A `replacement` note has no money value. The goods leave stock, and the receipt of
the replacement points at the returned line: it adds no liability and restores the value that left. The pair
does not affect profit and loss. If replacement never comes, the owner voids the note and enters a return.

Example: 100 units at Rs 1,000 are received (owed Rs 100,000), 10 are returned and 10 replacements arrive. Owed
is still Rs 100,000.

**Open (R5):** what happens above a supplier's credit limit. **Proposed:** warn and require the owner PIN.

## 6. Production

- A batch is posted when production is complete. Good quantity is added to finished stock of that unit.
- Materials come from the recipe scaled to output; actual quantity can be changed. Waste is part of the actual
  quantity and is also recorded. Stock leaves once: actual less waste as `production_consume`, waste as
  `production_wastage`.
- Damaged finished tiles are recorded and not stocked. No curing stage, no second grade.
- Expected use is recipe quantity x (good + damaged) / batch output, rounded half up to a thousandth (X-127).
  900 good and 100 damaged tiles count as 1,000.
- Only an active recipe can be used, and each of its materials has one usage line. Other materials may be added,
  with expected quantity zero. Differences are reported (`v_production_variance`), not blocked.
- A recipe lists a material once. After its first batch it is frozen; a change is a new version.

## 7. Stock

| Movement type                                        | Source                | Quantity | Raw-material value                              |
| ---------------------------------------------------- | --------------------- | -------- | ----------------------------------------------- |
| `purchase_receipt`                                   | receipt line          | +        | receipt line value; replacement: value returned |
| `supplier_return`                                    | return line           | -        | at current average                              |
| `production_consume`, `production_wastage`           | usage line            | -        | at current average                              |
| `production_output`                                  | batch                 | +        | none (quantity only)                            |
| `sale_issue`                                         | invoice line          | -        | none                                            |
| `sale_return_restock`                                | return line, sellable | +        | none                                            |
| `adjustment_in`, `adjustment_out`, `opening_balance` | adjustment line       | + or -   | average, or the entered cost                    |
| `reversal`                                           | the reversed movement | opposite | exactly the original value                      |

- Stock never goes below zero. Counts and adjustments need a reason and the owner PIN.
- There are no transfers between units. If goods must be corrected between units, that is two adjustments with
  reasons. **Proposed**, since no transfer requirement exists.

### Weighted average cost (raw materials only)

Kept per material per unit, in entry order. Buy 100 bags at Rs 1,000 and then 100 at Rs 1,200: average Rs 1,100.
Using 150 bags costs Rs 165,000 and leaves 50 bags worth Rs 55,000.

- Value out = stock value x quantity / stock quantity, rounded half up. Taking the last quantity takes all the value.
- Voiding a receipt removes exactly its value, and is refused if quantity or value would fall below zero.
- A later price reduction does not revalue stock. **Proposed:** it shows in profit and loss on its own date.

## 8. Expenses, workers and money

- An expense has a category and one or more location splits that add up to it. Payments are separate and many to many.
- A wage advance deducted from an expense counts as settling that part of it.
- Production expenses are those in a category marked as production. They link to a location, never to a product.
- Workers: an advance is not an expense. A wage is recorded in full; the part deducted from an advance reduces the
  advance and only the rest is paid in cash.
- Unit cash goes to Head Office cash or a bank as a numbered `COL` transfer. What has not been deposited stays visible.
- Owner withdrawals and deposits, loans and bank-to-bank transfers are recorded and never affect profit.

## 9. Profit and loss

For a date range, for the whole business:

|                                            | Source                                                              |
| ------------------------------------------ | ------------------------------------------------------------------- |
| Invoiced sales, including delivery charges | `sales`                                                             |
| less returns                               | `sale_returns`                                                      |
| less materials used and lost               | raw-material movement values for consumption, waste and adjustments |
| less supplies received                     | receipts of `supply` lines                                          |
| less expenses                              | `expenses` (by location through `expense_splits`)                   |
| plus or less return adjustments            | `sales.return_adjustment_paisa`                                     |
| plus or less supplier price differences    | notes on material and supply lines, against the value taken out     |

Expense reports include supply receipts (fuel, oil, spare parts). Void records, opening balances and opening stock are left out. Purchases of raw materials and assets, loans, owner money and transfers are not in it. There is no cost per
product, no overhead allocation, no product profit and no tax. Finished stock is shown in quantities only.

## 10. Corrections

A posted record is never edited or deleted. A correction voids it with a reason, which writes opposite stock and
cash rows, and enters a replacement. **This means an edited invoice gets a new number**; the old one stays, marked void.

| Cannot be voided while                        | First                                      |
| --------------------------------------------- | ------------------------------------------ |
| an invoice has a return and no replacement    | void the return, or correct the invoice    |
| a receipt's stock has been used               | adjust, or correct the later records       |
| a purchase has receipts or payments           | void the receipts; reverse the allocations |
| a payment is allocated or refunded            | reverse those first                        |
| an expense has payments or advance deductions | reverse the allocations; void deductions   |
| a receipt has goods returned from it          | void the return note                       |
| a return note has a replacement or a refund   | void that receipt or refund                |

### Correcting an invoice

One batch, owner only, with a reason:

1. The original is cancelled. It keeps its number, date, lines and reason.
2. Its payment and credit allocations are reversed.
3. The replacement is posted, linked to the original, and the money is applied to it. Any excess stays as credit.

**Returns and refunds are not moved (X-112, X-117).** They stay on the original. A refunded amount stays used up, so it
cannot be refunded twice. The replacement must keep each returned product, at no less than the returned
quantity, for the same customer. Later returns are entered against the replacement and count the earlier ones.
A wrong return on a corrected invoice is voided together with a further correction of the replacement.

These rules cover every earlier invoice in a chain of corrections: a second correction keeps counting the first
invoice's returns. Each line with returns is carried to exactly one line of the replacement. A replacement cannot
be cancelled outright while any invoice in its chain has a return. If a correction leaves order quantity
undelivered, the order goes back from Delivered to Ready.

**Price changes (X-115, X-116).** If a correction changes the price of returned goods, the replacement carries
the difference as a return adjustment: a charge or a credit. Returns are valued at the corrected price. Example: 10 units at Rs 100 are paid, 2 returned and Rs 200 refunded. The price should
have been Rs 90. The replacement totals Rs 900, adjustment +Rs 20, due Rs 920, so the customer has Rs 80 credit.

**Date (X-113).** If the original is older than the three-day back-dating period, the replacement is dated today
and numbered in today's year. The sale then counts in today's reports, not the original month. **Proposed:**
prices are copied from the original unless they are what is being corrected.

### Correcting money already spent (X-126)

Applies to customer receipts, supplier refunds, money entries, transfers and advance repayments. When voiding the
wrong record would take the account below zero, one batch, with a reason:

1. Reverse the allocations of the wrong record.
2. Enter the correct record first, with its own new number.
3. Void the wrong record.
4. Set `replaces_id` on the correct record to the wrong one, once.
5. Write the audit rows, then allocate the money.

Both records and all their cash rows remain. If the correct amount is lower, or the entry was a duplicate, and the
money is gone, the correction stays refused until the real source of that money is recorded (a transfer, an owner
deposit or another receipt) or a wrong outgoing entry is voided first. An entry is never invented to make room.
Until then the wrong record stays, including any customer credit it gives. A supplier refund or advance repayment
that used the whole amount cannot be entered first, so it also needs that funding before it is voided.

Only these fields of a posted row can change, each once and audited: delivery confirmation, cheque state, Head
Office acknowledgement, the void fields, and the correction link of step 4. Order status is not a sealed field.

## 11. Numbers and dates

- Format `LOCATION-CODE-YEAR-000001`; the year comes from the document date; restart each January.
- At most three days back; never in the future. A year closes when its window passes.
- A daily record of the highest numbers, automatic and manual, is used after a restore.
- A detected gap opens a numbering case that is closed with a written explanation.
- **Proposed:** paper notes from a Head Office outage that are over three days late are dated today, with the
  actual date written in the notes.

## 12. Opening balances

| Item                                  | Recorded as                                                                        |
| ------------------------------------- | ---------------------------------------------------------------------------------- |
| Raw-material and finished stock       | `stock_adjustments` of type `opening_balance` (raw materials with unit cost)       |
| Cash and bank                         | `money_entries` of type `opening_balance`                                          |
| Customer due / advance                | `sales` of type `opening_balance` / `customer_payments` with `opening_advance`     |
| Supplier due / advance                | `purchases` of type `opening_balance` / `supplier_payments` with `opening_advance` |
| Pending outgoing cheques, open orders | normal supplier, expense or refund payment (state `pending`); normal orders        |
| Worker advances, loans                | `opening` entry; `opening_loan` entry                                              |

Opening stock (X-120) is a separate record for each location, with the owner PIN and no `ADJ` number.

The start date and figures are not yet given (R12).
