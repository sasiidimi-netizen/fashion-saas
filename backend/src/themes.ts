// Storefront themes. Each theme is a set of CSS variable overrides applied on top of
// the base storefront stylesheet (storefront.ts CSS). Values are measured from the
// public Dawn/Sense/Craft theme demos; see docs/design-reference-shopify.md.
// Only layout and token values are mirrored - no third-party assets, names or logos.

export type ThemeDef = {
  id: string;
  name: string;
  blurb: string;
  swatch: string; // representative color for the picker
  vars: Record<string, string>; // CSS custom property overrides
};

const INTER = 'Inter,system-ui,-apple-system,"Segoe UI",Roboto,"Noto Sans Malayalam",sans-serif';
const SERIF = 'Georgia,"Times New Roman","Noto Serif Malayalam",serif';

// Dawn-style default: minimal, sharp corners, black buttons, gray image placeholders,
// blue sale badges. Values from the Dawn demo + base.css (see design reference).
const dawn: ThemeDef = {
  id: 'dawn',
  name: 'Signal',
  blurb: 'Clean and minimal. Sharp edges, bold black buttons, product photos first.',
  swatch: '#121212',
  vars: {
    '--canvas': '#FFFFFF', '--surface': '#FFFFFF', '--ink': '#121212', '--mut': '#6E6E6E',
    '--line': '#E8E8E8', '--pri': '#121212', '--tint': '#F3F3F3', '--sand': '#334FB4',
    '--err': '#B3261E', '--ok': '#1E7B4F', '--r': '0px', '--fhead': INTER,
  },
};

// Sense-style: soft cream canvas, large radii, lime accent, dark navy buttons.
const sense: ThemeDef = {
  id: 'sense',
  name: 'Soft',
  blurb: 'Warm and friendly. Rounded cards, cream background, fresh lime accents.',
  swatch: '#D9F36A',
  vars: {
    '--canvas': '#F7F5EF', '--surface': '#FFFFFF', '--ink': '#20242B', '--mut': '#6B6E66',
    '--line': '#E4E1D8', '--pri': '#232B38', '--tint': '#EFEDE4', '--sand': '#9BC53D',
    '--err': '#B3261E', '--ok': '#2E7D4F', '--r': '20px', '--fhead': INTER,
  },
};

// Craft-style: editorial serif headings, hairline borders, muted earth palette.
const craft: ThemeDef = {
  id: 'craft',
  name: 'Editorial',
  blurb: 'Quiet and editorial. Serif headlines, hairline rules, earthy tones.',
  swatch: '#3A4A3F',
  vars: {
    '--canvas': '#F5F2EC', '--surface': '#FDFCF9', '--ink': '#2B2A27', '--mut': '#74716A',
    '--line': '#DDD8CE', '--pri': '#3A4A3F', '--tint': '#EAE6DC', '--sand': '#A96B16',
    '--err': '#B3261E', '--ok': '#2E7D4F', '--r': '2px', '--fhead': SERIF,
  },
};

// The pre-theme look, kept so existing stores change only when the seller switches.
const classic: ThemeDef = {
  id: 'classic',
  name: 'Classic',
  blurb: 'The original store look: forest green, rounded corners.',
  swatch: '#245B4A',
  vars: {}, // base stylesheet defaults
};

export const THEMES: ThemeDef[] = [dawn, sense, craft, classic];
export const themeById = (id: string | null | undefined): ThemeDef => THEMES.find((t) => t.id === id) ?? classic;

// Inline :root override block for a store's chosen theme. The seller's brand_color,
// when set and dark enough for white text, still wins for --pri/--tint (existing rule).
export function themeCss(theme: ThemeDef): string {
  const entries = Object.entries(theme.vars).map(([k, v]) => `${k}:${v}`).join(';');
  return entries ? `:root{${entries}}` : '';
}
