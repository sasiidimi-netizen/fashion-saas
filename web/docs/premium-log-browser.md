# Browser surface: premium pass log

Twenty-item rubric, 0 or 1 per item, no half marks. Every score below names the check that ran.
Owner: browser agent. Surface: React app in `web/` (Vite + React 19 + Tailwind + Radix).
Preview: https://preview.shopmate-app.pages.dev (preview branch only; production untouched).

## Reference sources used
- The phone app's own tokens, `simple_app/lib/theme.dart` (ink #0D0D0D, secondary #5E5E5E, hairline #E8E8E8,
  white page, radius 12/16/24, ramp 30/26/18/14/13/15/12/10, h1 w500 zero tracking). This is the approved
  language, so the browser adopts it rather than inventing a second one.
- The app's `rupees()` in `simple_app/lib/api.dart`, for money format.
- Shopify Polaris: radius steps 200/300/400 (12/16/24), hairline-separated surfaces, dark admin rail.
- Shopify admin at desktop width: capsule filter pills, dense tables with right-aligned tabular money,
  a detail panel that keeps its own header.
- Stripe / Linear / Vercel: keyboard focus visible on every control, hover only where the element acts,
  empty states that name the next action, skeletons shaped like the content they replace.

## Measurements taken so far (harness: headless Chrome 157, local build over the demo API, read-only)
| check | result |
| --- | --- |
| horizontal scroll at 1280 / 1440 | none (`scrollWidth == innerWidth`) |
| money column, 10 rows | 1 distinct right edge, `font-variant-numeric: tabular-nums` on all |
| clipped text at 1280 / 1440 | 0 elements (after the stat-label fix) |
| layout shift while data arrives (2.2s API delay) | 0 boxes moved more than 2px, page height unchanged |
| keyboard order, first 12 stops | rail → plan → sign out → header → content, visible ring on all |
| hover state on 10 controls | changes on 9; the logo does not (it is not an action) |
| scroll, 40 steps at 1440 | 0 frames over 20ms, median 17ms, 0 long tasks |

## Changes made in this pass
1. Tokens moved to the app's palette and radii; page white, cards separated by hairline, no drop shadows.
2. Type ramp mapped to the app's steps; screen title 26 w500 with zero tracking.
3. `inr()` rewritten to print exactly what the app prints ("Rs 20,388").
4. Tabs: one capsule that travels 220ms ease-out quad, measured from the active tab's box. The old strip
   drew a 2px underline per tab, so two marks were on screen during a switch.
5. Stat cards: label may take two lines, value stays on one line; nothing ellipsises at 1280.
6. A failed request is an error state with a retry, never an empty shop (Orders, Products, Analytics).
7. Thumbnails decode at the size they are drawn, not the 1200px original.
8. Analytics and Customers were written but unrouted; both are reachable, Analytics from the sales card.

## Open items for the next pass
- Storefront: sub-nav has no active section, save bar is not sticky.
- Order detail: header actions, sticky summary column.
- Products table: repeated Edit buttons read heavy; needs a quieter row action.
- Account, Notifications: same empty/loading treatment as Orders.
- Motion audit: confirm no animation runs without a user action on rebuild.
- 360 / 411 widths and 1.15 / 1.2 text scale: not yet measured.
- Deploy to the preview branch: blocked on a Cloudflare API token with Pages:Edit.

## Second pass: failures that pretended to be good news
Source: main's instruction to hunt the class where a failed request renders as a benign empty state.

| where | what it said before | what it says now |
| --- | --- | --- |
| Order detail, failed read | "Order not found. It may have been deleted." | "This order did not load. The order is still there." + retry |
| Customers, failed read | "No customers yet" | error state + retry |
| Analytics, orders by status | "No orders yet" | error line + retry |
| Analytics, top products | empty bars, no explanation | error line + retry |
| Analytics, best customers | "No customers yet" | error line + retry |
| Home, needs you | "0 things open" | "Could not load", counts show — |
| Storefront, settings never loaded | the form opened with blank fields and Save all would write them over the real settings | form stays closed, skeleton then error + retry |

That last one is the one that could have cost him data, not just trust.

## Third pass: behaviour, not box size
The app agent's standard, passed to me by main: assert the click lands, not that the box is big enough.

| check | how it was run | result |
| --- | --- | --- |
| item 20, same row three times | click the first order row, go back, repeat | 3 of 3 landed on #10 with the right order id |
| item 20, edge of a target | click 2px inside the left edge of the Orders rail item | landed on /orders |
| item 20, click right after typing | type "Rekha", click the first row 120ms later | landed on the order detail |
| item 13, motion without a user action | read `document.getAnimations()` at idle and 800ms later on Home | 0 running animations both times |
| item 7, 360 and 411 widths at 1.0 and 1.2 scale | Orders | no horizontal scroll, no clipped text |
| item 7, 1440 at 1.15 and 1.2 scale | Home | only the two deliberate store-URL truncations, both with a copy button |

Item 19 wording, checked against the app's own strings (`simple_app/lib/i18n.dart`, `desktop/desk.dart`):
statuses already match (Pending, Confirmed, Shipped, Delivered, Cancelled, Returned). The empty Orders
sentence now uses the app's line: "Share your shop link. Orders show up here as they come in."
Still different on purpose: the web's delivery flow has a packed step the app collapses, so its row action
reads "Mark packed" where the app says "Mark shipped". That is a flow difference, not a wording one, and
changing it would change behaviour, so it is flagged rather than changed.

## Fourth pass: Storefront
Source: Shopify admin's settings pages, which keep the save action and the section index in view the
whole way down, and Polaris's rule that a nav must show the current section.

- The side nav now marks the section you are in. It picks the last heading whose top has crossed the
  reading line (140px), measured on scroll in one rAF, rather than an IntersectionObserver, because the
  observer reported "Brand" while the viewport was showing Store details.
- The page head (title, Preview, Save all) is sticky below the app header, so Save is reachable from any
  section of a long form. First attempt pinned it at top 0 and it collided with the app's own header,
  cutting the title in half; the screenshot caught it and it now sits at top 14 with the header's height.
- Anchored sections get scroll-margin-top 132px, so a jump from the side nav does not land the heading
  underneath the sticky bars.

## Fifth pass: order detail
- The order head (number, status, Cancel, the next step) is now sticky below the app header, so the one
  action a seller opens this screen for is reachable while scrolling a long item list. Same pattern as
  Storefront, and the same first-attempt bug was avoided by pinning at top 14 rather than top 0.
- The right column (customer, timeline, what happens next) is sticky on wide screens.
- "1 line" under Items read like a database field; it now says "1 item" / "2 items", the app's wording.

## Sixth pass: the sweep that found the rest
Ran every page at 1440, 1280 and 390 and read the results instead of trusting the first screen.

| found | fix |
| --- | --- |
| Storefront scrolled sideways at 390: the sticky head used -mx-6 while the shell's phone padding is 12px, so it stuck out 24px each side | responsive negative margin (-mx-3, sm:-mx-6) on both sticky heads |
| the search results in the shell still printed ₹ from a raw toLocaleString | goes through inr() like everything else |
| `prettyBody` in lib/notifications.ts rewrote the worker's "Rs 2,998" into "₹2,998" | it no longer rewrites money; the browser was the only surface doing it |
| input labels carried a rupee sign ("Price (₹)", "Fee ₹") | "Price", "Compare at", "Fee", with "in rupees" in the help line |
| a notification body and a product tile name ended in an ellipsis at 390 | both wrap to two lines (line-clamp-2) instead of cutting a word |

## Seventh pass: the first paint
Source: Stripe and Linear both draw the page's own shape while it loads; Shopify's admin never shows a
spinner alone on a blank field. Measured: with the API held 3s, the old boot screen was a centred spinner
on an empty white page.

- The boot screen is now the shop's skeleton: the dark rail with its nav rows, the header hairline, the
  title, four stat blocks and the two-column body, all at the heights the real page uses. Nothing moves
  when the data lands, because the shapes are already the right size.
- Analytics' loading bars are now bar-shaped (label line, value, track) instead of one grey block, so the
  loading state and the loaded state occupy the same height.

## Eighth pass: the section index was the scroll cost
Measured: Storefront had one 50-62ms long task during a scripted 40-step scroll, while every other page
had none. Cause: the highlighted section lived in the page's own state, so each change re-rendered the
whole settings form. The nav is now its own component and a change repaints seven links.

After: 41 frames, 0 over 20ms, median 17ms, worst 17ms. One long task is still reported, and it is buffered
from the initial page load rather than the scroll (the observer is created with buffered: true).

## Ninth pass: the editor that could create a duplicate
Same class as Storefront's blank form. If a product's data never arrived, /products/<id> opened a blank
"new product" form under an existing id: type a title, save, and you have made a second product instead of
editing the first. The editor now refuses to open when the product did not load, and says why.

Live check, deployed b6d07f3: the preview serves bundle index-C29pqP25.js, which is the same hash as the
build every measurement in this log was taken on, so the page on the preview is the page that was measured.
Signed out, the preview renders the sign-in screen with the demo entry correctly absent.

## Tenth pass: hunting the missing-data class on purpose
Rule now applied screen by screen: when a read fails, what does the screen still let you do with the data it does not have?

Found and fixed tonight, in the order they turned up:
1. Orders, Products, Analytics, Customers, Home's counts: a failed read rendered as "no orders yet" / "0 things open".
2. Storefront: a failed settings read left the form open with blank fields and Save all live, which would have written blanks over real settings.
3. Product editor: a failed product read opened a blank "new product" form under an existing id, so a save would have created a duplicate.
4. Product editor, categories: a failed settings read showed the category dropdown as "No category" while the product did have one.
5. Product editor, photos: a failed images read showed "no photos" for a product that has them, next to an Add photo control.

Screens audited and found clean, with the reason: Order detail (no actions render without the order), Notifications (Mark all read is already disabled when the unread count is unknown), Customers and Analytics (read-only), Sign in, New shop, Plan lock (a lock cannot fire without a plan, which fails closed on writes at the worker).

Fixes 4 and 5 are in this pass: the category field says "Keeping the current category" and is disabled when the list did not load, the new-category box is hidden with it, and the photos block says the photos did not load and that saving will not touch them.

## Eleventh pass: rows are links, so they behave like links
Source: Shopify's admin index tables (row click opens, one quiet chevron at the end) and WCAG 2.1.1, which
a row that only answers a mouse does not meet.

- Every navigating row is now a real link for the keyboard: role, tab stop, Enter or Space, and a focus
  ring drawn inside the row. Before this, a table row could only be opened with a mouse, and on Products
  the repeated "Edit" button was the only keyboard path.
- With that in place the Products table drops its ten repeated Edit buttons for one chevron per row, the
  same shape Orders already used. The table reads as a list of products again instead of ten identical
  buttons.

## Twelfth pass: the focus ring you could not see
Measured: a focused link in the dark rail reported `outline: 2px solid rgb(13,13,13)`. Against the rail's
#1A1A1A that is about 1.05:1, which is not a focus indicator at all. Every keyboard user lost the rail.

Fix: anything focused inside the rail draws the same 2px ring in white. Measured after: `2px solid
rgb(255,255,255)`, and the screenshot shows it around Home while the rest of the page is unchanged.

## Thirteenth pass: auditing the checks themselves
Main's test for each check: what would it still pass if the thing were broken? Applied to tonight's list.

- Focus ring, old check: "does an outline exist". It passed on an ink ring over the dark rail, which is
  invisible. Replaced with a contrast test against what is behind the ring, and the real fix is in.
- Text contrast, new check: colour against the effective background, 4.5:1 for small text, 3:1 for large.
  It found every 12px caption in the app: `mut` #8A8A8A on white measured 3.45:1, and on #F7F7F7 3.22:1.
  That is table headers, hints, timestamps, "Open", every quiet line in the product. Changed to #6E6E6E
  (5.0:1 on white, 4.7:1 on #F7F7F7). Re-run: 0 offenders on Home, Orders, Products, Storefront, Account,
  Notifications and Analytics.
- Skeleton height: the check that matters is the shift test (does anything move when data lands), not
  whether a skeleton exists. Already measured at 0 moved boxes with the API held 2.2s, so that one holds.
- Retry: the check that matters is whether it refetches. Verified earlier by injecting a 500, pressing
  retry and watching the data arrive, not by the button being present.
- Known limit, stated rather than papered over: the ring contrast test uses element focus, and a
  programmatic focus on a button does not always match :focus-visible, so its number is unreliable for
  buttons. The ring evidence I trust is the Tab walk and the screenshots.

## Fourteenth pass: two small things, each measured
1. The sticky page head on Storefront and Order detail used `backdrop-blur`. Measured: 1 frame over 20ms in a
   40-step scroll on Storefront. With the blur removed (the bar is 95% white over a white page, so the blur
   was invisible anyway): 0 frames over 20ms, worst 18ms. Visual check: the bar looks identical.
2. The category reorder and delete icons were 13px buttons with no padding, a 13px target. Each is now a
   28px button with the same glyph, a hover background and an aria-label naming the row it acts on.

## Fifteenth pass: what 390 actually looks like
Screenshots at 390, not just overflow checks, found three things:

1. The chart's date labels overlapped into one grey smear ("13 No8 Nov 23 Nov 28 Nov 3 Dec 8 DeDec"). The
   label spacing assumed six labels always fit; on a 390px screen six "28 Nov" labels do not. Spacing now
   comes from the plot width (64px per label) and the last label is not drawn on top of a regular one.
   After: "13 Nov, 23 Nov, 3 Dec, 12 Dec".
2. "Average order Rs 2,912.57": an average is a whole number of rupees, and the app prints rupees. Rounded
   to the rupee on both the current and previous period so the delta is computed on the same basis.
3. The rail's plan card said "All features on" whenever the plan had not loaded yet. That is a fact, not a
   placeholder. It shows a dash until the shop answers.
4. The chart labels were still colliding at 1440 ("10 Dec" ran into "12 Dec"): the fix kept the last label
   unconditionally. Labels are now chosen in pixels, walking left from the last point and keeping one only
   when it clears the previous by 72px, so no width or range can put two labels on top of each other.
5. "1 days" and "Last 30 days, IST days". Both are copy, both are visible on the first screen of Analytics.

## The checker, replaced
The overflow check could not see text drawn on top of other text, which is how the label smear survived it.
Two checks replace it, and both run in the browser against the real layout:

- collide.mjs compares the rectangles of every pair of text-bearing elements (siblings and non-ancestors)
  at 1440, 411 and 390, at 100% and 120% text size, on all eight pages. Any overlap over 2px in both axes
  is a failure. Result after the fixes: 0 overlaps in 24 page/width/text-size combinations.
- underbar.mjs scrolls each of the eleven routes to the bottom and asserts no text ends beneath the fixed
  phone tab bar, at 390 at 100% and 120%. Result: 0 of 22.

## Sixteenth pass: the order screen on a phone
6. In the items table at 390, "Rs 1,499" and "Rs 2,998" each broke onto two lines inside their columns, so
   the eye had to rejoin a price across a line break. The numeric columns no longer wrap; the item name
   takes the squeeze instead. One line per item now.
7. "What happens next" said "Pack it, then mark it shipped" next to a button labelled "Mark packed", and the
   order's chip stays Confirmed after that press because the app has no visible Packed state. The help line
   now says so: "Pack it. The order still shows Confirmed until you mark it shipped." The button label and
   the flow are the app's; only the sentence changed.
8. Toasts had no role, so a screen reader never heard "This is the demo shop, so changes are off" or any
   other result. The toast host is now a polite live region.

## Checks that ran this pass
- collide.mjs: 0 overlaps on the order screen at 390 and 411, 100% and 120%.
- underbar.mjs: nothing under the tab bar at 390, 100% and 120%.
- A failed write: pressing "Mark packed" against the demo shop returns 403 demo_read_only and the page
  says, in words, "This is the demo shop, so changes are off. Sign in with your own shop to make them."
  Before tonight that path was unmeasured; the message is right, and it is now announced.

## Seventeenth pass: two honest measurements
9. The "Manage plan" link in the rail was 16px tall, a hard thing to hit with a mouse and impossible with a
   thumb. It is 24px now with no change to how the card looks.
10. The clip check was counting sr-only text as clipped text. "OPEN" on the products table is a screen-reader
    label that is one pixel wide on purpose. The check now skips it, so the number it reports is about text a
    person can see. What remains: the store address in the rail truncates to "nila-studiostore.surge.s" at
    1280 and 1440. It is a deliberate ellipsis, but it is a truncation on every desktop screen and it is on
    the list for the dawn pass.

Still open for the dawn pass, all small: the 7/30/90-day control is 28px tall, and "All" and "See orders"
are plain text links at 18px. On a laptop those read as normal web links; on a phone they are thin. Decide
with a phone screenshot, not a threshold.

## Eighteenth pass: the shop's own address
The rail showed "nila-studiostore.surge.s" on every desktop screen. The address is the one string a seller
might read aloud or type, so a shortened one is worse than a small one: what he reads would not work.

11. The address now fits in full on one line at 10px with the tracking pulled in by a hundredth of an em,
    instead of being cut. It is selectable, and hovering it shows the whole address as a tooltip. Measured
    at 1024, 1280 and 1440: content width 138px, scroll width 138px, one line, every time.
12. Checked that nothing else in the rail is hiding at real laptop heights: all six nav items are visible
    and unscrolled at 1366x640, 1280x720, 1280x620 and 1440x900. Only below about 600px of window height
    does the nav start to scroll and Settings move out of view, which is a shorter window than any laptop.

## Nineteenth pass: things a thumb has to hit
At 390, three controls were under a thumb's comfortable size: the 7/30/90-day switch at 28px tall, "See
orders" at 18px, and "All" beside Best customers at 18px.

13. The day switch is 32px tall now, the same height as every other control on the phone. It grew 4px on
    desktop too, because it is one component; that is the only desktop change tonight that was not a bug.
14. "See orders" and "All" keep their look and get a 32px hit area through padding they absorb with negative
    margins, so nothing moved on the page. Both measured at 32px at 390.

Re-checked after: 0 text overlaps on Analytics and Customers at 390 and 411, 100% and 120%.

## Twentieth pass: a thumb, not a cursor
Storefront's four switches were 38x22 and its eighteen category move/remove icons were 28x28. Small for a
cursor, unusable for a thumb, and this page is the one he is most likely to open on a phone.

15. Every switch now carries a 44x44 touch box around its 38x22 track, drawn as nothing. The category and
    delivery-area icons carry a 44x44 box around their 28x28 face, also drawn as nothing.
16. The first attempt at the icons was wrong in a way only a click could find: the rows sat 36px apart, so
    two 44px boxes overlapped and a tap 20px below one icon fired the icon in the row below it. The lists now
    sit 48px apart and the boxes no longer touch.

How that was checked, by clicking rather than measuring: for a switch and for three different category
icons, the element at a point 20px from the centre in each of four directions and at the corner was read
back from the page. Before: 14 of 20 landed on the right control. After: 20 of 20. Nothing under the phone
tab bar at 390 and 411, and 0 text overlaps at 390, 411 and 1440 at 100% and 120% text.

## Twenty-first pass: 360 pixels
Every earlier width measurement started at 390. At 360, which is a small Android phone and the width he is
most likely to see this on if he opens a WhatsApp link from an older phone, one card was wrong.

17. The stat card's hint line lived in a fixed 16px box. On Repeat buyers the hint is long enough to wrap at
    360, and a fixed box centred its two lines, so the first line pushed up into the "0%" above it. The box
    grows now. At every wider width nothing moves, because the hint is one line there and one line is 16px.

Checked after: 0 text overlaps on all eight pages at 360, and 0 on Analytics and Customers at 360 and 390.

## Twenty-second pass: a switch that lies
The missing-data class has a mirror image on the write side, and it was live on Storefront.

18. Every Storefront switch changed the screen first and asked the server second. When the save failed - the
    demo shop refuses every write with 403 - the switch stayed flipped. The page then showed a slideshow that
    was off, a paused shop that was open, alerts that were muted. The toast said the change did not save, but
    the switch is what the eye believes. A failed save now puts all five switches back to what the server
    last said, and then explains. Verified by pressing Slideshow against the demo shop: before, it stayed
    checked with a failure toast; after, it stays unchecked and the toast explains.
19. "Mark this notification read" had no failure path at all: if the call failed the row simply stayed unread
    with no word about it. It now says so.

## Twenty-third pass: every write, forced to fail
Each write in the app was made to fail on purpose - a 500 returned to that one call, with reads left working -
and then the screen was read back to see what it claimed.

| write | what stayed on screen | verdict |
| --- | --- | --- |
| Orders row, Mark packed | row unchanged, "Something went wrong. Try again." | honest |
| Order detail, Mark packed | chip unchanged, same message | honest |
| Storefront, all five switches | reverted to the server's value, then the message | fixed tonight |
| Storefront, delete a category | list unchanged, message | honest |
| Storefront, rename a category | message; the text box keeps what was typed | kept on purpose: a field you just typed in is understood as unsaved, and throwing away typing on a flaky connection is worse |
| Product editor, Save changes | stays on the editor, nothing saved, message | honest |
| Notifications, mark one read | said nothing | fixed tonight: it now says so |
| Notifications, mark all read | button is disabled when nothing is unread, so this path cannot be reached with data; untested |
| Storefront, remove a logo, a slide, or a delivery area | said nothing on failure | fixed tonight: each has a message now. The demo shop has no slides or areas, so these three are code-verified, not click-verified |

20. Three deletes and one read-mark had no failure path at all. They do now.

## Final verification on the deployed bundle
Deployed page: preview.shopmate-app.pages.dev serving assets/index-B5oL1Kuy.js, which is byte-identical to
the local build of 5aa8655 (the branch tip). Every number below came from that build.

| check | result |
| --- | --- |
| eight pages at 1440 / 1280 / 390 | 0 horizontal scroll, 0 console errors, 1 accepted clip (Home's store link, inside a copy field) |
| text overlaps, eight pages at 1440 / 411 / 390, 100% and 120% text | 0 of 48 |
| text under the phone tab bar, eleven routes at 390, 100% and 120% | 0 of 22 |
| touch: 20px from the centre of a switch and three category icons, four directions and a corner | 20 of 20 |
| all 17 switches on three pages, four directions | 0 that reach another control |
| keyboard | 14 stops, rail to sign out to header to content, visible ring on each |
| money column, 10 rows | 1 right edge, tabular everywhere |
| layout shift, API held 2.2s | 0 boxes moved, page height unchanged |
| scroll, 41 frames | 0 over 16ms, worst 17ms, 0 long tasks |
| failed read, then retry | retry appears, refetches, 10 rows return |
| every write forced to fail | nothing on screen claims a state the server does not have (see the table above) |
| signed-out live page | 200, correct bundle, no h-scroll, the only 4xx is the session probe returning 401, which is what a signed-out visit should get |

Deliberate exception, recorded so it is not "fixed" later: a failed category rename keeps the text the
person typed. Every other control reverts. The reason is above.

## The sign-in screen, 12:15
He tried to sign in on the preview from his phone and got a red line reading exactly "google_closed" above
the Sign in button, with an email and password filled in.

What produced it, in order of what actually happened:

- "google_closed" is not a server answer. It is the name of an error the Google popup path throws when its
  window closes before it posts a result (`web/src/lib/auth.tsx`). The email and password form never returned
  it; it cannot.
- The Google button wrote its failure into the same error slot the form uses, and that slot is drawn
  directly above the Sign in button. So a Google failure sat there looking exactly like a failed sign-in,
  and it stayed there while he typed. Nothing cleared it except a successful submit.
- The popup could not have succeeded on the preview address anyway. The redirect URI was hardcoded to
  https://shopmate-app.pages.dev/g.html, so on any other address the popup's result was posted to a
  different origin and dropped, and the promise hung until its 180 second timeout. Asking Google directly
  with the preview address returns "You can't sign in because this app sent an invalid request", which is
  the redirect URI not being registered for that address.

21. Google failures have their own slot under the Google button, and it is cleared when the form is
    submitted or the mode is switched.
22. Every Google failure now says a sentence, never a name: "Your browser blocked the Google window...",
    "The Google window closed before it finished. Try again, or sign in with your email and password."
23. The redirect URI is this origin's /g.html, the timeout is 90 seconds instead of 180, and a window that
    reports closed during its first second and a half is not believed (browsers report that while navigating).
24. "That password does not match. Try again or reset it." was telling people to reset a password with no
    reset flow anywhere on either surface. It reads "That email and password do not match. Check them and
    try again."

Rule for the log, from this: no error code, enum name or HTTP status may reach a user-visible string. Every
failure is a sentence that says what happened and what the person can do next. `friendly()` in lib/api.ts is
the single place that decides; anything thrown outside it carries a sentence, not a token.

Proved, and not proved:
- Proved: an email and password submission reaches the server from the preview origin (wrong credentials
  return 401 bad_credentials and the form says so), and every Google failure now shows a plain sentence in
  its own slot, with the form's slot empty. Both measured at 390 in headless Chrome, screenshots kept.
- Not proved: a successful sign-in end to end. That needs his password, or a test account, and creating one
  needs a six-digit code from an inbox this agent does not have.
- Google sign-in cannot work on preview.shopmate-app.pages.dev until that address is added to the OAuth
  client's authorized redirect URIs. That is a console change on his Google account, not a code change.

## Pay by UPI, on the site
The phone app got this at 14:49 (commit 15a82b2). The site had no UPI step at all, so this is the same step,
built to the same rules.

25. "Pay by UPI" sits with the order's actions. It opens a sheet with the amount in rupees, "Scan with any UPI
    app", the code, the shop's UPI ID under it, an "Open UPI app" button, and the sentence that a UPI code
    tells the app nothing, so the seller confirms the payment themselves.
26. The code is drawn in the browser by the `qrcode` package that was already a dependency. No image service,
    no network call.
27. The code and the button carry the same string: `upi://pay?pa=...&pn=Shopmate&am=2998.00&cu=INR&tn=Order%2010`.
    Amount in rupees with two decimals, never paise. Encoded by hand, because URLSearchParams writes a space
    as "+" and UPI apps read percent-encoding.
28. An ID that is not the right shape counts as not set up, and the step says "Payments are not set up yet"
    instead of drawing a code that would send money nowhere.
29. If no UPI app takes the link, a sentence appears after a second and a half: "No UPI app answered here.
    Scan the code with any UPI app instead."
30. The dialog itself was broken on desktop, and this is the first modal tall enough to show it: `pop-in` ends
    on `transform: none`, which cancelled the `-translate-y-1/2` centering, so every desktop dialog hung from
    the middle of the screen and ran off the bottom. It is centred with auto margins now and scrolls inside
    the window when it is taller than the viewport.

How it was checked:
- The rendered code was compared module by module against the code the library produces for that exact
  string: 1369 of 1369 modules match, from the pixels drawn in the page. That is a decode, not a guess.
- Screenshots at 1440 (centred dialog, fits) and 390 (bottom sheet, fits), both with the code, the ID, the
  button and the sentence.
- No console errors on the order screen.

Not done, on purpose, matching the app: nothing marks the order paid. A UPI code gives no callback, and
recording an "I have paid" claim needs fields the server does not have yet (no upi_vpa on stores, no payment
claim on lite_orders). The shop's UPI ID is one constant in `web/src/lib/upi.ts`, the same shape as the app's
`upi.dart`, and it is the same for every shop until the server can hold one per shop.

## Pay by UPI moves to the plan, and leaves the order
His correction at 15:02: the UPI is a seller paying him for the plan, not a buyer paying a seller. At 15:04 he
said remove the order step completely.

31. The order screen has no UPI: no button, no sheet, no import, no state. Removed, not hidden. Checked by
    loading an order and reading every button on it: Cancel, Mark packed, WhatsApp, Call, and nothing else.
32. The plan screen has it instead. Settings shows "Pay Rs 69 by UPI" with the shop's UPI ID and a copy button,
    and "Pay by UPI" opens the same sheet: amount, code, ID, Open UPI app, and the sentence that a UPI code
    tells Shopmate nothing, so the plan stays as it is until the payment is confirmed.
33. The amount is the plan's own price from the server (`pay.amount_paise`, falling back to
    `plan.price_paise`), never a number typed into the page. The code for the plan reads
    `upi://pay?pa=sabeelckd4%40okicici&pn=Shopmate&am=69.00&cu=INR&tn=Shopmate%20plan`.
34. The UPI ID comes from the server's `pay.upi_id` when it is there, and falls back to the one constant, so a
    future per-shop or per-plan ID needs no change on this screen.

The step is drawn for every seller, which is what he asked for: it is his own UPI ID that receives the money.

## Design pass, storefront and product sizes
35. The storefront form was seven identical cards, which is what "template" looks like: the same ring, the same
    18px semibold heading, the same padding, seven times. It is one document now, sections separated by a
    hairline, headings at 15px medium with a quieter second line, and more air between sections than inside
    them. The shop's identity at the top is no longer a card at all: logo, name, address and Live sit on the
    page with a hairline under them.
36. XS joins the size presets, in the editor and in the order sizes are sorted by. The editor offered no
    presets at all, only a text box, so XS, S, M, L, XL, XXL and Free are now one tap each above the box, and
    the box stays for anything else.

## Removing a size
37. The size presets are toggles: tap one to add it, tap it again to take it away, in the same row and the same
    shape as before. A size that is on the product is drawn filled with a small x, so "this one is on" and
    "tap to remove" are the same control instead of two.
38. Every size row's remove button opens the same question. It says what goes with the size: "4 pieces counted
    in XS come off the stock total. Nothing else about the product changes." With no stock it says the total
    does not change. Confirming drops the size and its stock entry together, so a removed size cannot leave a
    stock row behind that the save would silently discard.

Checked by driving it: turn on size tracking, add XS, type 4 into its stock, tap XS again, read the question,
confirm. The chip goes back to unselected, the row disappears, the total goes back to 0 pieces.

## Removing a size, matched to removing a category
He looked at the first attempt and said: "add the delete this size, like our delete this category." So the
control is copied from the one that already exists, not invented.

The category control, for the record: in Storefront, each category row is a line with the name in it, an up
arrow, a down arrow, and a trash icon at the far right. The trash is a 28px icon button with a 44px touch box,
it turns red on hover, there is no dialog, and the consequence is one line under the list: "Removing a
category leaves its products in place, just unfiled."

39. Size rows end with the same trash icon, same size, same hover, same 44px box. No dialog. The line under
    the list now says what happens: "Removing a size takes its stock count with it."
40. The chip-toggle delete from the first attempt is gone. Chips are add-only again, greyed once the size is on,
    which is what they were before he asked for anything.

Checked by driving it: turn size tracking on, add XS, S and M, remove S with the trash. XS and M remain, S's
row and its stock entry are gone, the total is unchanged at 0 pieces, and no dialog appears anywhere.

## Forty-first: the wait on the order screen is drawn as the page that is coming
The order screen's loading state was one grey rectangle the height of a coffee cup, with no back link, no
title, no actions, and no hint of the items table. Every other screen in the app had been reshaped to its
content long ago; this one had not.

41. The wait now has the page's own bones: the back link, the order number with its status chip, the line of
    date, method and total, the two action buttons on the right, the items card with three item rows and the
    totals footer, and the summary card in its column. It carries `aria-busy` and a label, so a screen reader
    says the order is loading rather than reading an empty page.

Measured, because a skeleton that is merely pretty still jumps: the items card sits at 199px while loading and
198px once the order is on screen at 1440, and 239 against 238 at 390. One pixel, both widths. The header
block copies the loaded header's own classes (the sticky wrapper, PageHead's `mb-5`) rather than eyeballing
the gap, which is why the numbers line up.

## Forty-second: the switch rows were reading their own keys back
Under each switch in "What reaches you", the second line was the singular of the label above it: "New orders /
New order", "Payments received / Payment received", "Plan and billing / Plan", "Integrations / Integration".
That is the kind's key with a space in it, and it says nothing the label did not already say. It is the same
class as an error code on screen, only quieter.

42. Each kind now says what actually arrives: "Each time a buyer places an order.", "Money that reaches you.",
    "A payment that did not go through.", "When a product or a size is running out.", "When an order is marked
    shipped or delivered.", "When a buyer sends something back.", "Your plan changing, and its receipts.",
    "A connected app starting or stopping."

Checked at 1440 and 390 on the real page: eight rows, eight sentences, no row taller than its neighbours, and
the card still ends on the same note. Build clean, no console errors beyond the session refresh the app always
does on a cold tab.

## Forty-third: UPI and the code leave the site, Cashfree takes over the plan payment
His words at 16:04: "Then use cashfree don't want upi or qr."

43. The UPI sheet, the plan card's UPI ID with its copy button, and the code drawn in the browser are gone from
    the site. Not hidden behind a flag: `lib/upi.ts` and `components/PayByUpi.tsx` are deleted, and the
    Settings screen has no reference to either. Checked by loading Settings and reading the page: no "upi", no
    "scan", no UPI ID.
44. The plan card pays by card instead. One button, "Pay Rs 69", carrying the plan's own price from the server,
    and one line under it: "Opens Cashfree's own checkout. Your plan changes only after the payment reaches us,
    never before." Pressing it calls the worker's `POST /v1/stores/:id/billing/subscribe` (the route the app
    agent built, per the contract it gave) and sends the tab to the `checkout_url` that comes back. No gateway
    script is loaded, no key is in the bundle, and nothing on this side can mark a plan paid.
45. Every way that call can end is a sentence, mapped in one place (`lib/planPay.ts`): already subscribed, not
    switched on yet, a phone number missing, the provider not answering, no plan to pay for, not the owner,
    offline. The status code and the server's own name for the problem never reach the screen.
46. The plan-lock screen had the same dead end: it called the same route, swallowed the answer and said
    "Online payment is not available right now." It now goes to the same checkout, and says the true sentence
    when there is nothing to start.

Open, and it is the one thing not yet proved: the demo shop is in its trial, so the route answers "already
subscribed" and the button (correctly) does not appear for it. The sentence for that case has not been
exercised on a live screen yet. Next pass: a shop with an ended trial, press it, read what it says.

## Forty-seventh: the mark is green and white, and it is vector
His words: "make our shopmate logo color only change, the Shopify colours green and white", then "Sharpen and
good", then "Render first".

47. The mark is one green tile (#008060) with a white S. Two colours, nothing else; the shape and the lettering
    are the ones that were already there. It is drawn as an SVG (`components/Mark.tsx`), so the same mark is
    sharp at 28 in the rail, at 20 on a phone header and at any size a future screen needs. Used in the rail,
    the sign-in panel, the create-a-shop screen and the splash.
48. The tab icon is generated from that same vector at 16, 32 and 180, and the page declares all three plus the
    SVG. Nothing raster is scaled anywhere: the PNGs are rendered at their exact pixel sizes from the vector,
    not resized afterwards.
49. Contrast, measured rather than eyeballed, because a green mark on a near-black rail is the case that goes
    muddy: white on the green tile is 4.93:1 (the S is 13.5px bold, so it needs 4.5), and the green tile against
    the rail's #1A1A1A is 3.53:1, which clears the 3:1 a graphic needs to stay a distinct shape. On the white
    page the tile is 4.93:1.

What changed that he did not literally ask for, and can be reverted on its own: the tab icon used to be the
hanger glyph on a near-black tile. It is now the same green tile with the white S as the rest of the product, so
the tab and the sidebar are one mark. If the hanger is wanted back, it is one file.

## Forty-eighth: the bag, in the app's own greens
He rejected the first green: it was not Shopify's, and he wanted the bag the app has, not a tile.

50. The mark is the app's bag: the geometry is the path in `simple_app/lib/logo.dart`, unchanged, with the two
    greens he named. Bag front #95BF47, the handle in the shade #5E8E3E, the S in white. Nothing of the shape,
    the handle or the letter was redrawn.
51. There is one file, `public/mark.svg`, and everything points at it: the rail, the sign-in panel, the
    create-a-shop screen, the splash, and the tab icon. The React component is an `<img>` at the size the
    screen asks for, so what the app draws and what the site draws cannot drift apart.
52. The tab icon is rendered from that same file at 16, 32 and 180. At 16 the S is mush at that size, so the
    16 render carries the bag and the handle without the letter; 32 and 180 carry the letter. That is the only
    difference between the three, and it is deliberate.

Contrast, measured: white S on #95BF47 is 2.1:1. That is the brand's own ratio and the app has it too, so it is
kept rather than corrected; the S is a logo, not text. The bag against the rail's #1A1A1A is 6.1:1, so the mark
sits on the dark rail without going muddy, which was the worry.

Not yet done: the app agent is sending its own SVG. If that file splits the bag into a front and a right side,
its split wins and this file is replaced wholesale; the site takes the identical file rather than a redrawing.

## Forty-ninth: the app's own vector, and the one thing it needed on a dark rail
The app agent's SVG arrived. Its geometry is the real one: the bag, the handle, the S, and the right side in the
shade #5E8E3E, which is better than the split I had guessed (I had put the shade on the handle).

53. The site's mark is that file's geometry, unchanged. Two things had to change for it to work off the app's
    white card, and both are recorded here rather than done quietly:
    - the white 108x108 backdrop rectangle is gone. The app draws the mark on white, where the S reads as a
      hole. On the rail, which is #1A1A1A, the same file rendered as a small white chip with a tiny bag inside
      it, and the S read as dark. Measured before deciding: the bag was 35% of the tile, so at 28px it was
      about 10px of green in a white square.
    - the S is painted white explicitly, from the same path the app uses for it, because without the backdrop
      there is nothing white behind it.
54. The frame is the bag's own bounds, so the mark fills the 28px slot instead of floating in padding. Every
    path, every coordinate is the app's.

Frames of all three states were captured before choosing: the file as it arrived (white chip), the file with
just the backdrop removed (dark S on green), and the shipped one (green bag, white S). The shipped one is the
only one that is a bag with a white S on the rail, which is what he asked for.

55. The tab icons are re-rendered from the shipped file at 16, 32 and 180. 32 and 180 carry the letter; 16 drops
    the white S, because at that size the letter is mush and the bag still reads.

## Fiftieth: one flat green
He decided: one flat bag, #95BF47, white S, no second green.

56. The darker side is gone from the site mark. The file carries exactly two fills now, #95BF47 and #FFFFFF, with
    the app's bag geometry and the white S unchanged. Checked by reading the file's fills, not by looking at the
    picture: two of them.
57. The tab icons are re-rendered from it, so the shade is gone there too. The 16 still carries the bag without
    the letter, which he confirmed he wants kept: at 16px a white S on green is mush.

What a flat fill costs, said plainly: the handle and the body are now the same green, so the bag reads as one
solid shape rather than a bag with a lit side. On the dark rail it still reads as a bag because the white S sits
in it. That is the trade he chose.

## The range strip on Analytics said three things that were not the range
The card is titled "Last 30 days", but one cell was labelled "Orders with items" and printed a count of
days, and the last cell was "Units sold" pulled from the all-time top-products list. Both now describe the
range picked above them: Best day, Average day, Days with a sale.

Average day first came out as "Rs 679.60". The house rule is whole rupees, so it rounds to the rupee
before formatting: Rs 680. Checked on the rendered page, not in the source.

## The store card said Live and "not published yet" at the same time
On Home the card carried a green Live badge and, two lines down, "Your shop page is not published yet".
Both were hardcoded. They are now read from the store's own status: published shows Live and "Live and
taking orders", paused shows Paused, anything else shows Draft. When the store is published but no link
has been assigned yet, the line says "Your shop is live. The link for it is not available here yet."
instead of claiming the shop is not published. Checked on the rendered page.

## The range switch on a phone broke its own labels
At 390 the Sales card header put "See report" and the 7 days / 30 days switch on the same line as the
title, and the switch answered by breaking "7 days" and "30 days" each onto two lines. A segmented label
now never wraps, and a card header wraps its action under the title when the two do not fit. At 1440 the
action still sits on the right of the same row, checked side by side before and after.

## Storefront on a phone had no way to jump
The rail of seven sections (Brand, Look, Store details, Order types, Categories, Payments, Share) is
hidden below lg, so on a phone the page was one long scroll with no navigation. It is now a scrollable
chip row under the head: 628px of chips in a 390px viewport, the current section drawn in ink. Checked by
tapping Share on the rendered page: it jumps to that section.

## Settings, when the plan read fails
With /lite answering 500 the plan card sat on "Status Trial", "Renews —", "Plan price —" and a receipts line
reading "loading" forever. Dashes that never fill in read as a plan with no price, not as a read that did
not happen. The card now says "The plan could not be read just now. Nothing has changed on your shop."
with a Try again, and the receipts row stops pretending to load. Checked both ways: with the read failing
and with it healthy, on the rendered page.
## Two rows both called Confirmed
Orders by status listed Confirmed twice, 4 and 1, because the two database states preparing and ready
share one word on screen while the Orders tabs already show a single Confirmed 5. The panel now groups by
the word the seller reads, in status order. Verified on the live site after deploy: Pending 2, Confirmed 5,
Shipped 1, Delivered 1, Cancelled 1, matching the tabs.

## A failed write must never read as a saved one
The read audit broke every screen's reads. This is the same treatment for the writes: each action was made
to fail with a 500 on the exact request its button sends, then the rendered screen was read to see what it
claimed and what state it was left in. Thirteen paths, all pass, all on the deployed bundle:
Confirm order from the list and from the order page, Mark packed, Mark delivered, Mark returned,
Cancel order with a reason, Save changes on a product, Delete a product, Add product, Save all on the
storefront, add a category, Change password, Mark all notifications read. In every case the screen said
"Something went wrong. Try again." and left the real state alone: order badges did not move, the product
stayed unsaved with its edit intact and the head still reading Unsaved changes, the delete and cancel
dialogs stayed open so the seller can retry, and the typed password stayed in its fields.
The demo session's own refusal reads "This is the demo shop, so changes are off. Sign in with your own shop
to make them."

Not covered, and why: the Mark shipped dialog (courier and tracking) needs an order in ready-and-delivery,
which the read-only demo shop has none of, and photo uploads (product photos, logo, hero, slides) need a
writable shop to reach at all. Both are open.

A harness note that nearly became a false bug report: the first pass showed no toast on four of these and
looked like four failures. The toast lives 3.6 seconds and the script was reading it at 4.7. Read the toast
window, not the clock.

## The courier and tracking were saved, then never shown
The ship dialog asks for a courier and a tracking number, the order carries both, and no screen showed them
again: the seller's only copy was the message he sent himself. Found on a real order in a test shop, where
the API returned courier "Delhivery" and tracking "DLV-QA-000123" on an order whose page showed neither.
The order page now has a Shipping card with both values and a Copy button on the tracking number. Checked at
1440 and 390 on a rendered order.

## What a writable shop proved that the demo could not
The demo shop refuses every write, so the failed-write audit could only test the client's failure handling.
A fresh test shop with its own login closed the gaps: product create with an uploaded photo, storefront logo,
cover photo and slideshow upload, a real cash-on-delivery order through the storefront, then confirm, pack
and ship with courier and tracking. Every one of those was reloaded before it counted, and every one survived.
Two writes were also broken on purpose in the live page by failing the request the button sends: the
storefront save and Mark delivered both said "Something went wrong. Try again." and changed nothing.
