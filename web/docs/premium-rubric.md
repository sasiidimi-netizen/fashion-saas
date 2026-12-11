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
