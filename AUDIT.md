# Shopmate A-Z audit log

Started 00:08 IST 2026-12-13 on the user's standing order: deep audit of the whole product
(seller app, buyer storefront, server, data, payments path), fix what is found, re-test,
deliver a finished APK by morning. Temp seller password rotation stays held until the ad is posted.

## Fixed and verified

1. **Category chip row** (one shared control, so Products, Orders and the desktop layout all got it).
   Two defects: the grey pill that marks the selected chip was measured 4px further right per chip
   before it, so on a late chip the pill sat past its word; and the row never moved, so a chip you
   tapped could stay half under the screen edge. Now: real 4px gaps in the row so the pill lands
   exactly on its word, and the row scrolls the smallest amount that brings the selected chip fully
   in (no jump to the left edge). Both edges fade while there is more row beyond them.
   Files: `simple_app/lib/controls.dart` (`_TabStripState`).
   Evidence: `products-chips-before-after.png`, `orders-chips-before-after.png`.

2. **White wash over the Products grid** (the "white shadow"). A 168px white gradient sat over the
   bottom of the grid and washed out the price line of the cards above the button. Removed. The
   button now sits on its own solid strip (white bar, 12/16 padding), grid bottom padding 92, so
   cards stop cleanly at the bar's top edge. Orders never had a gradient.
   Files: `simple_app/lib/products.dart`.
   Evidence: `products-bottom-before-after.png`.

   Commit `1418631` pushed to main (confirmed on GitHub).

## Open findings

3. **In-app update/download points at an old build.** `platform_settings`:
   `app_latest_name=2.16.7`, `app_latest_code=78`,
   `app_apk_url=.../releases/download/v2.16.7/shopmate.apk`, `app_apk_sha256=f515bbb...`.
   `/v1/app/version` serves those. The current APK is 2.17.20+100 at
   https://apk-2188.shopmate-preview.pages.dev/shopmate.apk. Nothing prompts wrongly (78 < 100),
   but any download link from the app or the site reaches the old release. Fix when the final APK
   is published: update name, code, url, sha256 in `platform_settings`.

4. **`Api._probe` timer is never cancelled** (`simple_app/lib/api.dart:167`). On the first failed
   request it starts a 6s periodic `/health` ping that only stops when a request succeeds; it keeps
   running while the app is backgrounded. Low impact on a phone, but it is an unbounded timer.
   Candidate fix: cancel on `AppLifecycleState.paused`, restart on resume.

## Checked and sound (no change)

- **Auth guard** (`src/app.ts` preHandler): everything except an explicit allowlist
  (`/v1/auth/*`, `/health`, `/v1/app/version`, the public policy pages, `/public/*`, `/webhooks/*`,
  `/billing*`, `/s/*`, `/c/*`, `/app`, `/admin`, `/static/*`) needs a Bearer token. Live probe:
  `/v1/stores`, `/v1/stores/:id`, `/v1/stores/:id/audit` all 401 without a token.
- **Tenant isolation**: `/v1/stores/:storeId/*` resolves membership on the server and answers 404
  (not 403) to a non-member, so another seller's store id reveals nothing.
- **Webhooks** verify signatures: Razorpay hex HMAC, Cashfree base64 + timestamp with a 30 min
  window, test provider HMAC with a 5 min window. Bad signature -> 401.
- **`/billing/cashfree-done`** states nothing about the plan; the webhook decides paid state.
  `/billing/cashfree-auth` sanitises the session id to `[A-Za-z0-9_-]` before it reaches the page.
- **`/v1/stores/:id/products`** answers `not_in_lite_plan` for a Lite store, which is why the app
  uses the Lite routes. Not a bug.

## Noted, not a defect

- `/pricing`, `/terms`, `/refund` on the worker say "first 7 days free", "₹69 per month", "₹2 setup
  payment". That matches the app's own plan copy (`simple_app/lib/planlock.dart:63`). The user's
  "no 7 days free" rule was about the landing page (getshopmate), not these policy pages. Raise only
  if he wants the public policy pages to stop naming the trial.

## Test data in use

- Aarohi test shop `797d28bb-2185-46f2-81bd-0811300b5d8e` (`aarohi-test-studio-3198`):
  login `sasiidimi+shoptest@gmail.com`, password in `/downloads/shop_temp_password.txt`.
  11 products across 6 categories (specs, ddd, Gadgets, Sarees, Kurtas, Home), 3 real orders.
  Its subscription row was set to `active` (renews 2027-01-11) so the app passes the plan gate for
  screenshots; it was `pending` before. Restore when the audit is done.

## Capture harness

`simple_app/test/auditshots_test.dart` — real app, real backend, 1080x2400 @3 (360x800 logical).
Run: `cd /downloads/fashion-saas/simple_app && ~/flutter/bin/flutter test test/auditshots_test.dart`
(`--dart-define=SHOT_PREFIX=b_` to capture the pre-fix code). Writes `/downloads/shots/<prefix><state>.png`.
The run ends with a "Timer is still pending" assertion in teardown; the frames are written before it.
It switches the shop's plan row to active, so it needs the plan gate workaround to be reverted later.

## Remaining sweep

- Seller flows: signup/login/OTP/Google, store setup, publish, settings, products create/edit/delete,
  stock, photo upload, category manage, order status transitions, WhatsApp/call actions, plan gate.
- States: empty, error, offline, slow server, long text, text scale, desktop layout.
- API: pagination, invalid input, idempotency, limits, cross-store probes.
- Buyer storefront: `/s/<slug>`, product page, cart, order placement, order status page.
- Final: rebuild APK, publish to apk-2188, update `platform_settings` (finding 3), clean install test.

## Pre-existing test failures (baseline needed)

- `simple_app/test/pill_motion_test.dart` fails the same way before and after the chip-row change
  (verified by stashing the change: `count=5` in both). The edge fades are a `DecoratedBox` pair but
  only exist while the row overflows, which that test's four short tabs never do, so they do not
  change its count. A `CustomPaint` version of the fades was tried and reverted: it painted a solid
  white block over part of the chips instead of a gradient. It fails like this:
  its `find.byType(DecoratedBox)` inside TabStrip matches 5 boxes (it wants 1), so the "exactly one
  pill" assertion fails. Verified by stashing the change and re-running: `count=5` in both. The
  finder is too broad; the motion numbers themselves are single-pill and monotonic (20 -> 231 px).
- Running `pill_motion_test.dart`, `premium_checks_test.dart`, `shop_link_test.dart` together:
  55 pass, 45 fail. Not yet compared against a clean checkout, so the split between pre-existing and
  regression is unknown. Next run: run the same three files on a stash of the current change and
  diff the failing test names.

## Settled: no white patch on the selected chip

- A white patch seemed to cover part of the selected chip in some stacked-crop montages I built for
  myself. Checked at 1:1 on the real frames instead: `a_prod_rest.png` and `a_prod_chip_gadgets.png`
  bands (y 290-500) and `a_orders_tab_returned.png` (y 140-350) are clean - grey pill, label centred,
  edges faded. The patch was an artifact of my own montage cropping, not the app. Lesson: judge a
  frame at 1:1, never from a stacked montage of crops.
- `test/stripshot_test.dart` keeps the isolated control capture (rest, after a drag, after a 4s wait);
  all clean.
- The frames sent to the user were built side by side from full frames, never cropped, so they carry
  no such artifact.

## Test suite state (next run's first job: baseline this)

- `test/premium_checks_test.dart`: passes alone (2/2).
- `test/pill_motion_test.dart`: fails alone, identically before and after the chip-row change
  (the "exactly one pill" finder counts 5 DecoratedBoxes in the strip, which was already true).
- `test/shop_link_test.dart`: **53 pass, 44 fail** alone (97 tests, 1m39s). Unknown whether these
  were failing before this session's changes.
- Next: `git stash push -- simple_app/lib` then run `shop_link_test.dart` again and diff the failing
  names against the current run. Only then can any of the 44 be called a regression. Do not report
  the app as "tests passing" until this is done.

## Baseline result: the 44 failures are not mine

Ran `test/shop_link_test.dart` twice, once on the current tree and once with `simple_app/lib`
stashed back to the last commit, capturing every failing test name with `--reporter expanded`:
44 failures both times, and `diff` of the two sorted lists is empty. So the chip-row and action-bar
changes broke none of them, and the suite was already in that state before this session. The 44 are
a real backlog to work through, not a regression to chase.

Tree note: an old stash ("stock-sheet redesign v2 (on hold)") got merged into the working tree during
that baseline run and broke `lib/store.dart` (`outIssues` undefined, `stockrows.dart` replaced by an
older 609-line version). Restored `stockrows.dart`, `i18n.dart`, `shop_link_test.dart` and the goldens
from HEAD; `flutter analyze lib` is back to 0 errors and `stripshot_test.dart` passes. The old stash
is still in `git stash list` untouched.

## Screen sweep (real backend, 360x800, 2026-12-13)

Harness `test/screensweep_test.dart` walks Store, Settings, Add product, Manage categories, Orders and
captures each. Frames in `/downloads/shots/s_*.png`.

- **Store (dashboard)**: correct. `Rs 1,899`, `Last 7 days | 1 order`, a Saturday bar labelled 1,899,
  weekday axis, "Action needed 2" with Ship 1 confirmed order / Add your logo / Share your store.
  The first capture shows the sales card's loading skeleton; tapping "7 days" fills it in with real
  numbers. The skeleton is a capture-harness artifact (the first HTTPS request in the test isolate
  starts before any `runAsync` turn), not an app bug: `GET /v1/stores/:id/lite/sales` answers 200 in
  0.37s with `{"total_paise":0,"orders":0,...}` for today.
- **Settings**: shop card, order alerts, shop name, WhatsApp, delivery fee 0, return days None,
  storefront note, home delivery / pickup toggles, "Your plan" below the fold. No layout fault seen.
- **Add product**: photo picker, name, price, offer price, description; scrolled: category chips
  (None/specs/ddd/Gadgets/Sarees/Kurtas/Home/New category), stock, sizes. Chip row renders clean.
- **Manage categories**: opens; only the title is visible in the text dump (list is drawn below).
  Needs a second look at the frame.
- **Orders list**: 7 chips, real order card (Nithya Raj, Rs 1,699, Pending, #3).
- **Order detail did not open**: the sweep tapped the first text containing `#` and stayed on the list.
  The card probably needs a different target (the card itself). Re-tap by card, not by text, next run.

## Fixed: buyer order pages leaked names and addresses to anyone with the shop link

`/s/<slug>/order/<number>` drew the buyer's name and full delivery address for anyone who asked, and
the number is a small integer, so a stranger with a store link could walk 1, 2, 3 and harvest
customers' names and addresses. Live proof before the fix: `/s/aarohi-test-studio-3198/order/1`
returned "Order #1 ... Priya Nair ... Deliver to: 12/4 Rose Villa, Near Town Hall, Kalpetta".

Fix (worker, `src/lite.ts` + `src/lite_ui.ts`): the page shows the name and address only when the
link carries the order's own token (`?t=`, the same `confirm_token` already stored per order and used
by the `/c/<token>` confirm link). Without a token it still shows the order number, items, total and
the status timeline, so an old link keeps working but reveals nothing personal. The order-create reply
now returns `order_token`, and the storefront's "View this order" link appends it. 23 existing orders
with a null token were backfilled.

Verified live after deploy (version 8b2a2721): a real order placed through
`POST /public/aarohi-test-studio-3198/lite-orders` (order #4, Rs 1,699, 201, token returned);
`/order/4` shows "Delivery address is hidden on this link", `/order/4?t=<token>` shows the name and
the address. Worker tests: 70 pass / 26 fail on `test/ported/*.test.ts` both before and after this
change, so no regression.

Note: `POST /public/<slug>/orders` (the non-Lite storefront endpoint) needs `variant_id` per item and
answers 422 `unavailable` when the product has no variants; the Lite endpoint takes `product_id` +
`qty` and a single-line `address` string. Both are by design, just different shapes.

## APK build: blocked in this box right now (needs the documented two-step, with gradle's own defines)

The box is 1 CPU / 2 GB. A single `flutter build apk --release` cannot finish:
- `:app:minifyReleaseWithR8` alone runs past 112 s (the per-call limit), twice, with 512m and with
  1200m of heap. With one core it will not fit.
- With minify temporarily off, `:app:compileFlutterBuildRelease` fails: `Target
  kernel_snapshot_program failed: Exception`. Run directly, that same target succeeds in 32 s, so the
  failure is in the gradle-invoked call (most likely memory: gradle daemon plus the Dart frontend on a
  2 GB box, which is exactly what `/downloads/shots/apk-build-2.17.0.md` describes).

What to do next, in order:
1. Get gradle's exact flutter args: `flutter build apk --release -v` and copy the `flutter assemble`
   line it prints (it carries the `-dDartDefines=<base64>` list). The 2.17.0 recipe warns that a
   mismatch changes the build id and gradle recompiles.
2. Run that assemble for `kernel_snapshot_program`, then `android_aot_bundle_release_android-arm64`
   and `android_aot_bundle_release_android-arm` (each fits in ~50 s here when run alone).
3. Then `flutter build apk --release --no-pub --target-platform android-arm,android-arm64` only
   packages (~37 s in the 2.17.0 record).
4. Minify: 2.16.9 and 2.17.0 shipped with R8 off (the build.gradle.kts flags temporarily false and
   reverted). Do the same; the APK lands around 23 MB instead of 18.6 MB. Flags are back to `true` now.
5. After the APK exists: publish to a new `apk-<code>` Pages project, then update
   `platform_settings` (`app_latest_name`, `app_latest_code`, `app_apk_url`, `app_apk_sha256`) so the
   in-app update link stops pointing at 2.16.7.

pubspec is bumped to 2.17.21+101 and committed with the fixes; no APK was produced in this run.

### gradle's exact flutter args for this build (captured 2026-12-13 02:04, version 2.17.21+101)

The defines gradle passes, which the assemble step must match or the build id changes and gradle
recompiles:

`-dDartDefines=RkxVVFRFUl9CVUlMRF9OQU1FPTIuMTcuMjE=,RkxVVFRFUl9CVUlMRF9OVU1CRVI9MTAx,RkxVVFRFUl9WRVJTSU9OPTMuNTAuMQ==,RkxVVFRFUl9DSEFOTkVMPXN0YWJsZQ==,RkxVVFRFUl9HSVRfVVJMPWh0dHBzOi8vZ2l0aHViLmNvbS9mbHV0dGVyL2ZsdXR0ZXIuZ2l0,RkxVVFRFUl9GUkFNRVdPUktfUkVWSVNJT049YWU5YjU4NmYzNA==,RkxVVFRFUl9FTkdJTkVfUkVWSVNJT049NGQzNTcxNDgwMA==,RkxVVFRFUl9EQVJUX1ZFUlNJT049My4xNC4w`

Full sequence, each step alone so it fits the box:

```
cd /downloads/fashion-saas/simple_app
F=~/flutter/bin/flutter
O="-dTargetFile=lib/main.dart -dTargetPlatform=android -dBuildMode=release -dTrackWidgetCreation=true -dTreeShakeIcons=true -dFlavor= -dMinSdkVersion=26 -dDartDefines=<the list above>"
$F assemble --no-version-check --depfile build/app/intermediates/flutter/release/flutter_build.d --output build/app/intermediates/flutter/release $O kernel_snapshot_program
$F assemble ... $O -dAndroidArchs="android-arm64" android_aot_bundle_release_android-arm64
$F assemble ... $O -dAndroidArchs="android-arm"   android_aot_bundle_release_android-arm
# minify false in android/app/build.gradle.kts for the packaging step, then revert
$F build apk --release --no-pub --target-platform android-arm,android-arm64
```

## APK 2.17.21+101 built and published

- File: `/downloads/shopmate-2.17.21.apk`, 23,668,656 bytes,
  sha256 `48f7c2ffb4dac3fc3c0d48ca620cce11a200c2d876b6a24779ca953a918c7854`.
- URL: https://apk-2121.shopmate-preview.pages.dev/shopmate.apk (Cloudflare Pages, project
  `shopmate-preview`, branch `apk-2121`). Downloaded back from that URL: same size, same sha256.
- `platform_settings` now carries this url and sha, and `app_latest_name=2.17.21`.
  `app_latest_code` is still 78 on purpose: that stops the app from pushing an update prompt to
  everyone for a build nobody has installed yet. Flip it to 101 once someone has installed and run it.
- Verified: versionCode 101 / versionName 2.17.21; launchable `MainActivity`; native code
  arm64-v8a + armeabi-v7a; zip integrity clean; signed with the same debug certificate
  (SHA-256 8e921939...e14e30d881) that signed 2.16.8 through 2.17.20, so install-over works.
  Asset list (20 entries, same fonts, AssetManifest, NOTICES) is identical to the shipped 2.17.20.
- **Not install-tested**: this box has no KVM and only an x86_64 host, the SDK's arm64 system image
  cannot run on it, and the APK carries no x86 libs. A real install/run has to happen on a phone.

### The build recipe that actually worked (replaces the 2.17.0 notes)

`flutter build apk` cannot work here: gradle hands the flutter tool a base64 `-dDartDefines` list
whose second segment (`FLUTTER_BUILD_NUMBER=101`) has no `=` padding, and this SDK's tool rejects
that with "Improperly formatted define flag", which gradle reports as
`Target kernel_snapshot_program failed`. Padded or raw defines fail the same way. So:

1. `flutter assemble ... kernel_snapshot_program` (no `-dDartDefines`) - ~35 s.
2. `flutter assemble ... -dAndroidArchs="android-arm" android_aot_bundle_release_android-arm` - ~50 s,
   then copy `build/app/intermediates/flutter/release/armeabi-v7a/app.so` somewhere safe.
3. `flutter assemble ... -dAndroidArchs="android-arm64" android_aot_bundle_release_android-arm64` -
   ~50 s, copy its `arm64-v8a/app.so`. Each single-arch run wipes the other arch's output, which is
   why both get copied out.
4. `isMinifyEnabled`/`isShrinkResources` false in `android/app/build.gradle.kts` (R8 alone runs past
   the 2-minute limit on one core), copy both `app.so` to
   `android/app/src/main/jniLibs/<abi>/libapp.so`, then
   `./gradlew assembleRelease -x compileFlutterBuildRelease --offline` with `JAVA_HOME=~/jdk17` (~60 s).
5. Revert the two build.gradle.kts flags and delete `android/app/src/main/jniLibs` (both done).

## API pass: products and settings on the live server

Product lifecycle on the test shop, all through the seller API:
- create 201 (title, price, compare price, sizes, colour, stock, category), patch 200, the new price
  (Rs 999) and the sold-out flag showed on the public storefront, delete 200 and it disappeared from
  the public list, a second delete answered 200 (idempotent).
- Validation holds: price below zero, compare price below the price, empty title and a negative size
  stock all answer 400. Category create 201 and delete 200.
- The public product payload has no `sold_out` key (availability comes from stock), so a probe that
  looks for that key sees `null`; not a missing field.

Settings: `PATCH /v1/stores/:id/lite/settings` updates only the fields in its schema (name, whatsapp,
brand colour, tagline, pay note, pickup, delivery, hours, font, about, instagram, address, returns,
footer note, paused, notify, slideshow, template). An unknown key such as `delivery_fee` is dropped
silently and still answers 200, so a typo in the app would look like success. Delivery fees live on
zones, not on settings. Pause and unpause were both applied and read back from
`/public/<slug>/lite-store` (its payload nests everything under `store`: `store.paused`,
`store.name`, `store.status.open`).

## Offline and plan-gate states

- Offline: booting the app against a host that does not resolve lands on a plain screen - icon,
  "You are offline", "No internet connection. Check your Wi-Fi or mobile data.", one "Try again"
  button. No spinner, no blank page. Frame: `/downloads/shots/g_offline.png`.
- The plan gate ("Start your shop") does not show while the store is inside its free trial. The test
  shop's subscription row has `trial_end = 2026-12-19`, so with `status='pending'` the dashboard still
  opens, which is the intended trial behaviour. The gate I saw earlier was a store with no trial end.
  The test shop's row is back to how I found it (`pending`, no `renews_at`); its trial still runs to
  19 Dec, so screenshots keep working.

## Auth and tenant isolation pass (live)

Signed in as the test seller and aimed at five stores that are not his:
`/lite/products`, `/lite/settings`, `/lite/orders` and a `PATCH /lite/settings {name:'hijack'}` on each
answered **404** every time. No read leaked and no write landed. `/v1/stores` with no token and with a
malformed token both 401. Login with a wrong password 401 and with an address that has no account 401,
the same answer for both, so the endpoint does not confirm which emails exist.

## Next in the sweep

- Signup and OTP: send, wrong code, expired code, duplicate email.
- Photo upload through the seller API (multipart shape, size and type limits, the served bytes).
- Text scale 1.3 / 1.5 and the desktop layout on the screens already captured.
- Buyer checkout end to end in the browser: cart, address, place order, confirmation, order page.
- Then re-run the screen sweep against 2.17.21 if any app code changes, and rebuild the APK.

## Photo upload and auth error paths (live)

Photo upload through the seller API: a real JPEG and a real PNG both 201 with a `/media/tg/...` URL,
and fetching that URL returns 200 with the processed bytes (11,778 for a 1200x1600 JPEG). A text file
sent as an image is refused 415. The product was deleted afterwards.

Auth errors: OTP send with a malformed or missing email 400; register with a 3-character password 400
(minimum 10); register with a wrong code 401 `otp_required`; register with an email that already has an
account also 401 `otp_required` (no "this email exists" answer, so the endpoint does not confirm
accounts); a junk refresh token 401 `invalid_refresh`; a junk Google token 400.

## Buyer checkout end to end (real browser, 2026-12-13 07:28-07:30)

Walked the storefront in the cloud browser on the test shop: home (categories, featured products with
prices, discounts and stock counts) -> product page (breadcrumb, price, 26% OFF, "Only 1 left", quantity
stepper, ADD TO CART / BUY NOW) -> BUY NOW -> checkout (details, delivery vs pickup, address, pincode,
cash on delivery, notes, order summary, "PLACE ORDER · Rs 1,699") -> filled the form -> order #8 placed,
confirmation shows items, totals, delivery address and "what happens next".

Two things came out of it:
- The product I bought went to "Sold out" on the storefront straight after (stock 1 -> 0), and the page
  switched to "SOLD OUT" buttons. Correct.
- **Bug found and fixed**: the confirmation screen's "View this order" link had no `?t=` token, so the
  buyer's own order page showed "Delivery address is hidden on this link" - the privacy fix had taken
  the address away from the buyer too. Cause: the client built `last` from the order reply without
  copying `order_token`. Fixed in `src/lite_ui.ts`, deployed (version e57ea231). Verified with order #9:
  the link now ends `?t=k5OqsQTW...` and clicking it shows "Audit Token ... Deliver to: 33 Token Lane,
  Kalpetta, Kerala, PIN 673121" and the progress timeline.

Test data added to the test shop: orders #8 (Audit Browser, Rs 1,699, Indigo Kurta now sold out) and
#9 (Audit Token, Rs 899, Block Print Dupatta).

## Large text and tablet

- Text scale 1.3 on a 360x800 phone: Products and Orders both hold. Product titles truncate with an
  ellipsis (two columns at 1.3x), prices, "Only 5 left", the "Sold out" badge, the order card's
  WhatsApp/Call/Confirm/Cancel buttons and the delivery address all stay readable and unclipped, and
  the selected chip ("All", "Pending") is fully visible with the row scrolling. Frames
  `/downloads/shots/x_products.png`, `x_orders.png`.
- Tablet 1024x1366: the app keeps the phone layout with a two-column grid, so the cards are very
  large. That is by design - `deskLayout` in `lib/desktop/desk.dart` is gated on `kIsWeb`, so the
  desktop layout only ever appears in the browser build. Worth knowing, not a defect for a phone app.
- The plan gate is per screen: with `status='pending'` (the ₹2 not paid yet) the Store dashboard opens
  but Products and Orders show "Start your shop / Start with Rs 2", and the trial only starts after
  that payment. That matches the gate copy. The test shop's row is back to `pending`.

## Observation: the /s/<slug> hand-off to the surge copy is inconsistent

`/s/nila-studio` answers 302 to `https://nila-studio.surge.sh/`, but `/s/retro-dcf4` and
`/s/fashion-hub-463c` answer 200 and serve the worker-rendered page, although all three shops have a
published front row (`store_fronts.published_hash<>''`, `moved_to=''`) and all three surge pages answer
200 to a HEAD from here. The hand-off in `worker.ts` is best-effort: it HEADs the surge host with a
1.5 s abort and falls back to the worker page if that fails, and it memoises the answer for 60 s per
isolate. So those two are most likely timing out or being refused from Cloudflare's edge, not a data
problem. The shop itself renders correctly either way (`RETRO`, 2 active products, 3 categories, not
paused; `/s/retro-dcf4` 200). Left alone: changing it would change which page his customers land on,
and both pages show the same classic template.

## What the 44 failing app tests actually are

Not crashes and not runtime bugs: stale expectations against UI that has since changed. Samples from
the run:
- `Found 0 widgets with text "My Store"` (twice) - the shop-name text the test looks for is gone.
- `Expected: contains '2 x Cotton Kurta (M, Blue)...'` / `Actual: <null>` - the order text helper
  returned null, so the test never got an order to inspect.
- `Found 0 widgets with text "Why cancel?"` - the cancel-reason sheet the test drives is not the
  current one.
- `Found 0 widgets with key 'del_cat'` and `key 'sizerow_S'` - keys the tests tap no longer exist.

So the suite has rotted against the UI rather than exposing user-facing breakage. Fixing it means
re-pointing ~44 tests at the current widgets, which is a job of its own; it is worth doing before the
next round of UI work, not something to rush at the end of this one.
