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
