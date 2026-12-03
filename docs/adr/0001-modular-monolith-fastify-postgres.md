# ADR 0001: Fastify modular monolith on Postgres
Decision: TypeScript + Fastify, one process, plain SQL migrations, PGlite for local/CI, Postgres in production. Providers (payment, courier, messaging, storage) sit behind adapter interfaces.
Why: spec section 9 prefers a modular monolith; machine has 1 CPU/1 GB, no Postgres server.
Consequence: PGlite is single-connection; concurrency/race tests must also run against real Postgres before release (staging, provider-blocked on hosting).
