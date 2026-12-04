# UI QA — after redesign (v1.1.0, Studio Signal)

Date: 4 Dec 2026. Captures: `design_audit/after/` (46 PNGs, 412x892 logical), contact sheets in `design_audit/contact_sheets/`. Every capture was opened and inspected, not just listed. Test suite: 29 suites green, including 320px, 1.3x text scale, edge states and the release-guard.

## Before/after summary

| Area | Before | After |
|---|---|---|
| Palette | cold white + green primary | warm canvas #F3F1EB, ink #191B1D, lime signal #D9F36A, soft status pairs |
| Home | two equal metric cards, no focal point | dark ink hero card: NET SALES overline, tabular figure, lime marker, orders + avg order |
| Bottom nav | Material indicator pill | custom bar, short lime marker over the selected tab, 11px labels |
| Orders list | one card per order | hairline-separated rows, scans faster |
| Order detail | pills floating above cards | summary card (pills, big total, date) + sections |
| Products | single-column list only | 2-col photo grid (square thumbs, stock pill), list toggle, 320px falls back to list |
| More | 13 loose cards | profile block + 4 grouped sections with overline headers |
| Analytics | metric card grid | ink summary card + metric rows + ink bar chart |
| Subscription | white plan card | ink current-plan card |
| Login | small green icon, 24px title | ink lockup with lime icon, 34px display title |
| Wizard | green progress segments | lime segments |
| Buttons | white on green | ink on lime primary, outlined ink secondary, sheets 26px radius, full-width confirm actions |
| System bars | opaque, not edge-to-edge | edge-to-edge, transparent bars, dark icons |

## Verification matrix

- Widths: 320 / 360 / 412 goldens reviewed; narrow_test renders all tabs + order/product detail at 320px with zero overflow.
- Text scale: textscale_test at 1.3x over all tabs + order detail, green. Products grid adapts tile ratio under large text.
- Edge states: empty (orders/products/home), error, loading skeleton, 320px, long text, confirm sheet, PIN settings, CSV import — all regenerated and inspected.
- Contrast: muted text #777A76 on canvas/surface, pills use deep tone on soft pair, lime carries text only in signalInk #20251A, hero text #FAF9F4 / #AFB3AC on ink.
- Touch targets: buttons 52px, nav items full-height, icon buttons 48px.
- Features: no screen, route, API call or behavior removed; all 27 pre-existing suites plus 2 new ones pass unchanged in behavior (goldens auto-update and were visually reviewed).

## Known limitations (honest)

- Goldens auto-update in this environment, so review is visual (done) rather than diff-based.
- Text scale >1.3x not tested; 1.3x is the brief's bar.
- Tablet widths rely on the same inset/token system; no dedicated tablet goldens.
- Malayalam text uses system fallback as before (Inter has no Malayalam glyphs) — unchanged from v1.0.x.
