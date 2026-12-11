# The demo shop

A stranger can look at the whole dashboard without a password. It is one tap on the sign-in
screen, and it cannot touch anything.

## How it works

- `functions/api/demo.ts` is the only door. It signs in as the demo account with credentials
  held in the Pages environment (`DEMO_EMAIL`, `DEMO_PASSWORD`, `DEMO_STORE_ID`) and checks
  that the account really is a member of `DEMO_STORE_ID` before it hands out a session. Nothing
  in the request can choose an email, a password or a shop.
- The session carries a second cookie, `sm_demo`. `functions/api/[[path]].ts` reads it and
  refuses every write from a demo session with `403 demo_read_only`: product edits, stock,
  order status, settings, storefront changes, payment references, buyer messages. Reads pass.
  The app turns that refusal into plain words ("This is the demo shop, so changes are off"),
  and the Restock button is disabled with the same reason on it rather than failing quietly.
- The header shows a `Demo shop · read-only` marker for the whole session, on wide screens and
  above the content on a phone.
- Signing out clears the marker.

## Resetting the shop

    node scripts/demo-reset.mjs

One command. It calls `functions/api/demo-reset.ts`, which signs in as the demo account and puts
the catalogue back to its baseline: Handloom Cotton Saree sold out, Kanjivaram Silk Saree at 1,
every other product at 5. Those two keep the Needs stock card populated.

The reset route needs `DEMO_RESET_TOKEN` (a header, `x-demo-reset`) so it cannot be triggered by
a passer-by. The token is in the Pages environment and in `/downloads/keys/demo-reset.txt`.

## Things it deliberately does not do

- It does not reset orders. Those are the demo's real order history and re-creating them through
  the API is not the same thing.
- It does not reset the storefront look.
