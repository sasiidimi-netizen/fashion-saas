# Browser app vs phone app (`simple_app`)

Rule being applied: nothing in the browser that the phone app does not have
(user, Dec 10 19:07 and 19:08, restated 10:03 after Opening hours was wrongly restored).

## Removed (deployed 2026-12-11, commit `047d368`)

| Removed | Why |
|---|---|
| Opening hours: card, day rows, `DAYS` const, state, `setDay`, and `hours` in the save payload | The phone app has no hours anywhere. It has one Open/Closed switch (`paused`). The payload carried a field with no editor, which is a frozen field |
| Typeface picker (Modern/Classic/Friendly/Elegant/Bold) and `font` in the save payload | The phone app never reads or sends `font`. Its look is the brand colour only (`brand_color`, "Edit look") |

## Verified present in the phone app (keep)

Pause store (`paused`), order notifications (`notify`), pickup and delivery switches, delivery areas,
categories, accent colour (`brand_color`), tagline, about, instagram, address, returns, footer note,
payment note (`pay_note`), slideshow, logo, cover photo, share link and WhatsApp, "Preview" (the phone
app's "See my store"), Products List/Grid (the phone app has both a `GridView` and a `ListView`), and
the six order status groups (`groupOf()`: new, confirmed, shipped, delivered, cancelled, returned,
which is what the browser's seven tabs including "All" show).

## Browser-only, removed on the user's ruling (2026-12-11)

1. **Header "N to do" pill. Removed.** The same fact is counted three times: this pill, Home's "Needs you",
   and the Orders badge in the rail. The phone app counts it once, on the Orders tab. Recommend remove.
2. **Global QuickSearch (⌘K) in the header. Removed.** The phone app has search on Products only, no global
   search. Recommend remove unless it is wanted as a web affordance.
3. **Products "VIEWS 7D" column. Removed.** The phone app tracks no views and the column reads 0 on every row.
   Recommend remove.
4. **Account "Plan history". Removed.** The phone app's Settings shows the current plan and the danger zone,
   no plan history. Verify what the endpoint returns, then remove or keep.
5. **Order status colours (a defect, not an extra). Fixed:** The browser paints Confirmed and Shipped the
   same blue. The phone app uses `#047B5D` green for confirmed, `#00527C` blue for shipped, `#5E4200`
   amber for new and returned, `#8E0B21` red for cancelled (`orders.dart` `_chipCol`). the browser now uses it.

## Gap in the other direction (phone has it, browser lacks it)

- **QR code** with Download and Share (`qr.dart`). The browser Share card has copy link and WhatsApp
  only. Add the QR to match.

## Not audited yet

Browser Settings screen against `settings.dart` sections, order detail actions, product editor fields.
Next pass.
