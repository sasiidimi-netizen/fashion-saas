# Next run: state and next steps

Written 11 Dec 2026, after the demo restore and the dashboard rewrite.

## Where things stand

- Demo account: `uw1o5j@mail.instinct.com`, vault entry "Shopmate Demo (shopmate-app.pages.dev)". Store "Nila Studio", slug `nila-studio-f098`, public link **https://nila-studiostore.surge.sh** (the surge front name differs from the slug on purpose; never build a link from the slug).
- 10 products with photos, 7 orders across every status, all created through the real buyer checkout and the real seller status calls.
- Dashboard endpoint is now one query (`src/lite.ts` in shopmate-workers, commit `c2defa2`), verified field-for-field against the old version for every store, promoted as worker version `dbb91e5a`.
- Staging worker `shopmate-workers-stagedash` exists with no cron, same secrets, for future API diffs.
- Keep-alive: GitHub Actions every ten minutes (`.github/workflows/keepalive.yml`, commit `a8fccb1`). Cold start is the worker plus the first database connection, not a sleeping database.

## What is left

1. Compare page: remove the `/old/` iframes from `web/public/compare.html` (the old build runs its own auth on the live origin and signs the demo out). Replace them with static captures taken once from a signed-in session of the old build, then label the old side honestly, including what was not broken.
2. Rubric round 5 in `web/docs/premium-rubric.md`, with States scored on the corrected cold-start finding: fewer round trips per screen is the fix, not a keep-alive alone.
3. Port-completeness pass: list every screen and control in `simple_app/lib` against `web/src`, missing first. Raw inventory is in `web/docs/phone-app-inventory.md`.

## Tools left behind

- `/downloads/dashboard-diff-harness.ts`: runs old and new dashboard SQL against the production database for every store and diffs the JSON. Run with `npx tsx`.
- `/downloads/diffdash.mjs`: diffs production against a staging worker over HTTP for one account's stores.
- `/downloads/dashboard-rewrite-attempt1.patch`: the first attempt that broke on the translator, kept as a record of what the SQLite subset rejects.
