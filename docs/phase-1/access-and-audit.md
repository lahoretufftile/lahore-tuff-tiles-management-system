# Access, approval and audit

**Design approved by the owner on 26 December 2026. Not implemented. Items marked Proposed are not approved.** The previous design (roles and
location-restricted visibility) is in [superseded/access-and-audit.md](superseded/access-and-audit.md).

## 1. Who signs in

| Account                                    | Used by     | Then                                       |
| ------------------------------------------ | ----------- | ------------------------------------------ |
| `staff` (one shared username and password) | employees   | pick your own name                         |
| `owner` (separate)                         | Munir Ahmed | name is fixed to him; he alone has the PIN |

Employees: Munir Ahmed (CEO), Zain Munira, Husnain Munir and Umer (GM Sales), Abeer (Manager). The spelling of
"Zain Munira" is to be confirmed. Only the owner adds, changes or removes employees and important settings.
Employees cannot change passwords. Units have no access.

All five have broad access to the software. There are no roles, per-user permissions or location restrictions.

**Limitation:** with a shared password, the selected name is a claim, not proof. **Proposed:** the staff account
cannot select the owner's name, so owner actions are always from the owner sign-in.

## 2. Approved owner controls

| Action                           | Control                                 |
| -------------------------------- | --------------------------------------- |
| Edit or cancel a saved invoice   | Owner only                              |
| Edit a saved expense             | Owner only                              |
| Stock adjustment                 | Owner PIN and reason                    |
| Sensitive financial transactions | Owner PIN; which ones is the list below |
| Employees, important settings    | Owner only                              |

## 3. Proposed, awaiting approval

**PIN list additions:** invoice and expense edits, cancellations; cancel an expense; refunds; edit or cancel a
customer or supplier payment, including a bounced outgoing cheque; returns, credit notes, price reductions; owner
withdrawals and deposits, loans, bank-to-bank transfers; opening balances and bank accounts; reversing a receipt,
allocation, dispatch or production record; restoring a backup. Ordinary receipts, expenses, unit cash deposits and
worker advances would not need it.

**Editing matrix**

| Record                                                           | Staff may edit             | Cancel or reverse |
| ---------------------------------------------------------------- | -------------------------- | ----------------- |
| Customers, suppliers, products, materials, categories            | Yes, with reason           | Deactivate: owner |
| Selling prices, discount rates                                   | Yes, with reason           | Not applicable    |
| Orders, undelivered quantity                                     | Yes, with reason           | Yes, with reason  |
| Purchases with no receipt or payment                             | Own, with reason           | Own, with reason  |
| Production records                                               | Own, same day, with reason | Owner with PIN    |
| Recipes                                                          | As a new version           | Deactivate: owner |
| Deliveries, payments, returns, receipts, money, opening balances | No                         | Owner with PIN    |
| Machinery and equipment register                                 | Own, with reason           | Owner             |

Until this is approved, the earlier decisions X-27 and X-28 apply to records it covers: employees change only
their own entries, with a written reason.

The design does not depend on the outcome: the PIN list and this matrix are settings and Worker rules.

## 4. Enforcement

- Every API route needs a valid session with a selected name.
- Owner-only actions need an owner-account session. PIN actions need an unused `pin_approvals` row for that action
  and record. Both are Worker rules; the database stores the approval but cannot know who is at the keyboard.
- The database itself refuses edits to posted rows, deletes, negative stock and over-allocation.
- Failed sign-ins and PIN attempts are counted and locked out. A safe password hash on the free plan is untested.

## 5. Audit

Every create, edit, cancel and approval writes one append-only `audit_log` row with the account, selected name,
time, record, reason and before and after values. The owner can review all edits and cancellations. Employee
records are never deleted, including ones removed from the active list.

## 6. Backups

Automatic backups are required. Schedule, storage, retention and restore testing are open (R14, CL-1). After a
restore, numbering continues from the daily external record.
