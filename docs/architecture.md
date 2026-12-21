# Architecture

Status: Phase 0 (foundation). Nothing is deployed and no Cloudflare resources exist yet.

## Stack ("Option C")

| Layer    | Choice                                             | Notes                                |
| -------- | -------------------------------------------------- | ------------------------------------ |
| Frontend | React + TypeScript (strict) + Tailwind CSS + Vite  | Intended for Cloudflare Pages        |
| Backend  | Cloudflare Worker in TypeScript, Hono router       | Intended for Cloudflare Workers      |
| Database | Cloudflare D1 (SQLite)                             | Phase 1. Not created yet.            |
| Shared   | `packages/shared` (TypeScript types and constants) | Used by both the web app and the API |

Supabase is not part of this project (see `decisions.md`).

## Repository layout

```
apps/web          React shell; calls /api/health
apps/api          Worker; GET /api/health
packages/shared   Shared types: locations, users, permission keys, health response
migrations/       Numbered SQL migrations — arrive in Phase 1
docs/             These documents
```

## Core rules

1. **Locations are data, never hardcoded.** The initial setup is one Factory and one Outlet, but
   nothing in code may assume exactly two locations. Location types: `factory`, `outlet`, `office`,
   `warehouse`.
2. **Users.** Admin and Operator initially. Admin has access scope `all_locations`. Operators are
   restricted to their assigned locations, with configurable permissions.
3. **Shared across locations:** customers, suppliers, products and raw materials.
4. **Separate per location (`location_id`):** stock, cash, sales, purchases, production, expenses and
   cash transactions.
5. Posted records are never deleted; they are voided or reversed with a reason and audit trail.

## How the pieces communicate

```
Browser (React app, Cloudflare Pages)
   │  fetch("/api/...")  — JSON over HTTPS
   ▼
Cloudflare Worker (Hono routes, TypeScript)
   │  D1 binding (SQL) — Phase 1
   ▼
Cloudflare D1 database
```

- The web app calls the API with relative `/api/...` URLs. In local/cloud development the Vite dev
  server proxies `/api` to the Worker (`wrangler dev`, port 8787). `VITE_API_BASE_URL` can override
  the base if the API is served from a different origin.
- The Worker is the only component that talks to D1. The browser never talks to the database.
- Request and response shapes live in `packages/shared` so both sides stay in sync.
- Authorization (Phase 1+): every API route checks the user's role, permission keys, and — for
  location-scoped data — whether the user may act on the given `location_id`.

## Future deployment plan (described only — NOT configured)

1. Connect the GitHub repository to Cloudflare so pushes to `main` build and deploy automatically:
   Cloudflare Pages for `apps/web` (build `npm run build`, output `apps/web/dist`) and a Worker for
   `apps/api`.
2. Pull requests get preview builds; only merged changes reach production.
3. Create the D1 database, then replace the placeholders in `apps/api/wrangler.toml` with real
   binding values. Apply the numbered SQL migrations in `migrations/`.
4. Secrets are stored in the Cloudflare dashboard (and `.dev.vars` locally, which is git-ignored),
   never in the repository.

None of the steps above happen in Phase 0. The CI workflow runs checks only and has no deploy step.
