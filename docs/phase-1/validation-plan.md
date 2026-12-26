# Validation plan

**For the design approved 26 December 2026. Nothing has been run.** The detailed plan for the previous design is in
[superseded/validation-plan.md](superseded/validation-plan.md); its evidence classes (SQLite is never D1) still apply.

1. **Gates first, on a local D1 emulator** (needs the owner's approval to run test code): batch rollback, trigger
   abort behaviour, foreign keys, sealed posting, consecutive numbering.
2. **Build the whole schema once as a throwaway** to find ordering and reference problems.
3. **Scenario tests** for each workflow in [workflows.md](workflows.md), including every refusal.
4. **Reconciliation**: balances equal ledgers, dues equal invoices less allocations, numbering has no gaps.
5. **Restore test** and a free-plan limit check before go-live.

A local emulator is evidence, not proof of the hosted service. Hosted checks need a Cloudflare resource, which
is not approved.
