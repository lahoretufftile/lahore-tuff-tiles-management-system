# migrations/

The approved 61-table schema (see [`docs/phase-1/tables.md`](../docs/phase-1/tables.md)), for Cloudflare D1.

| File | Contents                                           | Tables |
| ---- | -------------------------------------------------- | ------ |
| 0001 | Foundation and access                              | 8      |
| 0002 | Catalog and prices                                 | 8      |
| 0003 | Customers, suppliers, cash accounts, workers       | 8      |
| 0004 | Orders, invoices, customer money, returns          | 9      |
| 0005 | Purchases, receipts, supplier money, assets        | 11     |
| 0006 | Recipes, production, stock adjustments             | 6      |
| 0007 | Expenses, worker advances, loans, money, transfers | 8      |
| 0008 | Stock movements, stock balances, cash ledger       | 3      |

0001 to 0008 hold tables, constraints and indexes. Stage C adds the triggers:

| File | Contents                                                                        |
| ---- | ------------------------------------------------------------------------------- |
| 0009 | No delete or overwrite, frozen posted rows, numbering, approvals, account rules |
| 0010 | Invoices, customer payments and refunds, returns, invoice corrections           |
| 0011 | Purchases, receipts, supplier payments, credit notes and supplier refunds       |
| 0012 | Stock ledger, balances, average cost, production, adjustments                   |
| 0013 | Expenses, worker advances, loans, money entries, transfers                      |
| 0014 | Cash and bank ledger rows must match their source                               |

A refused rule aborts the whole batch with a short code such as `over_return`.

## Not enforced by the database

The application (Stage D onwards) still has to enforce these:

- which actions need the owner's PIN, and who may edit or void what (the database only stops an approval
  being reused or used for another record, and requires one for stock adjustments);
- price priority, spreading an order's discount, and supplier credit limits;
- that an audit row is written, with a reason where one is required;
- cancelling an invoice that has a return must post its replacement in the same batch (the database only
  checks that the replacement exists);
- the four cash accounts for HO, JC, PH and PL must be created at setup (no data is seeded), with opening
  balances entered before any payment;
- the correction of spent money (workflows section 10) must be one batch with its audit rows;
- replacement goods must be invoiced as a replacement, and order goods against their order. The database cannot
  tell that an unlinked invoice was meant to be either.

The database enforces the cash balance (`insufficient_funds`), recipe and dispatch rules (X-126 to X-128).
`v_production_variance` lists expected and actual material use.

No hosted database exists. Tests apply them to a local emulator with `npm run test:db`.

## Rules for code that writes to this database

- Turn typed money into integer paisa with `@ltt/shared` (`parseRupees`, never `Number` arithmetic).
- `CAST(? AS INTEGER)` a bound number before arithmetic in SQL.
- One user action is one D1 batch. Insert many lines with one `json_each` statement. Never split a
  transaction to get under the 50-query limit.
