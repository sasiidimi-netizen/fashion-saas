# Storefront + admin design reference (Dawn study)

Captured 2026-12-04 from the live Dawn demo store (dawn-theme-default.myshopify.com),
the Dawn open-source CSS (github.com/Shopify/dawn), two sibling free themes (Sense, Craft),
and a real Shopify admin on a free trial account. Screenshots: docs/shopify-ref/*.png.
No Shopify name, logo or trademarked assets may appear in our product; this document
records layout, spacing and type values only.

## Dawn design tokens (measured)

- Font: body and headings share one family (demo uses Assistant; we ship Inter, system fallback).
- Body: 15px, line-height ~1.5-1.8, letter-spacing 0.6px, weight 400.
- Heading scale (mobile / desktop, base font-size 62.5%):
  h0 4.0/5.2rem, h1 3.0/4.0rem, h2 2.0/2.4rem, h3 1.7/1.8rem, h4 1.5rem, h5 1.2rem.
  Heading letter-spacing = scale * 0.06rem; line-height = 1 + 0.3/scale.
- Colors (default scheme): text #121212, background #FFFFFF, background-2 #F3F3F3,
  accent-1 #121212 (buttons), accent-2 #334FB4 (sale badges, links).
- Buttons: solid black, white label, sharp corners (radius 0 in Dawn default), 4.7rem min height.
- Cards: radius 0, no border, image on light-gray placeholder (#F3F3F3), text left-aligned below.
- Page width: max 1200px content (160rem page shell), 1.5rem mobile padding, 5rem desktop.
- Breakpoints: 750px (mobile/desktop), 990px.

## Element placement (verified in screenshots)

- Announcement bar: full width, centered 1.2rem text, solid accent background, above header.
- Header mobile: hamburger left, centered logo, search + cart icons right. Sticky on scroll.
- Header desktop: logo left, nav center-left, search/account/cart icons right.
- Hero (image banner): full-bleed image, centered white heading + subtext + outline button overlaid.
- Featured collection: left-aligned h2, 2-col grid mobile / 4-col desktop, product cards.
- Product card: 1:1 or 4:5 image, "Sale" badge pill bottom-left on image (accent-2), title, then
  price row: struck compare-at left, sale price + "From" prefix for ranged prices.
- Collection page: h1 left, product count right, "Filter and sort" button row, 2-col grid,
  numbered pagination centered.
- PDP mobile: square gallery with "1 / N" pager, title, price, Color pills (rounded outline,
  selected = filled black), Size pills same, Size Guide link, full-width "Add to cart" (outline)
  and "Buy it now" (solid black), description, accordion rows (icon + label + chevron),
  Share row. Desktop: 2-col (media left, info right).
- Cart: "Your cart" h1 + "Continue shopping" link right, PRODUCT/TOTAL table header, line rows
  (thumb, title, variant, qty stepper, trash icon, line total right), Subtotal right-aligned,
  "Taxes and shipping calculated at checkout" caption, solid black "Check out" button.
- Empty cart: centered "Your cart is empty" + solid "Continue shopping" button, then
  "Have an account? Log in" block, then featured collection grid below.
- Search: inline search field under header, "N results found for 'q'", product grid,
  numbered pagination. No-results: empty message + popular items.
- Footer: menu columns (Quick links, Info), "Our mission" text block, "Subscribe to our emails"
  input with arrow submit, social icon row, country/language selectors, payment icons, copyright.
  We replace the newsletter block with store contact info (newsletter is out of scope).
- Checkout: separate minimal layout (logo top, order summary toggle, Contact / Delivery /
  Shipping method / Payment sections, blue "Pay now"), no storefront header/footer.

## Sibling themes (for our theme picker)

- Sense: pastel announcement bar (lime), rounded corners everywhere (20px+), overlapping
  hero card over image, soft cream background. -> our "Sense-inspired" soft theme.
- Craft: serif display headings, hairline dividers, muted earth palette, editorial list layout.
  -> our "Craft-inspired" editorial theme.
- Dawn: minimal, sharp, black-and-white. -> our default "Dawn-inspired" theme.

## Admin look (Polaris, measured from trial admin)

- Left nav: near-black (#1A1A1A) rail, light icons + labels, active item = dark gray pill.
- Content: white cards, 12px radius, 1px #E3E3E3 borders, 16-20px padding, generous whitespace.
- Type: 13px base, 600 weight headings, muted #6D7175 secondary text.
- Index tables: header row with sortable column labels, row hover, status badges
  (success = green pill "Active", critical = red text e.g. "0 in stock").
- Primary button: black. Page header: title left, actions right (e.g. "Add product").
- Theme editor: left panel = section tree with "Add section" per group (Header / Template /
  Footer), center = live preview, top bar = undo/redo/save + viewport toggles.
- Product editor: two-column (main form left, organization sidebar right), media upload row
  with dashed placeholders, rich-text description toolbar, price + compare-at + SKU row.
- Analytics: KPI cards row, big line chart card, breakdown tables, empty states = "No data
  for this date range" centered in card.
- Settings: two-pane (section list left, grouped cards right).
- Empty states: centered illustration + one-line description + single primary action.

## Trial account (reference only)

A Shopify free-trial store was created on the agent mailbox for admin reference captures.
3-day trial, no plan selected, no card given, nothing published. It expires on its own.
