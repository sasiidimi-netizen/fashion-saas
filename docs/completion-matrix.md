# Completion matrix (status: implemented / tested / provider-blocked / not implemented)
| Spec | Item | Status |
|---|---|---|
| 2 | Auth email+password, refresh rotation | implemented, tested |
| 2 | Phone OTP | provider-blocked (SMS) |
| 2.2/9.6 | Store creation, membership, tenant isolation (app level) | implemented, tested |
| 9.6 | Postgres RLS | not implemented |
| 10 | Audit log (store create, register) | implemented, tested (partial coverage) |
| 5.5-5.7 | Products, variants, categories CRUD (API), optimistic edit concurrency | implemented, tested |
| 5.7/8.2 | Stock ledger, atomic adjust, no negative stock, concurrency test | implemented, tested |
| 5.5 | Media upload, CSV import, collections, bulk edit | not implemented |
| 5.17 | Staff invites / role enforcement tests | not implemented (role check coded, untested) |
| 6.x | Storefront | not implemented |
| 8.3-8.4 | Server price quote, stock reservation, idempotent guest checkout, per-store order numbers | implemented, tested (incl. 10-concurrent oversell test on PGlite) |
| 8.6 | COD orders, COD fee, paid on delivery | implemented, tested |
| 8.3 | Order state machine, stock consumed at ship, released at cancel | implemented, tested |
| 8.5 | Online payments, webhook verification, refunds | not implemented (live: provider-blocked) |
| 6.x | Public read API (published stores) | implemented, tested; SSR storefront pages not implemented |
| 5.10 | Shipping flat fee + courier | flat fee implemented; courier provider-blocked |
| 8.2 | Reservation expiry job | not implemented (only matters for online pay) |
| 6.4 | Coupons, cart persistence | not implemented |
| 11.1 | Razorpay adapter | not implemented (live: provider-blocked) |
| 5.x | Flutter seller app | not implemented |
| 7.x | Platform admin | not implemented |
| 12 | CI | not implemented |
Everything else in sections 5-13: not implemented.
