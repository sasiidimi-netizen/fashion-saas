# Port completeness: phone app versus browser app

First pass, 11 Dec 2026. Every row below was checked by reading both trees, not from memory.
Missing items come first, as asked. Where I could not confirm a row in this pass it says so
rather than guessing.

Sources: phone app `simple_app/lib/*.dart`, browser app `web/src/*`.

## Missing in the browser

| Item | Phone app | Browser app | Notes |
| --- | --- | --- | --- |
| Notifications screen | a screen listing order and stock alerts | none; the only mention of notifications is a toggle in Storefront | No route, no page. The API has a notifications module, so this is UI work. |
| Plan lock and upgrade flow | `planlock.dart`: "Choose a plan", "Start with ₹2", "Continue to payment", test-mode note | Account shows plan state, trial dates and payment history; nothing gates a locked store and there is no upgrade path | Read-only plan display today. |
| Low stock rows | `stockrows.dart`: rows per low product with a restock action | Products subtitle counts them ("3 running low", stock <= 3); no rows, no restock action from the list | Count only. |
| Malayalam and the Noto Sans fonts | `i18n.dart`, Malayalam strings | none: no i18n layer, English only | Deliberate for the browser? Needs your call, not my guess. |
| App version and updater | `updater.dart`: "You have the latest version", `/v1/app/version` check | none | Browser apps update themselves, so this may be correctly absent rather than missing. Flagged, not judged. |
| QR poster share sheet | `qr.dart`: a poster layout for sharing | Share card has a QR to scan with a Download button; no poster layout | Partial. |


## Settled in this pass: Payments, Share, Order types, Slideshow

Each was read against the phone app source, not from memory.

| Area | Phone app | Browser app | Verdict |
| --- | --- | --- | --- |
| Order types | `settings.dart` pickup and delivery switches: each writes `patch({pickup|delivery})` and refuses the toggle that would leave both off (`if (!v && !pickup) return;`) | The same two switches, but they never called `patch` at all, so a change was lost on the next fetch, and the "keep at least one on" rule only showed a toast after the switch had already moved | **Fixed today.** Both switches now save, and the last one on cannot be turned off. Was a real defect, not a port gap. |
| Slideshow | `store.dart` slideshowCard: switch plus per-slide actions with an index guard (`slideOp`), and the copy "Two photos make the slideshow live" | Brand card has the switch, add and remove up to 4, and warns "Add at least 2 slides for the slideshow to run" | Present both sides. **Gap: no slide reordering in the browser**, which the app has. |
| Payments | `settings.dart` submits a UPI reference to `POST /billing/lite-payments`, shows the configured UPI id and payee, and a "Cancelled. No more payments will be taken." state | Storefront Payments holds one free-text payment note ("Shown at checkout. UPI id, or cash on delivery") | **Gap.** No UPI reference submission, no payee display, no paid or cancelled state. The browser can describe how buyers pay but cannot record that the shopkeeper paid. |
| Share | `qr.dart` QR plus a poster layout and the system share sheet | QR image, download, copy link and WhatsApp share | Present. **Partial: no poster layout.** |

### The plan row, settled

The row stays. The phone app does have a plan and billing surface: `planlock.dart` holds the trial-start
screen, the plan chooser, and a lock that replaces Store, Products and Orders when the plan is not usable,
and `home.dart` gates those three tabs through it. So the sidebar's "Free trial / Manage plan" row is not
browser-only; it reflects the store's real plan state (`plan.state == 'pending'` for the demo store, which
is why it reads "Starting up").

What is still missing on the browser side is the rest of that surface: the lock, the trial-start screen and
the plan chooser. That is a screen set, not a small addition, so it is listed rather than half-built.

## Different, but present

| Item | Difference |
| --- | --- |
| Offline behaviour | Phone shows a persistent "Offline, showing saved data" banner. Browser shows a boot error ("You are offline, check your connection") and per-request copy ("changes will not save until you are back"), with no cached-data mode. Different promise, same honesty. |
| Size stock | Phone has a bottom sheet (`SizeStockSheet`, including "Free of size"). Browser edits sizes and per-size counts inline in the product editor, with the same rules enforced by the API (`free_not_combinable`). |
| Photo limit | Both cap at 6 photos; the browser surfaces the API's `too_many_images` as "You can add up to 6 photos." |
| Categories | Both manage categories; browser uses the lite category endpoints from the product editor and storefront. |

## Present in both, same job

Orders list and detail with the same status flow and row actions, products list with search and
sold-out filtering, analytics (sales over 7 and 30 days), customers, storefront settings
including accent, tagline, payment note, pickup and delivery, delivery zones, and the store link
with copy.

## Not checked in this pass

Returns and exchanges, staff roles, coupons, reviews, and the help and support flow. The phone app
has files for returns, staff, coupons and reviews; I did not read them against the browser app, so
I make no claim either way. That is the next slice of this list.
