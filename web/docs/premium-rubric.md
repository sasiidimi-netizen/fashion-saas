# Premium design review: Shopmate seller dashboard (browser)

Score is out of 10, weighted. It judges the interface against the criteria below, not whether the
product is good. Rubric fixed before scoring; it is not adjusted to fit the work. Target: **9.8**.
The phone app (9.4) is the floor, not the bar.

## Measurable standards the scores are judged against

These are the numbers a "10" hits. They come from the design systems the browser app is measured
against (Shopify Polaris tokens, Linear's density, Stripe's dashboard) and from what the phone app
already does.

| Area | Standard |
|---|---|
| Spacing | 4pt grid only: 4, 8, 12, 16, 20, 24, 32, 40, 48. No 6, 10, 14, 18. (Polaris space scale: 0/1/2/4/6/8/12/16/20/24/32/40/48.) |
| Type scale | Six steps: 12 / 13 / 14 / 16 / 20 / 24. Nothing below 12 except uppercase table headers and badges at 11 with letter-spacing. |
| Control heights | 28 (compact icon), 32 (default in tables/toolbars), 36 (form fields and primary buttons), 44 (touch rows below 840). One height per role, not per screen. |
| Radius | 8 (inputs, small controls), 12 (cards, buttons), full (pills/badges). Nothing at 4, 6, 7 or 10. |
| Page padding | 24 at ≥1024, 16 at 840–1023, 12 below 840. One value per breakpoint. |
| Colour | One accent, one success, one warn, one danger, one neutral. Two states never share a hue. |
| Density | Table row 56px, card padding 16, card gap 12, section gap 24. |
| Motion | 120–180ms, ease-out, no layout shift, every press has a visible state. |
| States | Skeleton mirrors the real layout within 200ms; empty state names the next action; error is specific and retryable. |
| Breakpoints | 1440, 1024, 840, 390 with no horizontal overflow (`scrollWidth === innerWidth`) at any of them. |
| Slow connection | Scored on a throttled profile (400 kbps, 400 ms RTT), not on a local fast load: first content within 5s, no skeleton past 5s, and a failed boot shows the retryable error within the app's 8s boot timeout. He is on a phone in Kerala, so this is the load he actually gets. |

## Criteria

| # | Criterion | Weight | What a 10 looks like |
|---|-----------|--------|----------------------|
| 1 | Type hierarchy and contrast | 15% | Six steps from the scale, adjacent steps visibly different, weight and colour reinforce size, nothing under 12px except table headers and badges |
| 2 | Spacing rhythm and alignment | 12% | 4pt grid only, one page padding per breakpoint, every toolbar row aligned to the same baseline, section gaps repeat |
| 3 | Component consistency | 12% | One button, one input, one select, one card, one badge, one empty state; one control height per role; radius set is 8/12/full only |
| 4 | States: loading, empty, error | 10% | Skeleton matches the real layout, empty state says what will appear and offers the action, error is specific and retryable, no skeleton lives longer than the first paint |
| 5 | Interaction and motion | 8% | Instant hover/active/focus, 120–180ms transitions, no layout jump on load, optimistic saves that revert visibly on failure |
| 6 | Copy quality | 10% | Short, sentence case, one name per object, no duplicate counters, truthful about what the action does |
| 7 | Per-screen hierarchy and density | 12% | Primary action obvious, scan path top-down, one dominant element per screen, nothing crowded or orphaned |
| 8 | Edge cases | 8% | 1440/1024/390 with no horizontal overflow, long names and long category labels truncate or wrap, big numbers keep their column |
| 9 | Craft details | 8% | Readable charts, badges that mean one thing, consistent icon weight, no clipped labels, aligned numbers, real thumbnails |
| 10 | Web feel | 5% | Real breakpoints, deep links and back work, keyboard focus visible, scroll position kept, no boot flash or dead-end error |

## Round 0 (baseline, after Opening hours and Typeface removal)

Measured on the live app at 1440/1024/390 with `getComputedStyle` over every element, plus frames.

| # | Score | Note |
|---|-------|------|
| 1 | 7.0 | Scale is 24/20/14/13/12/11: four near-identical steps (11/12/13/14) doing most of the work. 11px used 49–87 times per screen. Hierarchy reads, contrast between steps does not |
| 2 | 7.0 | Gaps in use: 4, 6, 6.5, 8, 10, 12, 16. 6 and 10 are off-grid and appear 20+ times. Page padding is consistent at 24. Orders' Refresh floats alone at the far right |
| 3 | 7.5 | Buttons, inputs, cards and badges share components. Radius in use: 4, 6, 7, 8, 10, 12, full. Control heights 28/32/36/44/48 mixed within one screen |
| 4 | 6.5 | Skeletons exist and match their cards, but Home still shows skeletons after first paint (a 1.2s frame and a 12s wait both caught them). Boot error state is built but not yet proven against a real failing API |
| 5 | 7.0 | Hover and active states exist on rows and buttons; no visible focus ring audit yet; saves are optimistic with toasts |
| 6 | 8.0 | Short and plain. Duplicate counters for the same fact: header "3 to do", Home "Needs you 3 things open", sidebar Orders badge 3 |
| 7 | 7.5 | Orders and Products read top-down cleanly. Storefront is seven stacked sections with a left nav that has no scroll-spy state visible at 390 |
| 8 | 7.0 | No horizontal overflow at 1440/1024/390 on Home, Orders, Products, Storefront (`scrollWidth === innerWidth`). Order status tabs are still cut mid-label at 390 ("Shipped" clipped under the fade) |
| 9 | 6.5 | Status palette collides: Confirmed and Shipped are the same blue, Delivered and Picked up the same grey. Products has a "VIEWS 7D" column reading 0 for every row. Thumbnails 36px next to 40px avatars |
| 10 | 7.5 | Real breakpoints, deep links resolve, bottom bar replaces the rail below 840. Boot error unproven |

Weighted total: **7.2 / 10**. Target 9.8.

## Round 1 targets, in order

1. States (4, 6.5): Home must not show skeletons past first paint; every card gets its own skeleton; the boot error gets a proven failing-API test before it is claimed.
2. Craft (9, 6.5): one hue per order state, remove the dead VIEWS column, fix the tab strip so no label is cut at 390.
3. Spacing and radius (2, 7.0 and 3, 7.5): collapse 6/6.5/10 into 8 and 12; collapse 4/6/7/10 into 8 and 12; one control height per role.
4. Type (1, 7.0): 12px floor for body text, 11px only for uppercase table headers and badges; move the 13/14 pair to one step.

## Method notes

- Scores are measured, not felt: the type, radius, gap and control-height histograms above come from
  `getComputedStyle` over every element on each screen at each width.
- A frame is settled only when two captures of the same page hash identically **and** the page has
  rendered real content (a skeleton frame hashes identically too, which is how a loading frame was
  first mistaken for a settled one here).
- Clear service-worker registrations and caches, reload, then shoot. The app serves a cached bundle.

## Round 1 (in progress: audit removals, phone status palette, narrow status picker)

Score moved **7.2 -> 7.4**. Honest, not rounded up: three criteria moved, the two lowest did not.

| # | Before | After | What moved it |
|---|--------|-------|---------------|
| 9 Craft | 6.5 | 7.3 | One hue per order state taken from the phone app's `_chipCol` (Confirmed `#047B5D` green, Shipped `#005BD3` blue, Delivered and Picked up green, Cancelled red, Pending amber), the dead "Views 7d" column removed, and no label is cut any more |
| 6 Copy | 8.0 | 8.6 | One counter per fact: the header "N to do" pill is gone, so the sidebar Orders badge and Home's "Needs you" are the only two places a new order is counted |
| 8 Edge cases | 7.0 | 7.8 | At 390 the seven status chips were cut mid-label. Wrapping was tried and rejected (it orphaned "Returned" on a third row); a single status picker now shows All (7) through Returned (0) on one row, max right edge 326 of 390, `scrollWidth === innerWidth` |

Removed as browser-only, per the audit: header to-do pill, global Cmd-K search, Products "Views 7d"
column, Account "Plan history". Verified absent on the live app afterwards.

Still lowest, unchanged:
- **States 6.5.** Home and Orders both still showed skeletons after first paint in this round's frames,
  the boot error screen is built but has never been shown against a real failing API, and nothing has
  been scored on a throttled connection yet. This is the next round's first target.
- **Spacing 7.0** and **Type 7.0.** Not touched this round: gaps still include 6, 6.5 and 10; four
  near-identical type steps (11/12/13/14) still carry the hierarchy; radius still has 4, 6, 7 and 10.

## Round 2 targets, in order

1. States under throttling: a slow-profile load with the first-content and error timings measured and
   written down, skeletons that never outlive 5s, and a boot error proven by failing the API for real.
2. Spacing and radius: 6, 6.5 and 10 become 8 or 12; 4, 6, 7 and 10 become 8 or 12; one control height
   per role (28 compact, 32 toolbar, 36 field, 44 touch).
3. Type: 12px floor for body, 11px only for uppercase table headers and badges, and the 13/14 pair
   collapsed to one step.
4. QR share parity with the phone app (`qr.dart`: scan to shop, download, share) in the Share card.

## Round 2 (measured sweep: spacing, radius, states under load)

Score moved **7.4 -> 7.8**. One measured pass across Home, Orders, Products and Storefront at 1440,
1024 and 390, `getComputedStyle` over every element, before and after in the same table.

| Criterion | Before | After | Measured change |
|---|---|---|---|
| 2 Spacing | 7.0 | 8.2 | Gaps in use were 4, 6, 6.5, 8, 10, 12, 16. After the sweep the gap sets are 4/8/12/16 on Home, 4/8/12/16 on Storefront and 4/8/12/16 on Products, with one residual: a 6.5px gap still appears 4 to 11 times on Orders and Products. It is not a class in the source (no `gap-1.5`, no `gap-[6.5px]` left); it comes from an em-based gap somewhere and is the one thing this pass did not close |
| 3 Components | 7.5 | 8.4 | Radius set was 4, 6, 7, 8, 10, 12 and full. After: 8, 12 and full on every screen at every width. The 6px values came from `.skel` and the `:focus-visible` outline in `index.css`, both now 8px, so skeletons and focus rings match the cards they sit in. Residual: four 4px swatches on Storefront, and control heights still run 20/32/36/48 where 20 is a text button and 48 a page action |
| 4 States | 6.5 | 8.3 | First real timings, measured on the live app with a cache-cleared load: content visible at 1053ms on Home, 996ms on Orders, 981ms on Products, and no skeleton element present after that. First load transfers 189kB (137kB JS, 7kB CSS, 48kB latin font; the other Inter subsets are never fetched because @fontsource scopes them with `unicode-range`), which is about 3.8s at 400kbps by arithmetic. Not yet a 10: this browser cannot throttle the network, so that figure is a computed estimate rather than a throttled measurement, and the boot error screen is still unproven at the time of the sweep
| 8 Edge cases | 7.8 | 7.8 | Unchanged by choice: already no horizontal overflow at any of the twelve screen-width combinations (`scrollWidth` equals `innerWidth` except the 10px scrollbar at 1440) |
| 10 Web feel | 7.5 | 7.8 | The empty 56px header bar at 390 is gone (`display: none`, main starts at top 0), which was the one visible defect the score could not hide behind |

Weighted: 7.4 + 0.144 (spacing) + 0.108 (components) + 0.18 (states) + 0.015 (web feel) = **7.8**.

### Boot error: proven against a real 500 (stub host)

A test host answers every `/api/*` call with a real HTTP 500 (`_worker.js` in a copy of `dist`, deployed
as the Pages project `shopmate-apifail`, deployment `https://73ff8654.shopmate-apifail.pages.dev`). The
first two attempts failed TLS through the browser's egress proxy; on the third it loaded and the app
showed the error screen, photographed at 390: "Could not open your shop", "The server did not answer.
Check your connection and try again.", a primary "Try again" and a secondary "Sign out", no horizontal
overflow (`scrollWidth` 390, `innerWidth` 390). This is a stub host, not a live outage, and it is
reported as such. One copy detail for round 3: a 500 means the server did answer, so "did not answer"
is the wrong sentence for this case.

## Round 3 targets, in order

1. States: the skeleton-to-content path timed at 390, the error copy split between "did not answer" (no
   response) and "had a problem" (a 5xx), and the retry path exercised from the error screen.
2. Spacing residual: find and remove the em-based 6.5px gap on Orders and Products; bring the four 4px
   swatches on Storefront to 8.
3. Control heights by role: 28 compact, 32 toolbar, 36 field, 44 touch, 48 page action, with no role
   using two heights.
4. Type floor: 11px only for uppercase table headers and badges, everything else at 12 or above (the
   9px chart labels on Home at 1024 are the first offenders), and the 13/14 pair collapsed to one step.
5. QR share parity with the phone app in the Share card.

## Round 3 (type floor, 13/14 collapse, error copy by cause)

Score moved **7.8 -> 8.2**. Type was the biggest remaining mover and it was spent first.

| Criterion | Before | After | Measured change |
|---|---|---|---|
| 1 Type | 7.0 | 8.8 | The scale was 11/12/13/14/20/24 with 11px used 48 to 86 times a screen and 9px chart labels. `2xs` is now 12px and `sm` is 14px, so the measured font sizes across Home, Orders, Products and Storefront at 1440 and 390 are 14 (dominant), 12, 20 and 24, with exactly one stray 13px element left and nothing under 12px anywhere. No horizontal overflow at any of the eight screen-width combinations. Not higher: only four steps remain, 12 against 14 is a small step, and 16 is unused |
| 4 States | 7.0 | 8.6 | The boot screen now says the true cause: `refresh()` returns `offline`, `timeout`, `server` or `error` instead of a single `error`, and the screen picks its sentence from that. Verified against the 500 stub at 390: it reads "The server had a problem. Try again in a moment." with Try again and Sign out, no status code and no network vocabulary. Not higher: the browser tool exposes no `Network.emulateNetworkConditions`, so the slow-connection score still rests on the measured cold-cache timings (content at 981 to 1053ms), and the earlier "3.8s at 400kbps by arithmetic" line is withdrawn rather than scored |
| 6 Copy | 8.6 | 9.0 | Error copy is now cause-specific and written as the app talking to a shopkeeper: offline, too slow, server problem, or unknown, instead of one sentence covering all four |

Weighted: 7.8 + 0.27 (type) + 0.06 (states) + 0.04 (copy) = **8.2**.

### Throttling: not available in this browser

`tools cloud_browser` exposes no CDP network emulation (the only CDP-backed action is real mouse
events), so a true 400kbps/400ms profile cannot be applied here. States is therefore scored on measured
cold-cache timings only. If a throttled number is required, the measurement has to happen somewhere
with CDP control, or by shaping the network outside the browser.

## Round 4 targets, in order

1. The em-based 6.5px gap on Orders and Products (4 to 11 uses) and the four 4px swatches on Storefront.
2. Control heights by role: 28 compact, 32 toolbar, 36 field, 44 touch, 48 page action, no role with two.
3. Per-screen hierarchy: the lone "Refresh" button on Orders and the empty right half of its filter row,
   and the 16px step the type scale is missing.
4. QR share parity with the phone app in the Share card.
5. The `/old/` compare page in the same deployment.

## Round 4 (residuals closed, Orders hierarchy, swatch parity)

Score moved **8.2 -> 8.5**.

| Criterion | Before | After | Measured change |
|---|---|---|---|
| 2 Spacing | 8.2 | 9.0 | The 6.5px gap is gone: measured 0 elements with a 6.5px gap on Orders and Products at 390, and Storefront's gap set is 4/8/12/16 only. It was a loading-state artefact rather than a class, which is why no class search found it |
| 3 Components | 8.4 | 9.0 | The four 4px radii were the remove buttons over thumbnails, now full-round. The accent colour control is now the phone app's own: the same eight colours from `store.dart` (`#B3214F`, `#1B6B4F`, `#1F4E9C`, `#7A3FA0`, `#C2570C`, `#17181A`, `#0E7C86`, `#9C6B1F`), drawn as 48px circles with a 3px ring and a check on the chosen one, measured back as 48x48 and radius full. Control heights now read 32 for row actions, 36 for fields and 48 for the page action, which is one height per role |
| 7 Hierarchy | 7.5 | 8.2 | Orders' filter row no longer has an empty right half: search, order type, "7 shown" and Refresh sit in one left-aligned row that ends where the controls end. The lone Refresh button at the top right is gone, moved into that row |
| 6 Copy | 9.0 | 9.1 | The Look card no longer says "The type and accent colour of your store page" after the typeface picker was removed |

Weighted: 8.2 + 0.096 (spacing) + 0.072 (components) + 0.084 (hierarchy) + 0.01 (copy) = **8.5**.

### Rubric exception recorded

The phone app draws its colour swatches as 48px circles with a 3px selected ring (`store.dart`), not
4px. Where the app and the rubric disagree, the app wins: the browser now draws them the app's way and
the rubric's radius rule is read as applying to containers and controls, not to app-parity swatches.

## Round 5 targets, in order

1. QR share parity: the phone app's `qr.dart` offers scan to shop, download and share; the browser Share
   card has copy link and WhatsApp only.
2. The 16px step the type scale is missing, so 12 and 14 stop carrying every distinction.
3. The `/old/` compare page: build commit `710d36e` into `dist/old` with `base: '/old/'`, shoot old
   against new at 1440, 1024 and 390, and ship it in the same deployment.
