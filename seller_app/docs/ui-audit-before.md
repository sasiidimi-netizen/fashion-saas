# UI audit — before redesign (v1.0.1)

Baseline captures: `design_audit/before/` (46 PNGs, 412×892 logical px plus edge states), regenerated from the golden-test fixtures on 4 Dec 2026. All screens render against the same demo store (Mundakkal Threads). Screenshots were opened and inspected, not just listed.

## Screen inventory (route → widget)

| ID | Screen | Widget | Entry |
|---|---|---|---|
| 01 | Login | LoginScreen (auth.dart) | logged-out start |
| 02 | Create store wizard | CreateStoreScreen | after register |
| 03 | Home/dashboard | HomeTab via AppShell | tab 0 |
| 04 | Setup wizard (new store) | wizard inside AppShell | empty store |
| 05 | Orders list | OrdersTab | tab 1 |
| 06 | Order detail | OrderScreen | order row |
| 07 | Products list | ProductsTab | tab 2 |
| 08 | Product detail | ProductScreen | product row |
| 09 | Store tab | StoreTab | tab 3 |
| 10 | More hub | MoreTab | tab 4 |
| — | Branding/appearance | BrandingScreen (branding.dart) | More → Storefront |
| — | Categories & collections | CategoriesScreen | More |
| — | Collection detail | CollectionDetailScreen | row |
| — | Coupons + form | CouponsScreen, CouponFormScreen | More |
| — | Customers + detail | CustomersScreen, CustomerScreen | More |
| — | Inventory + ledger | InventoryScreen, LedgerScreen | More / variant row |
| — | Analytics | AnalyticsScreen | More |
| — | Notifications | NotificationsScreen | Home bell / More |
| — | Settings hub + shipping | SettingsHubScreen, SettingsScreen | More |
| — | Team + invite | TeamScreen | More |
| — | Subscription | SubscriptionScreen | More |
| — | Returns + detail | ReturnsScreen, ReturnScreen | More |
| — | Help + ticket | HelpScreen, TicketScreen | More |
| — | New/edit product | NewProductScreen, EditProductScreen | Products |
| — | Variants/related | part of ProductScreen | product |
| — | CSV import | ImportCsvScreen | Products toolbar |

## Current visual summary

Warm-white Material 3 theme (green #245B4A primary, white cards, 14 px card radius, Inter). Screens are functional and consistent, but the identity reads as a generic admin template: every section is a white bordered card on a near-white background, one small green accent, no editorial composition, no focal hero, uniform visual weight everywhere.

## Critique by area (scores 1–10: hierarchy / spacing / type / contrast / consistency / clarity / responsive)

- Home (03): 4/6/6/6/7/6/6. Metric tiles are equal-weight cards — no focal point. No date segmentation in the header composition. Action-needed rows are plain. This is the flagship screen and currently the plainest.
- Orders list (05): 5/6/6/6/7/7/7. Rows are full cards; hairline list would scan better. Filter chips fine.
- Order detail (06): 5/6/6/6/7/7/6. Long uniform card stack; weak section rhythm; timeline plain.
- Products (07): 5/6/6/6/7/7/6. Single-column list only; photography small (56 px). Brief asks for 2-col grid where viable.
- Product detail (08): 5/6/6/6/7/7/6. Images small; variant rows cramped (one real 320 px overflow was found and fixed in v1.0.x).
- Store tab (09): 6/6/6/6/7/7/7. Decent; link row and share actions fine.
- More (10): 6/6/6/6/7/7/7. One large card per row — brief asks for grouped compact rows with a profile block.
- Auth (01): 5/6/6/6/6/6/7. Plain centered card; no brand lockup or editorial title.
- Wizard (02/04): 6/6/6/6/7/7/6. Step header good; surfaces flat.
- Branding: 5/6/6/6/7/7/6. Works; swatches fine; no live preview composition.
- Settings/team/subscription/help/coupons/customers/analytics/notifications/inventory/returns: 5–6 across the board; consistent but template-like.

## Inconsistencies

- Some lists use cards-per-row (orders), others hairline rows (more hub).
- Pills/badges consistent; button hierarchy inconsistent (publish vs unpublish vs pause on Store tab).
- Page headers vary: some large title inside body, some AppBar title.

## Edge/system-bar issues

- App is not edge-to-edge aware (no SystemUiOverlayStyle management, status bar contrast not set per surface). Scaffold background does not extend behind system bars deliberately.
- Bottom nav height 68 px, Material indicator pill (green tint) — fine but generic.

## Accessibility

- Contrast mostly OK (muted text darkened earlier). Icon-only buttons mostly have tooltips. Status always text+icon. Touch targets ≥48 px on primary controls. Text-scale above ~1.2 untested until now (320 px tests added in v1.0.x).

## Keep (already good)

- Pill semantics + fulfilment/payment split, PhotoThumb with reserved aspect + placeholder, FormPage sticky action, guard/toast error handling, skeleton loaders shaped like rows.

## Technical risks for the redesign

- Golden tests auto-update in this environment: every visual change must be reviewed by opening the regenerated PNGs.
- 20 screen files share T.* tokens and ui.dart components — token-level changes propagate; per-screen composition changes are the real work.
- FilledButton foreground flips from white-on-green to ink-on-lime: any hardcoded white spinner/text inside buttons must follow the theme (found: store_tab busy spinner uses Colors.white — must become signalInk).
