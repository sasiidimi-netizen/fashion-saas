<!-- hosting: Render free (Singapore) + Neon free Postgres; see docs/hosting.md -->
# Fashion commerce SaaS
backend/ (Fastify + Postgres, tests: `cd backend && npm test`), seller_app/ (Flutter), docs/ (spec copy, ADRs, completion matrix, toolchain).
Deploy: render.yaml (Render free web service) + Neon Postgres (set DATABASE_URL). Secrets only via env vars.
