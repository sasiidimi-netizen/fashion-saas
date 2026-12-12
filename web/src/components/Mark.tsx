/**
 * The Shopmate mark: one green tile, one white S, drawn as vector.
 *
 * Two colours only, the shape and the lettering unchanged. Vector because a mark is the one thing on the page
 * that gets drawn at every size (28 in the rail, 20 on a phone header, 16 in a browser tab), and a bitmap
 * scaled down is the first thing that looks soft.
 */
export function Mark({ size = 28, className }: { size?: number; className?: string }) {
  return (
    <svg width={size} height={size} viewBox="0 0 28 28" role="img" aria-label="Shopmate" className={className}>
      <rect width="28" height="28" rx="8" fill="#008060" />
      <text
        x="14"
        y="14.6"
        textAnchor="middle"
        dominantBaseline="middle"
        fontFamily='"Inter Variable", Inter, system-ui, -apple-system, sans-serif'
        fontWeight="700"
        fontSize="13.5"
        fill="#FFFFFF"
      >S</text>
    </svg>
  );
}
