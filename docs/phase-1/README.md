# Phase 1: database design

**Status: design approved by the owner on 26 December 2026.** This folder is documentation only. No schema, migrations,
database, application code or Cloudflare resources exist for it. Nothing of the design is implemented.

Phase 2 Stage B adds the 61 tables and Stage C the triggers, as migrations in `/migrations`, tested on a
local D1 emulator only. No hosted database exists and nothing is deployed.

The design has **61 tables** and replaces the 45-table design, which is kept in [superseded/](superseded/).
Nothing in the design has been run anywhere; the older SQLite prototypes do not apply to it.

## Read in this order

| Document                                                                                                                                 | What it is                                              | State                  |
| ---------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------- | ---------------------- |
| [business-requirements.md](business-requirements.md)                                                                                     | The owner's requirements                                | Recorded               |
| [owner-decisions.md](owner-decisions.md)                                                                                                 | Decisions, current and superseded (Part 1D is newest)   | Current                |
| [workflows.md](workflows.md)                                                                                                             | How orders, invoices, money, stock and corrections work | New draft              |
| [tables.md](tables.md)                                                                                                                   | All tables, columns and relationships                   | New draft              |
| [er-diagram.md](er-diagram.md)                                                                                                           | Relationship diagrams                                   | New draft              |
| [access-and-audit.md](access-and-audit.md)                                                                                               | Sign-in, PIN, permissions, history                      | New draft              |
| [requirements-traceability.md](requirements-traceability.md)                                                                             | Requirement-by-requirement check                        | New                    |
| [migration-plan-and-risks.md](migration-plan-and-risks.md)                                                                               | Build order and risks                                   | New draft              |
| [validation-plan.md](validation-plan.md), [d1-validation-checklist.md](d1-validation-checklist.md)                                       | What must be tested                                     | New draft, nothing run |
| [rounding-vectors.md](rounding-vectors.md)                                                                                               | Rounding rules                                          | Older, partly applies  |
| [owner-questions.md](owner-questions.md)                                                                                                 | The 48-question register                                | History                |
| [integrity-audit.md](integrity-audit.md), [atomicity-demonstration.md](atomicity-demonstration.md), [test-registry.md](test-registry.md) | Evidence about the old design                           | History                |

## What changed

- **Removed:** stock transfers, the number counter table, roles and location permissions, the guard table.
- **Added:** orders, one invoice per delivery, supplying unit per line, purchase allocations and receipts, supplier
  returns and credit notes, assets, split expenses and expense payments, workers and advances, loans and money
  movements, two logins with names and PIN approvals, raw-material weighted average cost.

## Essential decisions

None open. The owner approved the design on 26 December 2026. It has not been tested on any database.

## Data to confirm before the price list is entered

Several product rates are unclear: see [price-list-ho.md](price-list-ho.md).

## Can wait until after database design

| #          | Question                                                                          | Proposed answer                                 |
| ---------- | --------------------------------------------------------------------------------- | ----------------------------------------------- |
| Q-D        | May unit cash pay an expense? Head Office records and pays all expenses.          | Allow, recorded by Head Office                  |
| Q-E        | Do orders need a number to quote to customers?                                    | No for now                                      |
| Q-T        | Do late corrections of other records (payments, receipts) also take today's date? | Yes                                             |
| Q-F        | Where a customer has their own price, does it come before the Head Office list?   | Yes                                             |
| R5         | Above a supplier's credit limit?                                                  | Warn and require PIN                            |
| R12        | Start date and opening figures?                                                   | One date, counted that day                      |
| R13        | Show paid, balance and status on invoices?                                        | Yes                                             |
| R14 / CL-1 | Backups: where, how often, how long, who tests?                                   | Daily, outside Cloudflare, monthly restore test |
| N3         | Spelling of "Zain Munira"?                                                        | Confirm                                         |
| CL-7       | Block posting after a restore until numbers are checked?                          | Yes                                             |
| CL-8       | Who closes a missing-number case?                                                 | Owner                                           |

Not covered by that approval and still awaiting a decision: the PIN list, the editing matrix and the other items marked **Proposed**.
