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

These files hold tables, constraints and indexes only. **Triggers are not written yet** (Stage C), so
cross-row rules, ledger rows, cached balances and protection against edits are **not enforced**. Do not
apply them to a database that holds real data.

No hosted database exists. Tests apply them to a local emulator with `npm run test:db`.

## Rules for code that writes to this database

- Turn typed money into integer paisa with `@ltt/shared` (`parseRupees`, never `Number` arithmetic).
- `CAST(? AS INTEGER)` a bound number before arithmetic in SQL.
- One user action is one D1 batch. Insert many lines with one `json_each` statement. Never split a
  transaction to get under the 50-query limit.
