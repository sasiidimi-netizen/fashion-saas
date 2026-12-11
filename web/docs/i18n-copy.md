# Malayalam copy pass: how to finish it

The plumbing is done and live. What is left is wording, screen by screen.

## What exists

- `web/src/lib/lang.tsx`: `LangProvider`, `useLang()`, and `t(key)`. Strings live in one map `S` as `[english, malayalam]`. `t()` reads the module-level current language, so a component that calls `useLang()` re-renders on a switch; `Shell` and `Account` do this.
- The choice persists in `localStorage` under `sm_lang`, and `document.documentElement.lang` follows it.
- Noto Sans Malayalam is bundled through `@fontsource/noto-sans-malayalam` (weights 400, 500, 600) and sits in the Tailwind `font-sans` stack after Inter, so Malayalam glyphs come from Noto and Latin stays Inter.
- Settings has the Language card. The bottom bar uses `.short` keys because Malayalam words are longer than the English ones at 390.

## Rules that came out of the first pass

1. One screen at a time, and a screen only counts as done when its body copy, status words, empty states and toasts are all Malayalam. A half-translated screen is worse than an untranslated one.
2. Check every Malayalam label for overflow in the live page (`scrollWidth > clientWidth` on the label span), not by eye. Malayalam runs longer.
3. Watch conjuncts: an extra virama after a chillu (for example `ൽ` + `്`) renders as a dotted circle. `ഉൽപ്പന്നം`, not `ഉൽ്‌പ്പന്നം`.
4. Keep the sidebar's full words and the bottom bar's short ones.

## Order

Home, then Orders, then Products, Storefront, Settings.

## Key naming

`screen.thing`: `home.salesToday`, `home.recentOrders`, `home.needsYou`, `orders.tabPending`, `products.stockNotTracked`, `common.tryAgain`. Reuse `common.*` across screens rather than making a second copy.

## Strings Home still needs

Greeting and date line, the four stat labels and their hints, the chart title and the 7/30 day toggle, recent orders card plus its table head, the empty and error states, the needs-you card and its three lines, your store card (live badge, copy field, unpublished note, edit storefront, open), top products, and the finish-setup card with its five steps. Status words (pending, confirmed, shipped, delivered, cancelled, returned) belong in `common.*` because every screen uses them.
