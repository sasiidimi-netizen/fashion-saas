# Tenant isolation and why Postgres RLS is not enabled (spec 9.6)

## How isolation works
- The storefront tenant is resolved from the store slug on the server; the slug only ever selects published stores.
- Every `/v1/stores/:storeId/*` route passes a central preHandler that verifies the caller's JWT and loads their membership row for that store. No membership: 404 (never 403, so other tenants' existence is not leaked). Role is attached server-side; a client-sent store_id or role is never trusted.
- Every tenant query is scoped by store_id. Financial/order tables carry store_id columns with foreign keys; order lines freeze title, price, SKU, variant and tax snapshots.
- Platform-admin endpoints check `users.is_platform_admin` separately and write to the audit log. Seller tokens get 403 there.
- Public order confirmation/tracking uses the unguessable UUID order id, never the sequential order number.

## Cross-tenant tests
`test/tenant_isolation.test.ts` walks every major resource (products, orders, customers, coupons, branding, settings, billing, staff, reports, returns, help, export, audit, integrations, domains, notifications) with a valid non-member token and requires 404 on reads and writes, plus a cross-id probe through a second store. Resource-level suites (catalog, orders, customers, notifications, foundation) add their own isolation cases.

## RLS decision
Spec asks for row-level security "where practical". This service connects through a single pooled Postgres role on Neon's free tier; RLS would need per-request `SET app.store_id` session state on pooled connections, which is brittle (a leaked session variable across checkouts becomes its own isolation bug) and duplicates what the central membership hook already enforces and tests. Defence in depth here is: one enforced choke point (preHandler), server-derived role, scoped queries, audit log, and the cross-tenant test suite that fails CI on any unscoped route. If the deployment later moves to per-tenant roles or direct database access, revisit RLS then.
