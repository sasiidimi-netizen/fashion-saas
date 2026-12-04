# Design tokens — Studio Signal

Single source of truth: `lib/theme.dart` (class `T`) + shared components in `lib/ui.dart`. Screens must reference tokens, never hardcode colors/radii.

## Color roles

| Token | Value | Role |
|---|---|---|
| canvas | #F3F1EB | app background |
| surface | #FFFDF8 | cards, sheets, inputs |
| surfaceSoft | #EAE7DF | placeholders, subtle fills, track |
| ink | #191B1D | primary text, dark hero surface, default icon color |
| inkSoft | #34383B | secondary headings/controls |
| muted | #777A76 | supporting text |
| mutedLight | #9A9C96 | disabled/placeholder text |
| line | #E1DED6 | 1 px hairline borders/dividers |
| signal | #D9F36A | lime signature: selected tab, primary confirm, progress, small highlights |
| signalInk | #20251A | text/icons on lime |
| lavender | #DAD4FF | one secondary accent block per screen |
| blue | #5E77E8 | info/link accent (mutually exclusive with lavender per screen) |
| success / successSoft | #267A52 / #E4F2E9 | paid, delivered, in stock, done |
| warning / warningSoft | #A96B16 / #FBF0D9 | pending, low stock, expiring |
| danger / dangerSoft | #C3443D / #F9E9E6 | failed, cancelled, overdue, delete |
| info / infoSoft | #356E9C / #E8F0F6 | neutral notices |

Primary buttons: signal background + signalInk text. Secondary: outlined on surface with ink text. Destructive: outlined danger (delete) or filled danger only for irreversible confirms.

## Type scale (Inter)

| Style | px / weight / spacing | Use |
|---|---|---|
| display | 34 / 700 / tabular figs | hero figures |
| title | 26 / 700 | page titles |
| section | 18 / 700 | section headers |
| cardTitle | 16 / 700 | row/card titles |
| bodyStrong | 15 / 600 | emphasized body |
| body | 15 / 500 | body text |
| bodySmall | 13 / 500 | supporting text |
| label | 12 / 700, +0.4 ls | chips, pills |
| overline | 11 / 700, +1.2 ls, ALL CAPS | micro labels |
| button | 15 / 700 | buttons |

Line heights ≈ 1.25 for headings, 1.4 body. Every compared figure uses `fontFeatures: [FontFeature.tabularFigures()]`.

## Spacing rhythm

8 px base: 4, 8, 12, 16, 20, 24, 32, 40, 48. Screen inset 20 px horizontal. Card padding 16–20. Sections separated by 24–32. Lists: hairline separators, rows 64–80 px tall.

## Radius / border / shadow

Hero card 22–24, standard card 16–18, sheet top 26, input/button 12, chip/pill 9–11, thumbnail 10–12. Cards: 1 px `line` border, no elevation shadow (or a single very soft 4% ink blur-16 shadow on hero only). Sheets: rounded top 26, drag handle.

## Iconography

Material Symbols rounded, outlined: 20 px in rows, 24 px in nav. Status icons always paired with text.

## Touch / motion / accessibility

Touch targets 44–48 px min. Motion: 150–250 ms, ease-out; tab switches crossfade+slide, sheets slide, success checkmark scale-in. No parallax, no spinners-as-design. States on every control: default / pressed / disabled / loading. Text scale tested to 1.3×; widths 320 / 360 / 390 / 412–430 px + tablet.

## Do / Don't

Do: one primary action per screen; hairlines between rows; tabular figures; skeletons shaped like content; lime sparingly.
Don't: gradient buttons, purple/blue default Material look, emoji icons, fake anything, illustration soup, lime as large background outside hero/buttons, mixed corner radii.
