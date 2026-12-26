# Migration order, risks and limitations

**Design approved by the owner on 26 December 2026. Not implemented. Items marked Proposed are not approved. No migration files exist.** The previous plan is in
[superseded/migration-plan-and-risks.md](superseded/migration-plan-and-risks.md).

## 1. Proposed order

Parents before children; ledgers and cross-table triggers last.

| Step | Contents                                                                                                       |
| ---- | -------------------------------------------------------------------------------------------------------------- |
| 0001 | locations, employees, accounts, sessions, pin_approvals, audit_log, business_settings, numbering_cases         |
| 0002 | units, categories, items, products, raw materials, conversions, stock levels, prices                           |
| 0003 | customers, phones, addresses, customer prices, suppliers, cash accounts, workers, expense categories           |
| 0004 | orders, invoices, payments, allocations, returns, refunds                                                      |
| 0005 | purchases, lines, allocations, receipts, supplier payments, credit notes, supplier returns and refunds, assets |
| 0006 | recipes, production, adjustments                                                                               |
| 0007 | expenses, expense payments, worker advances, loans, money entries, transfers                                   |
| 0008 | stock and cash ledgers, balances                                                                               |
| 0009 | cross-table triggers                                                                                           |

Some references point forward or in a circle (an invoice points at a return it replaces; a balance points at a
movement; receipt lines and supplier return lines point at each other). D1 handling of creating these must be checked before the order is fixed.

## 2. Main risks

| Risk                              | Why it matters                                                    | Response                                                  |
| --------------------------------- | ----------------------------------------------------------------- | --------------------------------------------------------- |
| Nothing is proven on D1           | Sealed posting, numbering and balances rest on triggers           | Run the validation checklist before any migration         |
| 61 tables and many triggers       | More to build and test than one week allows                       | Build in slices, each tested                              |
| Shared password                   | The selected name is not proof of who acted                       | Owner actions only from the owner sign-in (proposed)      |
| Weighted average in entry order   | Late or back-dated entries change later costs, never earlier ones | State it on reports                                       |
| Numbering after a restore         | Printed numbers could be reused                                   | Daily external record; restore procedure (CL-7)           |
| Password hashing on the free plan | CPU limit                                                         | Test before building sign-in                              |
| Free-plan limits and backups      | Storage, reads and export cost are unchecked                      | Check current published limits before approval of backups |

## 3. Not covered by this design

Bill photographs have no storage (it would need a service not yet approved; a text reference is kept). Offline
use, Urdu interface, tax, depreciation, product costing and stock transfers are out of Phase 1.
