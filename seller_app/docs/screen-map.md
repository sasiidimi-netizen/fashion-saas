# Screen map — redesign coverage

Every existing screen is accounted for: **redesign** (composition + styles change) or **retained** (already conforms; token restyle only). No screen is dropped.

| Screen | Decision | Notes |
|---|---|---|
| App shell + bottom nav | redesign | 5 tabs Home/Orders/Products/Store/More; ink icons, lime selected indicator, edge-to-edge, labels 11 px |
| Login (auth) | redesign | brand lockup, editorial title, full-width signal primary button, quiet support row |
| Create-store wizard | redesign | progress steps on canvas, single-column steps, sticky next |
| Home/dashboard | redesign | dark ink hero card (period sales, supporting stats, CTA), Today/7d/30d segmented, needs-attention rows, recent orders hairline list, quick actions |
| Setup wizard (empty store) | redesign | progress block (lavender allowed here), checklist rows, CTA |
| Orders list | redesign | filter chips, hairline row anatomy (buyer, id, time, status pill, amount), pinned filter header |
| Order detail | redesign | summary card, items list, timeline, customer block, status actions per state |
| Products list | redesign | 2-col grid at ≥360 px, single-column list at 320 px + as toggle; thumb 4:5, stock pill, quick edit |
| Product detail | redesign | image rail, price/stock summary, variants section, actions |
| New/edit product | redesign | FormPage sections, image uploader grid, variant editor, sticky save |
| Store tab | redesign | preview card, store link row, share actions, status + pause/announcement |
| More hub | redesign | seller/store profile block, grouped compact rows, settings/help/footer version |
| Branding | redesign | swatch grid, banner upload, live preview card |
| Categories + detail | redesign | hairline rows, product counts, add sheet |
| Coupons + form | redesign | code chips, active/expired pills, form with sticky save |
| Customers + detail | redesign | search row, hairline rows, order history |
| Inventory + ledger | redesign | low-stock warning section, tabular stock figures |
| Analytics | redesign | period segmented, dark summary card, metric rows, bar chart on canvas |
| Notifications | redesign | grouped by day, unread marker, type icons |
| Settings hub + shipping | redesign | grouped rows, radio rows, toggle rows, destructive zone |
| Team + invite | redesign | member rows with role pills, invite sheet |
| Subscription | redesign | current plan card (ink), fee breakdown tabular, upgrade options |
| Returns + detail | redesign | status pills, refund timeline |
| Help + ticket | redesign | FAQ rows, contact card, thread bubbles |
| CSV import | redesign | step rows, file pick, result summary |

Cross-cutting: confirmSheet (26 px radius), EmptyState/ErrorState (icon, title, guidance, one CTA), skeletons shaped like content, offline/error guards — all restyled to tokens.
