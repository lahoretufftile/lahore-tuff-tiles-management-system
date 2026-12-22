# Cloudflare D1 validation checklist (NOT executed)

**PROPOSAL — documentation only.** No test in this file has been run. No Cloudflare resource exists, and none
was created for Phase 1.

> **Status in this commit: D-1 to D-14 and R-1 are all unverified ("not run").** SQLite prototype results (240 asserting results, 6 concurrency experiments) are **not** D1 results and mark nothing here complete. SQLite concurrency does not establish D1 concurrency behaviour. The complete 45-table design has not been run as one schema anywhere. D1 compatibility is a mandatory gate before any migration is written.

> **Compatibility rule.** Until every row below is marked **PASS** from a run against a **remote D1
> database**, no document may say that this design "works on D1" or "is compatible with D1". Everything
> described in [tables.md](tables.md) and [workflows.md](workflows.md) is verified, at most, against SQLite
> 3.53.1 prototypes ([atomicity-demonstration.md](atomicity-demonstration.md)).

## 1. How and where to run it

| Tier | Where                                                           | What it can prove                                                      | What it cannot prove                                         |
| ---- | --------------------------------------------------------------- | ---------------------------------------------------------------------- | ------------------------------------------------------------ |
| T0   | Plain SQLite (done: prototypes #1 to #3)                        | The SQL logic is self-consistent                                       | Anything about D1                                            |
| T1   | `wrangler d1 execute --local` / local emulator                  | The same SQL parses and runs on Cloudflare's local build of the engine | Real D1 behaviour (limits, error text, concurrency, billing) |
| T2   | A **disposable remote D1 database** (free plan)                 | Real D1 behaviour for items D-1 to D-8 and D-10 to D-14                | Production volume unless seeded with synthetic data (D-8)    |
| T3   | A **throwaway Worker** bound to that database, parallel callers | Concurrency (D-7) and per-invocation limits through the real runtime   | Nothing beyond the test's own workload                       |

Creating a remote database and a Worker are Cloudflare resources. They need the owner's explicit go-ahead in a
later phase and must be deleted afterwards. The result table (section 4) records date, tooling version and
outcome for each row; a failed row is a **design change request**, not a note.

## 2. Checklist

Each row: question, why the design depends on it, procedure, pass criterion, and what to change if it fails.

### D-1 (U-D1) Engine version and SQL features

| Item        | Content                                                                                                                                                                                                                                      |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | Partial and expression indexes, `json_each`, `json_extract`, window functions (FIFO allocation), `INSERT ... ON CONFLICT DO UPDATE`, `INTEGER PRIMARY KEY AUTOINCREMENT`, `randomblob`, `date('now')`, `CHECK`s with subqueries in triggers. |
| Procedure   | `SELECT sqlite_version();` then run one minimal statement per feature above.                                                                                                                                                                 |
| Pass        | Every feature works; the version is recorded.                                                                                                                                                                                                |
| If it fails | Rewrite the failing construct (for example a plain unique index in place of a partial one); update tables.md.                                                                                                                                |

### D-2 (U-D2) How errors reach the Worker

| Item        | Content                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | The Worker maps database errors to messages by **label**: `RAISE(ABORT, 'sale_has_no_lines')` and similar, plus `CHECK`/`UNIQUE`/`FOREIGN KEY` failures (for example `insufficient_stock` from `CHECK (quantity_milli >= 0)`).                                                                                                                                                                                                                                                                                                                                                               |
| Procedure   | In a `db.batch()` trigger a `RAISE(ABORT,'label')`, a `CHECK`, a `UNIQUE`, a `NOT NULL` and a foreign-key violation. Include the read-back audit statement of prototype #6 (an `INSERT` into `audit_log` whose `entity_id` is a scalar subquery that returns `NULL`) and confirm the whole batch aborts and a preceding statement is rolled back. Capture the thrown error object (message text, any `cause`). Repeat with **named** constraints (`CONSTRAINT stock_not_negative CHECK (...)`). Also test `RAISE(ABORT, NEW.label)` (an expression as the message), which the design avoids. |
| Pass        | The literal label can be extracted deterministically; named constraints appear by name in the text.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| If it fails | If constraint text is unstable, the Worker cannot map `CHECK` failures reliably: name every constraint the Worker must recognise, or turn those rules into trigger `RAISE` labels. If `RAISE` text is mangled, switch to a numeric code table.                                                                                                                                                                                                                                                                                                                                               |

### D-3 (U-D3) Trigger firing order and nesting depth

| Item        | Content                                                                                                                                                                                                                                                                                                                             |
| ----------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | A seal runs `BEFORE` checks, then `AFTER` triggers that insert movements, which fire balance triggers, which fire their own checks (depth about 4 to 5). Several triggers on one event are written with **mutually exclusive `WHEN` clauses** so that order does not matter; the design must not depend on the order of the others. |
| Procedure   | (a) Two `AFTER INSERT` triggers on one table that write a marker each: read the order. (b) A chain nested 6 deep. (c) `PRAGMA recursive_triggers` value (the design needs it **off**). (d) Replay the whole prototype scenario list (D-14).                                                                                         |
| Pass        | The observed order is stable across runs, no depth limit below 6, recursion off.                                                                                                                                                                                                                                                    |
| If it fails | Merge the affected triggers into one body with explicit order, or move the dependent step into the seal trigger.                                                                                                                                                                                                                    |

### D-4 (U-D4) Applying migrations that contain triggers

| Item        | Content                                                                                                                                                                                                          |
| ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | About 100 triggers with `BEGIN ... END;` bodies containing `;` inside the body.                                                                                                                                  |
| Procedure   | Apply a migration file with representative triggers via the migrations tooling; compare `sqlite_master` before and after; export the database and import it into a second database; restore a Time Travel point. |
| Pass        | All triggers and indexes are present and identical after each step.                                                                                                                                              |
| If it fails | Split statements differently, or apply trigger DDL through a different supported path; record the working procedure in the implementation phase.                                                                 |

### D-5 (U-D5) Foreign keys, composite keys, and statement limits

| Item        | Content                                                                                                                                                                                                                                                                                                                                |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | Composite FKs `(cash_account_id, location_id)` and `(last_movement_id, location_id, item_id, bucket)`; FK enforcement inside a batch; the per-invocation query count and 100-bound-parameter limits.                                                                                                                                   |
| Procedure   | Violate each composite FK in a batch and confirm the whole batch rolls back. Check `PRAGMA foreign_keys` and `defer_foreign_keys` behaviour. Post a sale with 100 lines and a return with 100 lines and read the reported query count and rows written to see whether **trigger-fired statements** count against the invocation limit. |
| Pass        | FK violations roll back the batch; trigger-fired statements are either not counted or the totals stay within the limit for the largest planned document.                                                                                                                                                                               |
| If it fails | Replace a composite FK by a trigger check; cap lines per document; split large documents.                                                                                                                                                                                                                                              |

### D-6 (U-D6) `ON CONFLICT DO UPDATE` and triggers

| Item        | Content                                                                                                                                                                         |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | The movement trigger writes `stock_balances` with an upsert; `BEFORE INSERT` then `BEFORE UPDATE` triggers on `stock_balances` must both run (insert path, then conflict path). |
| Procedure   | Re-run prototype scenarios B1 to B6 (#2) and B1 to B6 (#3) on D1; add a case that makes the upsert hit its conflict path with a wrong value.                                    |
| Pass        | A forged balance is refused on both paths; a legitimate movement updates the balance.                                                                                           |
| If it fails | Replace the upsert by an explicit `UPDATE` followed by `INSERT ... WHERE changes() = 0`, inside one trigger.                                                                    |

### D-7 (U-D7, U-X1) Concurrency on real D1

| Item        | Content                                                                                                                                                                                                                                                                                                                                                                                                         |
| ----------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | The design relies on writes being serialised so that two postings never interleave inside their batches.                                                                                                                                                                                                                                                                                                        |
| Procedure   | A throwaway Worker bound to the test database; parallel requests (at least 20 concurrent callers, 150 rounds) running the equivalents of prototype #3 X1 to X5 (two payments for one invoice, one payment for two invoices, last unit sold twice, duplicate idempotency key, mixed workload) plus the mutation control (X1 with the `CHECK` removed must show a violation). Run once with read replication off. |
| Pass        | Exactly one writer wins in every race; the reconciliation queries all return 0 after the mixed run; the control detects the violation.                                                                                                                                                                                                                                                                          |
| If it fails | Redesign the affected rule so that the database refuses it by constraint alone; if D1 cannot give single-writer behaviour for a batch, stop and revisit the platform choice.                                                                                                                                                                                                                                    |

Note: reads that decide anything must run inside the batch. Advisory reads made before the batch (screens, FIFO
suggestions) may be stale or come from a replica; the design already treats them as advisory.

### D-8 (U-D8) Cost of recomputed sums at volume

| Item        | Content                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ----------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | `stock_balances` is recomputed as `SUM` of the ledger per key on every movement; counters are checked against sums per allocation; the credit-limit check sums all of a customer's invoices.                                                                                                                                                                                                                                                          |
| Procedure   | Seed synthetic data sized from the owner's answers (to be asked: movements per item per year, customers, invoices per customer; owner question Q-42 asks for the volume estimate). Include one hot item with at least 1,000,000 movements at one location and one customer with at least 10,000 invoices. Post a 1, 20 and 100 line sale, an allocation, a return, a void. Read `rows_read`, `rows_written` and duration from each result's metadata. |
| Pass        | Each posting completes within the owner-approved time (proposal: 1 second at the 95th percentile) and the daily row reads stay inside the plan limits for the planned volume.                                                                                                                                                                                                                                                                         |
| If it fails | Replace the full `SUM` by an incremental check that also verifies the previous balance row (keep the full reconciliation as a nightly class C query), or add periodic balance checkpoints; the trade-off (a replayed movement id passes an incremental check) must be re-examined.                                                                                                                                                                    |

### D-9 `INTEGER PRIMARY KEY AUTOINCREMENT` for `stock_movements.seq`

| Item        | Content                                                                                                                                                                                     |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Depends on  | "Latest movement of a key" is `MAX(seq)`. `seq` must increase with commit order and never be reused.                                                                                        |
| Procedure   | Insert in several batches, delete is blocked by trigger, so test a rolled-back batch (the gap is acceptable) and an export/import round trip: the sequence continues above the old maximum. |
| Pass        | `seq` is strictly increasing in commit order; gaps are harmless; import keeps `sqlite_sequence`.                                                                                            |
| If it fails | Use a Worker-issued ULID as the ordering key instead, which brings back the question of equal timestamps (see U-I6 in integrity-audit.md).                                                  |

### D-10 Pragmas

`PRAGMA foreign_keys`, `PRAGMA defer_foreign_keys`, `PRAGMA recursive_triggers`: which can be read or set on D1, and
their defaults. Pass: foreign keys on; recursive triggers off. If a pragma cannot be set, document the default.

### D-11 JSON1 typing

`json_extract` returns SQL integers, text, and `NULL` for JSON `1`, `"warn"` and `null`. The settings lookup in
the seal triggers must compare with an explicit `CAST(... AS TEXT)`: prototype #3 first compared the integer `0`
to the text `'0'` and the discount rule did not fire. Test the same constructs on D1, plus the 100 KB parameter
limit with the largest planned document.

### D-12 Dates

`date('now')` and the business date in `Asia/Karachi`: confirm D1's clock is UTC and decide which side computes
"today" for any date-based rule (the design currently lets only the Worker apply `backdate_days_allowed`).

### D-13 Random ids in triggers

`randomblob(13)` yields 26 hex characters; confirm it is available and unique over a large batch (for example
100,000 inserts). Pass: no duplicates and the length check `length(id) = 26` holds.

### D-14 Replay the whole prototype

Port the scenario lists of prototype #2 (50) and prototype #3 (240 single-writer, 6 concurrency) to a script that
runs against the target database and compare every outcome with the SQLite result. Pass: identical outcomes. Any
difference is a finding, and both sides must be explained before the design is called compatible.

### R-1 Rounding vectors on D1

Run every vector in [rounding-vectors.md](rounding-vectors.md) through the SQL expressions on D1 and through the
shared TypeScript function in the implementation phase. Pass: all agree with the expected column.

## 3. Items the design explicitly does not rely on

The design does not rely on interactive transactions, on `BEGIN`/`COMMIT` from the Worker, on read replicas for
any decision, on `RAISE` with an expression as the message, or on a particular trigger order between triggers of
the same event (apart from the cases listed under D-3).

## 4. Result log (to be filled in during the implementation phase)

| Item | Tier run | Date | Tooling / engine version | Outcome (PASS / FAIL / not run) | Notes |
| ---- | -------- | ---- | ------------------------ | ------------------------------- | ----- |
| D-1  | none     |      |                          | **not run**                     |       |
| D-2  | none     |      |                          | **not run**                     |       |
| D-3  | none     |      |                          | **not run**                     |       |
| D-4  | none     |      |                          | **not run**                     |       |
| D-5  | none     |      |                          | **not run**                     |       |
| D-6  | none     |      |                          | **not run**                     |       |
| D-7  | none     |      |                          | **not run**                     |       |
| D-8  | none     |      |                          | **not run**                     |       |
| D-9  | none     |      |                          | **not run**                     |       |
| D-10 | none     |      |                          | **not run**                     |       |
| D-11 | none     |      |                          | **not run**                     |       |
| D-12 | none     |      |                          | **not run**                     |       |
| D-13 | none     |      |                          | **not run**                     |       |
| D-14 | none     |      |                          | **not run**                     |       |
| R-1  | none     |      |                          | **not run**                     |       |
