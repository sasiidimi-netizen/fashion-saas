/**
 * The Shopmate bag, one file for the whole product.
 *
 * The vector lives at `public/mark.svg` and this component points at it, so the mark in the rail, the mark on
 * the sign-in panel and the tab icon are all the same bytes. Nothing here is a bitmap and nothing is scaled
 * after the fact: the browser draws the vector at whatever size the screen asks for.
 *
 * The geometry is the app's own bag (its `lib/logo.dart`), bag front #95BF47, the handle in the shade #5E8E3E,
 * the S white. When the app's vector changes, that file changes and this follows.
 */
export function Mark({ size = 28, className }: { size?: number; className?: string }) {
  return <img src="/mark.svg" width={size} height={size} alt="Shopmate" decoding="async" className={className} />;
}
