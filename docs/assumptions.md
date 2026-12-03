# Assumptions
- Dev/test Postgres is PGlite (real Postgres in WASM) because the build machine has no Postgres server, Docker or Redis. SQL is plain Postgres; production uses managed Postgres with the same migrations. (ADR 0001)
- Auth starts with email+password (argon2id, 15 min JWT, rotating refresh tokens). Phone OTP needs an SMS provider: provider-blocked.
- Tenant isolation: server resolves membership per request; non-members get 404. Row-level security to be added in M1 follow-up.
- Free tools only. No AI features. Live payment, courier, SMS/WhatsApp, S3, hosting are provider-blocked until the owner supplies accounts.
- Flutter SDK is not installed on the build machine yet; seller app starts after backend M1-M3 unless install works.
