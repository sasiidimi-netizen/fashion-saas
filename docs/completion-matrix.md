# Completion matrix

Status legend: **done** = implemented and covered by automated tests · **partial** = implemented with named gaps · **provider-blocked** = needs a paid/live provider or the owner's own account input · **decision** = documented choice.

| Spec | Item | Status |
|---|---|---|
| 2.1 | Roles: owner, manager, staff, platform admin | done |
| 2.2 | Email+password auth, refresh rotation, session restore | done |
| 2.2 | Phone OTP sign-in | provider-blocked (SMS) |
| 2.2/9.6 | Store membership resolved server-side; 404 on non-member | done |
| 3.1-3.3 | Seller app nav, admin console nav, storefront nav | done |
| 4.x | Design system: palette, typography, spacing, components, anti-patterns | done (Flutter theme + storefront CSS; goldens) |
| 5.1 | Splash, session restore, authentication screens | done (OTP provider-blocked) |
| 5.2 | Home/business overview: today stats, custom range, top products | done |
| 5.3 | Orders list: statuses, filters, search, returns chip | done |
| 5.4 | Order detail: state machine, refunds, timeline, customer info | done |
| 5.5 | Catalogue: editor all fields, images, search, filters, sort, bulk actions with preview, CSV import with validation preview + all-or-nothing apply | done |
| 5.6 | Variant manager: edit, bulk, per-variant price/stock | done |
| 5.7 | Inventory: stock ledger, atomic adjust, history, CSV export | done |
| 5.8 | Categories + collections: CRUD, schedule windows, public pages | done |
| 5.9 | Store editor: branding, announcement, share sheets + QR, OG images, homepage section reorder, About text, paused-store page, favicon | done |
| 5.9 | Custom domains: row model + pending-verification flow | provider-blocked (live DNS verification) |
| 5.10 | Shipping: flat fee, COD fee, seller PIN serviceability list | done |
| 5.10 | Courier booking/labels/rates | provider-blocked (adapter pattern) |
| 5.11 | Payments: adapter in test mode, UPI intent via test gateway | partial: live Razorpay awaits owner's KYC/keys |
| 5.12 | Returns/exchanges: customer request page, seller approve/reject, restock | done (reverse pickup provider-blocked) |
| 5.13 | Discounts: percent/fixed/free-shipping, dates, caps, product/category/collection restrictions, auto-apply | done |
| 5.14 | Customers: directory, masking by role, notes, consent, export, anonymise | done |
| 5.15 | Seller in-app notifications + preferences | done |
| 5.15 | Customer SMS/WhatsApp/email notifications | provider-blocked (queued outbox ready) |
| 5.16 | Analytics: sales/traffic/conversion reports, definitions, CSV export | done |
| 5.17 | Staff: invites, roles, permission preview, revoke, sessions, audit | done |
| 5.18 | Subscription: plans, proration preview, cancel, grace, read-only expiry, invoices | done (real card charging provider-blocked) |
| 5.19 | Settings (all 15 sections), help search, tickets with photo attachments, report-a-problem | done |
| 6.1 | Homepage: announcement, header+search, hero, categories, grid, about, footer | done |
| 6.2 | Shop: filters (size/colour/category/price/stock), sort incl. best-selling, chips, search | done |
| 6.3 | PDP: gallery, swatches/buttons, size guide, stock-accurate availability, quantity caps, PIN delivery check, related products | done |
| 6.4 | Cart: guest cart persisted, coupon, full cost breakdown, sold-out guard | done |
| 6.5 | Checkout: guest default, validation, phone-reason copy, COD/online, idempotent place-order, marketing opt-in unchecked | done |
| 6.6 | Confirmation: order number, payment state, items, address, order-event timeline, unguessable link | done (carrier events provider-blocked) |
| 6.7 | Customer account (OTP login, addresses, wishlist) | provider-blocked / optional per spec ("only if fully functional") |
| 6.8 | Return/exchange page from tracking with eligibility, reasons, exchange variants | done |
| 6.9 | Legal pages: About, Contact, Shipping, Returns, Privacy, Terms (seller-overridable) | done |
| 7.1 | Admin overview: stores, users, orders, GMV, signups, subscription states | done |
| 7.2 | Store management: search, detail, suspend/restore with required reason + audit | done |
| 7.3 | Subscription admin: plan builder (CRUD, no redeploy), invoices, audit | done |
| 7.4 | Complaints: tickets with priority, assignee, SLA ack/resolve deadlines, overdue flags, triage audit | done |
| 7.5 | Integrations/webhook monitor: provider status, payment/webhook events | done (live providers blocked) |
| 7.6 | System ops: health, jobs, settings/feature flags, incident banner | done |
| 8.1 | Integer paise, one pricing service, frozen order-line snapshots, server-side discounts | done |
| 8.2 | Inventory correctness: reservations, no negative stock, expiry of unpaid holds | done |
| 8.3 | Order/payment state machines with legal transitions | done |
| 8.4 | Idempotent order creation, per-store order numbers | done |
| 8.5 | Payment webhook verification, exactly-once capture, refunds | done (test adapter) |
| 8.6 | COD: fee, paid-on-delivery reconciliation | done |
| 9.1 | Flutter seller app (Android APK, minSdk 26 arm64) | done (v0.3.0; final rebuild pending) |
| 9.2-9.4 | Node/TS backend, modular API, SSR storefront | done |
| 9.5 | Postgres schema: tenant keys, constraints, indexes | done |
| 9.6 | Tenant isolation + cross-tenant tests | done |
| 9.6 | Postgres RLS | decision: docs/security-tenancy.md (single pooled role; enforced at central choke point + tests) |
| 9.7 | Image CDN transforms, lazy loading, pagination, indexes | done |
| 9.8 | Weak-network behaviour: retries, skeletons, error states | done |
| 10 | Rate limiting, audit log, PII masking, no secrets in code | done |
| 11 | External integrations as adapters, test mode, provider-blocked markers | done |
| 12 | Backend suites (21 files) + Flutter tests (11) + CI on every push | done |
| 13 | Render deploy, Neon Postgres, migrations at boot, uptime keep-alive | done |

## Waiting on the owner's own input (not build work)
- Real store logo and product photos.
- Razorpay KYC + live keys for real customer payments.
