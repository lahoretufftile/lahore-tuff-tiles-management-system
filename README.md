# Lahore Tuff Tiles Management System

Cloud-based management system for Lahore Tuff Tiles. **Status: Phase 0 — foundation only.** There
are no business features, no database and no deployment yet.

## Structure

| Path              | Purpose                                                              |
| ----------------- | -------------------------------------------------------------------- |
| `apps/web`        | React + TypeScript + Tailwind frontend (Vite), for Cloudflare Pages  |
| `apps/api`        | Cloudflare Worker (Hono) — `GET /api/health`                         |
| `packages/shared` | Shared TypeScript types and permission keys                          |
| `migrations/`     | Numbered SQL migrations (arrive in Phase 1)                          |
| `docs/`           | Architecture, database draft, permissions, decisions, open questions |

## Commands

```bash
npm install          # install all workspaces
npm run lint         # ESLint
npm run format:check # Prettier check (npm run format to fix)
npm run typecheck    # TypeScript, all workspaces
npm run test         # Vitest, all workspaces
npm run build        # production build of apps/web
npm run check        # all of the above
```

Dev servers: `npm run dev --workspace @ltt/api` (Worker, port 8787) and
`npm run dev --workspace @ltt/web` (Vite, proxies `/api` to the Worker).

## Rules

No Supabase. No secrets in the repository (use `.env.example` placeholders). Nothing is deployed
from CI. See [`docs/`](docs/) for the architecture and decisions.
