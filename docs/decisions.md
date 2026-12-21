# Decisions

| #   | Decision                     | Detail                                                                                                                                                         |
| --- | ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Supabase excluded            | No Supabase packages, config, docs or environment variables anywhere in this project.                                                                          |
| 2   | Cloud-first development      | No local tools are required. Development, testing and builds run in Claude Code cloud sessions with GitHub.                                                    |
| 3   | Architecture "Option C"      | React/TS/Tailwind on Cloudflare Pages, Hono Worker on Cloudflare Workers, Cloudflare D1 later. One Factory and one Outlet initially, locations stored as data. |
| 4   | Pull request before merge    | Work happens on a branch and is merged to `main` only after the owner reviews and approves the pull request.                                                   |
| 5   | No deploy in Phase 0         | No Cloudflare resources are created, no wrangler login or deploy, no D1 database or R2 bucket. CI has no deploy step.                                          |
| 6   | Free services only (for now) | No paid services. Free tiers are used where practical.                                                                                                         |
| 7   | No secrets in the repository | Only placeholders in `.env.example` and `wrangler.toml`.                                                                                                       |
