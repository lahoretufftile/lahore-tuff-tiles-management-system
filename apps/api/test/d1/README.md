# Local D1 tests

Run from the repository root: `npm run test:db`.

These tests use Wrangler's **local** D1 emulator in a temporary folder. They need no
Cloudflare account, create no hosted database and deploy nothing. The database id in
`wrangler.toml` is a placeholder.

`probe-migrations/` holds small throwaway `p_` tables for the Stage A go/no-go checks.
They are **not** the application schema.

`schema.test.ts` and `scenarios.test.ts` apply migrations 0001 to 0008 only (tables without triggers).
`rules.test.ts` applies all migrations and tests the triggers; `world.ts` builds its data and `approved.ts` holds
the X-126 to X-128 tests it runs. Its last test fails if any refusal code in the migrations was never raised.

A local pass does not prove hosted D1 behaviour. In particular the emulator accepted
60 statements in one batch, while the hosted free plan allows 50 queries per Worker
invocation.

D1 receives a bound JavaScript number as SQL `REAL`. Use `CAST(? AS INTEGER)`, or
calculate from an `INTEGER` column, before any money or quantity arithmetic.

`@cloudflare/vitest-pool-workers` is not used: version 0.23.0 requires Vitest ^4.1 and
this project stays on Vitest 5.
