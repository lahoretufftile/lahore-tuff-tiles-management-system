# Controlled technical validation plan (planning)

> **SUPERSEDED on 24 December 2026. Kept for history only; not an active design.** The current draft is in the parent folder.

**PROPOSAL / PLANNING DOCUMENT — documentation only. Nothing in this file has been run.** No Cloudflare resource exists or is created by this document, no SQL migration or application code is written, and no design decision or table definition is changed. All 18 checklist items D-1 to D-17 and R-1 in [d1-validation-checklist.md](d1-validation-checklist.md) remain **"not run"**. This plan says **how** they would be run, in what order, with what evidence, and when to stop. The owner side is in [owner-decisions.md](../owner-decisions.md) (cross-reference in section 11).

> **Non-claim.** Reviewing documentation, and passing SQLite scratch tests, is **not** evidence that the database works on Cloudflare D1. Until the relevant D1 checks have **actually been run against a remote D1 database and recorded as PASS**, no document may say that this design works on, is compatible with, or has been validated on D1. This plan does not change that rule; it only makes the path to it explicit.

## 1. Evidence classes (SQLite is never D1)

| Class                  | Where it comes from                                                                                                                      | What it can support                                                                     | What it can **never** support                                                                   |
| ---------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| **E0 Paper**           | Documentation review, independent review of documents                                                                                    | The design is consistent and honestly described                                         | Any statement about how any database behaves                                                    |
| **E-S SQLite scratch** | Python `sqlite3` (3.53.1 so far) or any plain SQLite build, scratch scripts outside the repository (prototypes #1 to #6; V-1, V-2 below) | The SQL logic is self-consistent in SQLite                                              | D1 engine version, error shapes, trigger order, batch rollback on D1, limits, cost, concurrency |
| **E-L Local emulator** | `wrangler` local mode / local `workerd` build of D1 (tier T1)                                                                            | The same SQL parses and runs on Cloudflare's local build; cheap prefilter               | **Real D1** behaviour: limits, error text from the service, concurrency, billing, replicas      |
| **E-D Remote D1**      | A disposable remote D1 database (tier T2) and a throwaway Worker (tier T3), run with the owner's go-ahead                                | Real D1 behaviour for the item tested, **only for that item and only for what was run** | Items not run; production volume unless seeded (D-8); anything outside the tested workload      |

**Wording rules (binding on every document and message).**

| Situation                                                                 | Allowed wording                                                                              | Forbidden wording                                                         |
| ------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| Prototype passed in SQLite                                                | "demonstrated in SQLite (E-S); D1 unverified"                                                | "works", "verified", "compatible" without "in SQLite"                     |
| Check passed on the local emulator                                        | "passed on the local emulator (E-L); this is not D1 evidence"                                | "validated on D1"                                                         |
| Check D-n passed on remote D1 and the log row is filled in                | "check D-n PASSED on remote D1 on <date>, version <v>, run by <executor> (E-D)"              | generalising to other checks, other workloads or "the design works on D1" |
| Some D checks passed, some not run                                        | "k of 18 D1 checks passed; the rest are not run"                                             | "mostly validated"                                                        |
| All 18 D1 checks PASS, no open design-change request, reviewer signed off | "the design passed the D1 validation checklist on <date>" (still within the tested workload) | "guaranteed", "will always work"                                          |

A PASS in one evidence class **never** converts another class: a SQLite PASS leaves the D1 row "not run"; an E-L PASS leaves the E-D row "not run".

## 2. Roles

| Role         | Who                                                   | Does                                                                                                                                                                                               |
| ------------ | ----------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Owner**    | the business owner (the user)                         | approves this plan, each tier and each gate; creates or authorises every Cloudflare resource; supplies or enters credentials personally; decides go / no-go and design-change requests             |
| **Executor** | a Claude Code cloud session                           | writes and runs scratch scripts; runs T1, T2, T3 steps **only after** the owner's explicit go-ahead for that tier; records results; never handles passwords or tokens in chat or in the repository |
| **Reviewer** | the independent reviewer (separate from the Executor) | checks the evidence of a gate against its criteria and signs the log row; does not run the checks                                                                                                  |

A check is **PASS** only when the Executor recorded the evidence **and** the Reviewer signed the log row.

## 3. Tiers

The existing tiers T0 to T3 of the checklist (section 1 there) are kept; this plan defines T1 to T3 completely and adds two SQLite-scratch checks (V-1, V-2) to T0.

| Tier   | What it is                                                                                      | Prerequisite                                                                                                           | Resources created                                                         | Evidence class | Owner approval                                                                                                      | Cost                                                                                                                 | Ends with                                                              |
| ------ | ----------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- | -------------- | ------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| **T0** | Plain SQLite scratch (existing prototypes; new V-1 full 45-table schema, V-2 prototype #7)      | none beyond this plan                                                                                                  | none (scratch files outside the repository)                               | E-S            | go-ahead to start V-1 / V-2                                                                                         | none                                                                                                                 | recorded in test-registry.md, tagged E-S                               |
| **T1** | Local emulator: `wrangler d1 execute --local`, local `workerd`; no Cloudflare account use       | G1 passed (V-1 and V-2); a dev dependency in an implementation phase **or** a scratch directory outside the repository | none on Cloudflare; local files only                                      | E-L            | go-ahead to run T1; **any dependency added to the repository needs separate approval and is not part of this plan** | none                                                                                                                 | local result recorded; **not** counted as D1 PASS                      |
| **T2** | A **disposable remote D1 database** on the free plan, driven by scripted `wrangler d1` commands | G2 passed; owner's written go-ahead naming the database (prefix `ltt-validation-`), the commands and the deletion date | exactly one D1 database (more only if the owner names them); nothing else | E-D            | explicit, per run, naming resources                                                                                 | expected PKR 0 on the free plan if confirmed before the run (an estimate; Q-37 open; see "Expected validation cost") | database **deleted**, deletion confirmed by listing, log row filled in |
| **T3** | A **throwaway Worker** bound to the T2 database, called by parallel callers                     | the T2 foundation gate (G3) passed; owner's written go-ahead naming the Worker and the deletion date                   | one Worker (and its binding); nothing else; no route on any real domain   | E-D            | explicit, per run                                                                                                   | expected PKR 0 on the free plan if confirmed before the run (an estimate; Q-37 open)                                 | Worker and database **deleted**, deletion confirmed                    |

Common rules for T1 to T3:

1. **Synthetic data only.** No real customer, supplier, price, user or location data; test locations are `Test Location A`, `Test Location B`. Real location rows are created by the later bootstrap step, never by a validation script.
2. **No secrets in the repository, chat or logs.** The owner signs in or supplies credentials personally; tokens are never pasted into chat. Logs are scrubbed before they are attached.
3. **Validation scripts are scratch** (outside the repository) in this phase; where they will live in the implementation phase is **open** (Owner decision V-O1, section 10). Each run records the script's hash.
4. **Free plan only, confirmed before each run**; any unexpected charge, paid-plan requirement, quota warning or billing condition stops the run (abort procedure, section 7.3; see "Expected validation cost" below).
5. **Nothing is deployed** to any production domain; Worker routes are not created; no resource outlives its run beyond the agreed deletion date.
6. The time-box per tier is **to be set by the owner** (V-O2); a run that exceeds it stops.

### Expected validation cost

**Expected cost: PKR 0 if the applicable Cloudflare free plan and its limits are confirmed before the run.** This is an **estimate, not a guaranteed price**. **Q-37 remains OPEN** (free plan versus a paid plan); a run-specific confirmation does **not** resolve Q-37.

Before **each** validation run the Owner must confirm, and the Executor records in the run request:

1. the **current Cloudflare plan**;
2. the **applicable usage limits and quotas**;
3. the **current pricing and any potential charges**;
4. **approval to proceed** with the planned run.

Plan limits and prices must be **rechecked at run time**; figures written in this repository (including in migration-plan-and-risks.md and the checklist) are not a substitute. **Abort rule:** if an unexpected charge, paid-plan requirement, quota warning or unexpected billing condition appears, **stop the validation immediately**, do not continue with further resource-consuming operations, preserve the available evidence, report the issue and obtain **explicit owner approval before proceeding** (abort procedure, section 7.3).

## 4. Check catalogue

Every check that this plan covers, in the order the gates require. "Expected result" is the pass criterion; the full procedure and the "if it fails" text are in the checklist for D-n and in sections 5 and 6 of this file for V-n. **Result-log fields** are the common fields of section 8 plus the extra ones named in the last column.

| Check    | Tier       | Executor | Approver / Reviewer | Depends on                                        | Expected result (pass criterion)                                                                                                                                                                               | Evidence format                                                                                                                  | Extra log fields                                             |
| -------- | ---------- | -------- | ------------------- | ------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| **V-1**  | T0 (E-S)   | Claude   | Owner go / Reviewer | Schema answers for a binding run (section 5)      | Full 45-table scratch schema builds; FK mapping equals the 104-row catalogue; integrity checks clean; prototypes #2 to #6 replay identically; all reconciliation queries zero; mutation controls detected      | scratch DDL hash, run transcript, FK mapping table, counts, replay comparison table; summarised in test-registry.md (tagged E-S) | SQLite version, DDL hash, binding or exploratory             |
| **V-2**  | T0 (E-S)   | Claude   | Owner go / Reviewer | V-1 (or reduced schema, labelled)                 | Prototype #7 scenario list as specified in section 6: every scenario as expected, zero unexpected; AC-1 to AC-17 give the expected counts                                                                      | script hash, full captured output, result table (test-registry.md, tagged E-S)                                                   | scenario count, first-run failures classified                |
| **D-1**  | T1 then T2 | Claude   | Owner go / Reviewer | G2 (T1: G1)                                       | Every SQL feature in the checklist works; the SQLite version and D1 build string are recorded                                                                                                                  | `SELECT sqlite_version()` output; one statement per feature with its output                                                      | D1 version string, wrangler version                          |
| **D-15** | T1 then T2 | Claude   | Owner go / Reviewer | D-1                                               | After every failed batch (failure route x position) a full-table fingerprint equals the pre-batch fingerprint: no row, counter bump, status change, trigger-created row                                        | fingerprint files before / after per case, case matrix with outcomes                                                             | cases run, failure routes covered, fingerprint method        |
| **D-2**  | T1 then T2 | Claude   | Owner go / Reviewer | D-1                                               | The `RAISE(ABORT,'label')` text, `CHECK`, `UNIQUE`, `NOT NULL`, FK errors reach the Worker in a deterministic, parseable shape; `audit_log.entity_id NULL` insert is refused; `table_info` shows `notnull = 1` | raw error objects (message, cause) for each route, parser result                                                                 | error shape per route                                        |
| **D-3**  | T1 then T2 | Claude   | Owner go / Reviewer | D-1                                               | Trigger order stable across runs; no nesting limit below 6; `recursive_triggers` off                                                                                                                           | marker-table outputs for several runs, nesting depth result, pragma output                                                       | runs repeated, observed order                                |
| **D-5**  | T1 then T2 | Claude   | Owner go / Reviewer | D-1, D-2                                          | FK violations (incl. composite) roll back the batch; `foreign_keys` on; trigger-fired statements counted or within limits for the largest planned document                                                     | per-FK violation result, pragma output, reported query count and rows written for 100-line sale / return                         | limits observed, counts per document                         |
| **D-4**  | T1 then T2 | Claude   | Owner go / Reviewer | foundation gate                                   | All triggers and indexes are present and identical after apply, export / import, restore                                                                                                                       | `sqlite_master` diffs before / after each step                                                                                   | migration tooling version                                    |
| **D-6**  | T2         | Claude   | Owner go / Reviewer | foundation gate                                   | A forged balance is refused on both upsert paths; a legitimate movement updates the balance                                                                                                                    | scenario outputs B1-B6 (#2, #3) plus the conflict-path case                                                                      | -                                                            |
| **D-9**  | T2         | Claude   | Owner go / Reviewer | foundation gate                                   | `seq` strictly increases in commit order, gaps harmless, import keeps `sqlite_sequence`                                                                                                                        | insert / rollback / export-import transcript                                                                                     | -                                                            |
| **D-10** | T2         | Claude   | Owner go / Reviewer | D-1                                               | `foreign_keys` on; `recursive_triggers` off; other pragma defaults documented                                                                                                                                  | pragma outputs                                                                                                                   | -                                                            |
| **D-11** | T2         | Claude   | Owner go / Reviewer | D-1                                               | `json_extract` typing handled with explicit `CAST`; largest planned document fits the parameter limit                                                                                                          | typed-value table, size test output                                                                                              | largest document size                                        |
| **D-12** | T2         | Claude   | Owner go / Reviewer | D-1                                               | D1 clock is UTC; the side that computes "today" in `Asia/Karachi` is decided and tested                                                                                                                        | clock outputs at several times; decision note (owner: Q-29)                                                                      | -                                                            |
| **D-13** | T2         | Claude   | Owner go / Reviewer | D-1                                               | `randomblob(13)` gives 26 hex characters, no duplicates over 100,000 inserts, `length(id) = 26`                                                                                                                | duplicate count, length distribution                                                                                             | sample size                                                  |
| **D-14** | T2         | Claude   | Owner go / Reviewer | G3, G4; V-1 as the schema source                  | Every scenario list of prototypes #1 to #6 replays with outcomes identical to the SQLite result; reconciliation queries match; every difference explained as script or design                                  | per-prototype comparison table (scenario, SQLite outcome, D1 outcome), difference list with classification                       | counts per prototype (50, 240, 66, 92, 92, ...), differences |
| **D-8**  | T2         | Claude   | Owner go / Reviewer | G3, **Q-42 answered**                             | Each posting completes within the owner-approved time (proposal: 1 s at the 95th percentile) and daily row reads stay inside plan limits at the Q-42 volumes                                                   | timing percentiles, row-read counts, data volumes used                                                                           | volumes (Q-42), percentile method                            |
| **R-1**  | T2         | Claude   | Owner go / Reviewer | shared TypeScript money code (does not exist yet) | Every rounding vector agrees on D1 SQL and in the shared TypeScript function                                                                                                                                   | vector table with both results                                                                                                   | function version                                             |
| **D-7**  | T3         | Claude   | Owner go / Reviewer | G3, G4, G5                                        | Exactly one writer wins in every race; reconciliation queries zero after the mixed run; the control run detects a deliberate violation                                                                         | per-race outcome table, reconciliation output, control output                                                                    | caller count (>= 20), rounds (>= 150)                        |
| **D-16** | T3         | Claude   | Owner go / Reviewer | D-7                                               | Cases (a)-(d): exactly one document and one ledger set after cut connections, timeouts, parallel duplicates; (e) new key gives two documents as documented                                                     | per-case row counts before / after, replay responses                                                                             | injection method per case                                    |
| **D-17** | T2         | Claude   | Owner go / Reviewer | G3                                                | Triggers, indexes and counters intact after export / import and restore; reconciliation zero; largest document posts within limits                                                                             | before / after `sqlite_master`, reconciliation output, headroom figures, restore-window note                                     | restore point, data-loss window                              |

## 5. V-1: full 45-table scratch SQLite validation

**Purpose.** Prototypes #1 to #6 each model only the tables they need. The 45-table design (104 foreign keys, about 100 triggers, all indexes) has **never been executed as one schema**. V-1 builds it once, in plain SQLite, before any D1 resource is considered, so that cross-table problems (trigger chains, composite foreign keys, name clashes, an FK that does not match the catalogue) surface cheaply. It is **E-S evidence only**.

**What V-1 is, and is not.**

- It is a **scratch DDL script authored from tables.md**, kept **outside the repository** and **not** a migration. It is not reusable as `migrations/*.sql` without a separate, reviewed decision in the migration phase. Writing it is not part of this commit.
- A **binding** run needs the 19 Schema-labelled owner questions answered (owner-decisions.md), because a changed answer may alter tables. A run before that is **exploratory**: allowed, labelled as such, and re-run once answers are in.

**Steps and expected results.**

| Step | Action                                                                                                                                 | Expected result                                                                                                                        |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| 1    | Create all 45 tables, indexes and triggers in the order of the proposed migrations 0001-0010 (seed 0011 with synthetic reference data) | no error; 45 user tables; counts of indexes and triggers recorded (checklist says "about 100 triggers"; the real number is recorded)   |
| 2    | `PRAGMA foreign_key_list` for every table; map each row to the 104-row catalogue (tables.md section 12)                                | one-to-one mapping, no catalogue row missing and no extra FK; the mapping table is part of the evidence                                |
| 3    | `PRAGMA integrity_check`, `PRAGMA foreign_key_check` after seeding, `PRAGMA foreign_keys` on                                           | `ok`; no rows; on                                                                                                                      |
| 4    | Seed synthetic reference data (units, permissions, roles, two test locations, one cash account each, a few items)                      | seed passes all constraints                                                                                                            |
| 5    | Replay the scenario lists of prototypes #2, #3, #4, #5, #6 (adapted to the full schema) with `BEGIN IMMEDIATE ... COMMIT/ROLLBACK`     | every scenario as expected (50, 240, 66, 92, 92 and the variants 94, 92); every difference from the reduced-schema result is explained |
| 6    | Run the 22 reconciliation queries, transfer reconciliation R1-R12 and (when written) AC-1 to AC-17 after the replay                    | zero violating rows on the clean run                                                                                                   |
| 7    | Mutation controls: inject known corruptions (as in prototypes #3 and #5) and confirm each is detected                                  | each injected corruption detected by the intended query                                                                                |
| 8    | Run the five ER diagram relationship counts against the mapping (104 in diagram 1)                                                     | equal                                                                                                                                  |

**Output.** A section in test-registry.md (tagged **E-S**) with: SQLite version, DDL hash, counts, mapping table, replay comparison, honest first-run failures classified as test-script error or design defect (as in earlier prototypes). A design defect found is a **design-change request** (section 7); it is never patched silently.

**V-1 does not** establish anything about D1, does not replace D-1 to D-17, and does not turn any D1 row to PASS.

## 6. V-2: prototype #7 (follow-up item S-3), before migration 0001

**Purpose.** Prototype #6 demonstrated the read-back audit pattern for **transfers only**. S-3 (migration-plan-and-risks.md section 6) schedules the same investigation for every other operation **before migration 0001 is written**. V-2 is that prototype. E-S evidence only.

**Scope (workflows.md section 8 registry rows, using the mandatory template of workflows.md section 1).**

| Operation group                                                                                                                     | Registry rows           | Scenarios to run (each one a batch)                                                                                                                                                                                                                                                                                                                                             |
| ----------------------------------------------------------------------------------------------------------------------------------- | ----------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Seal sale, purchase, sale return, adjustment (incl. opening stock), production                                                      | 1, 2, 7, 9, 12, 14      | correct batch commits; seal of a **missing** document aborts the whole batch via the read-back; audit statement omitted commits and the matching AC query returns 1; guarded form `... AND status = ?` (forbidden) commits a false audit row and AC-15 reports it; repeated seal aborts (`bad_state`)                                                                           |
| Void sale, customer payment, sale return, purchase, supplier payment, production, expense                                           | 5, 6, 8, 10, 11, 13, 16 | same set; void with active allocations refused; void of a missing id aborts via the read-back                                                                                                                                                                                                                                                                                   |
| Allocation reversal, one and several allocations in one batch (workflows.md section 1, "Several allocations reversed in one batch") | 4, 5, 6, 8, 10, 11      | one `.reverse` audit row per reversed allocation with its `entity_id` read back from that allocation; one allocation missing or unchanged aborts the **whole** batch (reversals, void, everything); one audit row for several allocations, or a parent read-back, is **detected** (AC-11, AC-16) but not prevented; void still refused by trigger while an allocation is active |
| Expense, cash opening / manual adjustment                                                                                           | 16, 17                  | same set where an existing row changes                                                                                                                                                                                                                                                                                                                                          |
| Master-data edit                                                                                                                    | 18                      | AC-13 timestamp query behaviour (limits recorded)                                                                                                                                                                                                                                                                                                                               |
| Audit-completeness queries                                                                                                          | -                       | AC-1 to AC-17 each run on a clean database (expect 0) and on a mutated one (expect the injected count); orphan and duplicate forms                                                                                                                                                                                                                                              |
| `audit_log.entity_id` coupling                                                                                                      | -                       | a variant with `entity_id` nullable proves the safeguard is lost (control), then restored; the `table_info` check detects the change                                                                                                                                                                                                                                            |

**Expected result.** Every scenario as expected, zero unexpected; AC queries return the expected counts; limits that remain (omission undetectable by the database) are recorded exactly as they appear, not as passes. Where the first run has failures they are reported honestly and classified (test-script error versus design defect).

**Evidence.** Script hash, full captured output, a results section in test-registry.md (tagged E-S), the list of scenario ids, and an updated "what remains undemonstrated" paragraph. Done when the S-3 "done when" in migration-plan-and-risks.md is met.

**Gate.** V-2 PASS (reviewer-signed) is required before migration 0001 is written; it is also part of gate G1, so it is required before T1 and T2.

## 7. Gates, go / no-go, abort and failure handling

### 7.1 Gates

| Gate   | Name                            | Passes when                                                                                                                                                                                                                                                                                                                                                | If not passed                                                                         |
| ------ | ------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------- |
| **G0** | Plan accepted                   | the owner approved this plan; owner-decisions.md exists; the Schema-labelled owner questions are answered (needed for binding V-1)                                                                                                                                                                                                                         | exploratory V-1 / V-2 only; nothing is called validated                               |
| **G1** | SQLite gate                     | V-1 (binding) and V-2 PASS, reviewer-signed, E-S recorded; every design-change request from them closed                                                                                                                                                                                                                                                    | stop; no T1, T2 or T3                                                                 |
| **G2** | Local emulator gate             | foundation checks D-1, D-15, D-2, D-3, D-5 run on T1 (E-L); no unexplained failure; owner's go-ahead for T2 given in writing                                                                                                                                                                                                                               | stop before any remote resource; fix design or script; repeat                         |
| **G3** | **Foundation gate (remote D1)** | D-1, D-15, D-2, D-3, D-5 PASS on T2 (E-D), **in this order**, each reviewer-signed                                                                                                                                                                                                                                                                         | **no-go**: abort procedure; no other D1 result counts; design-change request          |
| **G4** | Platform behaviours             | D-4, D-6, D-9, D-10, D-11, D-12, D-13 PASS on T2                                                                                                                                                                                                                                                                                                           | no-go for D-14 onwards; design-change request                                         |
| **G5** | Replay and cost                 | D-14 (replay of prototypes #1 to #6, reconciliation identical), D-8 (needs Q-42 answered), R-1 (needs the shared TypeScript money code; may be run later, recorded as deferred, but then G7 cannot pass)                                                                                                                                                   | no-go for T3; design-change request                                                   |
| **G6** | Concurrency, retry, restore     | D-7 and D-16 PASS on T3; D-17 PASS on T2                                                                                                                                                                                                                                                                                                                   | no-go for implementation; design-change request                                       |
| **G7** | Validation complete             | **all 18 D1 rows (D-1 to D-17 and R-1) PASS** in the log, no open design-change request, independent review done, owner approves. If R-1 is deferred (V-O3), G7 is **not passed**: the status reads "17 of 18 passed, R-1 deferred, not validated" and the "passed the D1 validation checklist" wording is not allowed until R-1 has been run and recorded | the design is **not** called validated on D1; migration implementation does not start |

**Why this order.** D-1 shows the engine and the batch feature; **D-15** is the check that decides whether the whole atomicity design stands (a failing statement rolls back everything, including triggers and the read-back audit abort); **D-2** shows how errors reach the Worker (labels, constraint names, `NOT NULL` on `audit_log.entity_id`); **D-3** shows trigger order and nesting for the seal, movement, balance and counter chains; **D-5** shows foreign keys (composite ones included) and statement limits. If any of these fails, later results are not meaningful and no remote resource beyond the first database is justified.

### 7.2 Go / no-go for each run

Before every T1, T2 or T3 run the Executor posts a one-page **run request** (checks to run, tier, resources and names, commands, data, time-box, deletion date, and the four cost confirmations of "Expected validation cost": current plan, applicable limits and quotas, current pricing and potential charges, approval to proceed; expected cost PKR 0 only if the free plan and limits were confirmed, an estimate not a guarantee). The Owner answers **go** or **no-go** explicitly; silence is no-go. After the run the Executor posts the result and the Reviewer signs. A **go** for one run never covers another run.

### 7.3 Abort procedure

Stop immediately when any of these happens: a result contradicts the design on a foundation check; any unexpected charge, paid-plan requirement, quota or limit warning or unexpected billing condition appears; non-synthetic data or a secret appears in an output or a log; a resource not named in the run request is about to be created; a run exceeds its time-box (V-O2); a result cannot be explained after two attempts; the Owner says stop.

1. **Stop** all scripts and Worker traffic immediately and do not continue with further resource-consuming operations; do not retry in a hurry and do not "just try one more thing". (Deleting what the run created, step 4, is cleanup, not a further resource-consuming operation, and still needs the owner's confirmation.)
2. **Preserve** the evidence already produced (raw output, hashes); scrub secrets from copies.
3. **Record** an abort entry in the result log (check, tier, trigger, time, what was running).
4. **Delete** every resource created for the run (database, Worker), in the owner's presence or with the owner's explicit confirmation, and **confirm deletion by listing**; the owner revokes any temporary token.
5. **Classify**: test-script error, environment issue, or design defect.
6. **Report** to the Owner in one message; **no further run, and no further operation on any resource, until the Owner gives explicit approval** (for a charge, paid-plan requirement, quota warning or billing condition the report names it and the owner's approval is recorded before anything resumes). A design defect becomes a design-change request (7.4).

### 7.4 Failure handling: a failed check is a design-change request

A **FAIL** row stays FAIL in the log until a new run records PASS; it is never overwritten, hidden or reworded. Scripts that were wrong are fixed and the check **re-run as a new run** (the old run stays in the log, marked "script error").

Design-change request (DCR-n):

| Field                    | Content                                                                                                                       |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------- |
| Check and run            | check id, tier, date, run id                                                                                                  |
| Expected versus observed | the pass criterion and the raw observed output                                                                                |
| Classification           | script error / environment / **design defect**                                                                                |
| Claims affected          | list from tables.md, workflows.md, integrity-audit.md that rested on the failed behaviour (all revert to "unverified")        |
| Options                  | the checklist's "if it fails" remedy and any alternative, each with trade-offs                                                |
| Owner decision           | chosen option, date, message reference (an **owner decision**; Claude does not choose)                                        |
| Follow-up                | documentation commit; re-run of V-1 and of every affected D check; re-verification of the 104-row catalogue and five diagrams |
| Status                   | open / closed (closed only after the re-run PASS)                                                                             |

Rules: no workaround is adopted without a DCR; a design change invalidates V-1, V-2 and any D result that depended on the changed part; "known failure, accepted" is allowed only as an explicit owner decision recorded in the DCR with the risk named.

## 8. Result-log requirements

The D-n and R-1 results go in the table at the end of [d1-validation-checklist.md](d1-validation-checklist.md) (columns Item, Tier run, Date, Tooling / engine version, Outcome, Notes); V-1 and V-2 go in test-registry.md. This plan requires **every** log row, in either place, to carry at least:

| Field                    | Requirement                                                                               |
| ------------------------ | ----------------------------------------------------------------------------------------- |
| Check id and run id      | e.g. `D-15 run 2`                                                                         |
| Evidence class           | E-S, E-L or E-D (never blank, never mixed)                                                |
| Tier                     | T0, T1, T2 or T3                                                                          |
| Date and time            | `Asia/Karachi` and UTC                                                                    |
| Executor, Reviewer       | named; Reviewer signature required for PASS                                               |
| Tooling versions         | SQLite version, `wrangler`, `workerd`, Node, D1 version string as reported                |
| Environment              | database / Worker name (identifiers redacted as needed), plan (free), region if shown     |
| Script                   | path (outside repository) and content hash; for D-14 the prototype and its scenario count |
| Data                     | seed description (synthetic), volumes used (D-8: Q-42 values)                             |
| Outcome                  | `PASS`, `FAIL`, `BLOCKED`, `ABORTED` or `NOT RUN`; nothing else                           |
| Observed versus expected | for FAIL and ABORTED: raw output attached                                                 |
| Classification           | for FAIL: script error / environment / design defect                                      |
| DCR reference            | for every design defect                                                                   |
| Cleanup                  | for T2 and T3: resources deleted (listing attached)                                       |

## 9. Gaps in checklist coverage (not yet covered by any check)

| Gap                                                                                                   | Related risk or question | Note                                                                                                            |
| ----------------------------------------------------------------------------------------------------- | ------------------------ | --------------------------------------------------------------------------------------------------------------- |
| Password-hashing CPU within the free-plan Worker budget                                               | K-9, Q-33, Q-37          | not a database check; needs its own run request; proposed as a later plan item, not added to the checklist here |
| Location filters and permissions (no row-level security)                                              | K-1                      | Worker tests in the implementation phase; no database backstop                                                  |
| Behaviour of D1 read replicas for reads that decide something                                         | K-2                      | design says such reads run inside the batch; no check confirms replica routing                                  |
| Worker CPU / time limit mid-batch                                                                     | D-16                     | covered only by D-16 case (b)                                                                                   |
| Adapting Python `sqlite3` scenario lists to D1 (TypeScript or `wrangler`) can itself introduce errors | D-14                     | every difference is classified (script error versus design defect) before it counts                             |
| Time-boxes, cost ceiling confirmation, where validation scripts live in the implementation phase      | V-O1, V-O2, V-O3         | owner decisions, section 10                                                                                     |

## 10. Open items and risks

**Unresolved owner decisions that gate validation** (full register in [owner-decisions.md](../owner-decisions.md)): all 48 owner questions are open; Schema-labelled questions (19) gate a binding V-1; **Q-42** gates D-8; **Q-47** and **Q-48** are new unanswered decisions affecting transfer rules replayed in D-14; **ND-1** (Q-15 + Q-40, negative stock) gates the stock `CHECK` that D-2 and D-14 exercise.

**Validation-specific owner decisions (new, unanswered, proposals only):**

| Id   | Decision                                                                                                                                | Proposed default (proposal)                                     | Status |
| ---- | --------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------- | ------ |
| V-O1 | Where validation scripts live in the implementation phase (repository folder or outside)                                                | a clearly separated folder, owner decides at that time          | open   |
| V-O2 | Time-box per tier and per run                                                                                                           | none proposed; the owner sets it                                | open   |
| V-O3 | Whether R-1 may be run later than the other checks (the shared TypeScript money code does not exist yet); a deferral never lets G7 pass | yes, as a recorded deferral; G7 stays unpassed until R-1 passes | open   |

**Technical risks to carry (concise).**

1. D1 may differ from SQLite in batch rollback, error shape, trigger order or limits: **unverified until G3**.
2. The 45-table schema has never run as one schema; cross-table trigger chains are untested (V-1).
3. The read-back audit pattern is demonstrated for transfers only; omission is undetectable by the database (K-23; V-2, AC-1 to AC-17 not run).
4. `audit_log.entity_id NOT NULL` is load-bearing; a schema change that loosens it would silently remove the safeguard (S-5 tests not written).
5. Full-ledger `SUM` per write has never been measured (D-8, Q-42).
6. Concurrency evidence is one SQLite file lock; real D1 concurrency and retry behaviour are untested (D-7, D-16).
7. Free-plan limits (50 queries per invocation, 100 bound parameters, CPU, daily writes) may constrain posting large documents (D-5, K-8).
8. Backup, restore and Time Travel behaviour with triggers is untested (D-4, D-17, K-15).
9. The Worker, the shared TypeScript money code and the batch-shape tests do not exist.
10. Validation itself can mislead: scripts adapted to D1 may differ for script reasons; every difference is classified before it counts.

## 11. Cross-reference to the owner decisions

| Check          | Owner questions and decisions that interact with it                                                           |
| -------------- | ------------------------------------------------------------------------------------------------------------- |
| V-1            | the 19 Schema-labelled questions (a changed answer may change a table), Q-1 to Q-4 (synthetic locations only) |
| V-2            | Q-43, Q-46, Q-28 (void rules), Q-44, Q-7                                                                      |
| D-1, D-10      | none directly                                                                                                 |
| D-2            | ND-1 (Q-15 + Q-40: `insufficient_stock` label), Q-41 (bounds `CHECK` names)                                   |
| D-3            | none directly                                                                                                 |
| D-4, D-17      | Q-36 (retention, backup, export), Q-37                                                                        |
| D-5, D-8       | Q-37 (free-plan limits), **Q-42 (volumes, D-8)**                                                              |
| D-6, D-9, D-14 | Q-14, ND-1, Q-16, Q-17, **Q-47**, **Q-48** (transfer rules replayed), Q-38                                    |
| D-7, D-16      | Q-35 (online-only, retries), Q-27 (gap-free numbering)                                                        |
| D-11, R-1      | Q-14 (units), Q-41 (bounds)                                                                                   |
| D-12           | Q-29 (back-dating)                                                                                            |
| D-13           | Q-38 (random ids for trigger-created rows)                                                                    |
| D-15           | Q-27 (rollback of the number bump), ND-1                                                                      |

Section 6 of [owner-decisions.md](../owner-decisions.md) gives the same cross-reference from the question side.

## 12. What this plan changes and does not change

It adds two planning documents. It does **not** change any table, foreign key, trigger, constraint, workflow, owner question, prototype result or checklist item; it writes no SQL migration or application code; it creates no Cloudflare resource; it does not merge PR #2 or start Phase 2. Every D1 item is still "not run".
