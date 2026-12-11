# Notifications: live, and the two things it needed

Written 11 Dec 2026. Updated the same day: the screen is live at `/notifications`.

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

Every shop on this app is a lite shop, so the module's read side was unreachable from the browser
dashboard. **Fixed:** the list, the two read flags and the prefs pair are on the allowlist now
(worker `c306f6e`, staged `84f6c749` then promoted `1c75beb0`). The buyer message templates stay off
the lite plan on purpose.

## What the screen does (ready to wire)

`web/src/pages/Notifications.tsx` + `web/src/lib/notifications.ts`:

- list grouped Today / Yesterday / date, kind icon per row, unread dot and heavier title
- All / Unread segmented filter, Refresh, Mark all read
- a row opens what it points at (order, product) and marks itself read
- a "What reaches you" card with the per-kind switches, saved through `notification-prefs`
- empty, loading and failed states
- identical rows collapse: the server keeps one row per delivery, so a retried write repeats
  the same event. Same kind, entity, words and instant is shown once.

## Verified after the promote, with a real session

- list 200, 10 rows, unread 10
- mark one read: 200, unread 10 -> 9, that row read, the other nine untouched
- prefs: `[]` -> off -> `["low_stock"]` -> on -> `[]`
- `notification-templates` still 403 `not_in_lite_plan`
- mark all read: 200, unread 0

## Duplicate rows at the write

The table had 50 rows for 10 orders: the same event rewritten to the millisecond on every retry.
`notify()` now skips an event that already produced this row for this entity - key is store, kind,
`entity_id` and the event in the title, within 24 hours. Rows with no entity are never deduped.
Proven by calling it three times with one key: 5 rows (one per member) on the first call, none after.
The 50 old rows were left in place; the screen collapses identical rows for display.

## Also fixed while here

The Storefront toggle was labelled "Tell me on WhatsApp when an order comes in". It writes
`lite_notify`, which gates the phone app's push, not a WhatsApp message. The copy now reads
"Order alerts / A ping for every new order / Alerts are off", the phone app's own words.
