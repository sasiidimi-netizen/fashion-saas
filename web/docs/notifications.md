# Notifications: what exists, and the one thing blocking the screen

Written 11 Dec 2026, after building the screen and finding the wall.

## What the worker has

`src/notifications.ts` in `shopmate-workers` is a complete module:

- `GET /v1/stores/:storeId/notifications` - the last 100 for this member, plus an unread count
- `POST /v1/stores/:storeId/notifications/:id/read` and `POST .../read-all`
- `GET` / `PUT /v1/stores/:storeId/notification-prefs` - per-kind switches, kinds in `IN_APP_KINDS`
- `GET /v1/stores/:storeId/notification-templates` and a test-send for the buyer-facing SMS copy

Rows are written by the lite paths as well: `lite.ts` calls `notify()` for a new order, a buyer
confirming and a buyer cancelling. The demo store has 50 such rows today.

## The wall

`src/lite.ts` line ~99 refuses any path outside an allowlist for a store on the lite plan:

```
if (!ALLOWED.some((r) => r.test(path))) return reply.code(403).send({ error: 'not_in_lite_plan' });
```

Measured on the deployed app, signed in as the demo owner:

```
GET /api/v1/stores/e234786e-.../notifications  ->  403 {"error":"not_in_lite_plan"}
GET /api/v1/stores/e234786e-.../notification-prefs -> 403 {"error":"not_in_lite_plan"}
```

Every shop on this app is a lite shop, so the module's read side is unreachable from the browser
dashboard. That is why `web/src/pages/Notifications.tsx` is written but not routed.

## What the screen does (ready to wire)

`web/src/pages/Notifications.tsx` + `web/src/lib/notifications.ts`:

- list grouped Today / Yesterday / date, kind icon per row, unread dot and heavier title
- All / Unread segmented filter, Refresh, Mark all read
- a row opens what it points at (order, product) and marks itself read
- a "What reaches you" card with the per-kind switches, saved through `notification-prefs`
- empty, loading and failed states
- identical rows collapse: the server keeps one row per delivery, so a retried write repeats
  the same event. Same kind, entity, words and instant is shown once.

## The small addition that unblocks it

Three read-scoped routes in the lite allowlist, each already implemented in `notifications.ts`:
`GET .../notifications`, `POST .../notifications/:id/read`, `POST .../notifications/read-all`,
and `GET`/`PUT .../notification-prefs`. They are reads plus a read-flag on the member's own rows;
nothing here touches orders, money or the storefront. Needs a worker deploy, so it goes staged
first and waits for approval, per the standing rule.

## Also fixed while here

The Storefront toggle was labelled "Tell me on WhatsApp when an order comes in". It writes
`lite_notify`, which gates the phone app's push, not a WhatsApp message. The copy now reads
"Order alerts / A ping for every new order / Alerts are off", the phone app's own words.
