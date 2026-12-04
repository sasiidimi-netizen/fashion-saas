// Homepage sections engine: an ordered list of typed, individually configurable
// sections the seller edits in the app's theme editor. Rendering mirrors the
// Dawn section model (image banner, featured collection, rich text, image with
// text); layout values only, no third-party assets.
import { z } from 'zod';

export const SECTION_TYPES = ['hero_banner', 'categories', 'featured_products', 'about', 'rich_text', 'image_with_text'] as const;
export type SectionType = (typeof SECTION_TYPES)[number];

const link = z.string().max(200).regex(/^(\/|https:\/\/)/, 'links must start with / or https://').optional();
const base = { id: z.string().min(1).max(40), enabled: z.boolean().default(true) };

export const sectionSchema = z.discriminatedUnion('type', [
  z.object({ ...base, type: z.literal('hero_banner'), settings: z.object({
    heading: z.string().max(80).optional(), subtext: z.string().max(200).optional(),
    image_url: z.string().max(500).nullish(), button_label: z.string().max(30).optional(), button_link: link,
  }).strict() }),
  z.object({ ...base, type: z.literal('categories'), settings: z.object({ heading: z.string().max(60).optional() }).strict() }),
  z.object({ ...base, type: z.literal('featured_products'), settings: z.object({
    heading: z.string().max(60).optional(), count: z.number().int().min(2).max(24).optional(),
  }).strict() }),
  z.object({ ...base, type: z.literal('about'), settings: z.object({ heading: z.string().max(80).optional(), show_read_more: z.boolean().optional() }).strict() }),
  z.object({ ...base, type: z.literal('rich_text'), settings: z.object({
    heading: z.string().max(80).optional(), text: z.string().max(2000),
  }).strict() }),
  z.object({ ...base, type: z.literal('image_with_text'), settings: z.object({
    image_url: z.string().max(500).nullish(), heading: z.string().max(80).optional(), text: z.string().max(2000),
    button_label: z.string().max(30).optional(), button_link: link, layout: z.enum(['left', 'right']).optional(),
  }).strict() }),
]);
export const sectionsSchema = z.array(sectionSchema).max(20);
export type Section = z.infer<typeof sectionSchema>;

// Human-readable names for the app section picker.
export const SECTION_INFO: Record<SectionType, { name: string; blurb: string }> = {
  hero_banner: { name: 'Image banner', blurb: 'Large photo or colour block with a heading and button.' },
  categories: { name: 'Category list', blurb: 'Pill links to each category.' },
  featured_products: { name: 'Featured products', blurb: 'Grid of your latest products.' },
  about: { name: 'About the store', blurb: 'Your About text with a read-more link.' },
  rich_text: { name: 'Rich text', blurb: 'A heading and a paragraph of free text.' },
  image_with_text: { name: 'Image with text', blurb: 'Photo beside a heading, text and optional button.' },
};

export const defaultSettings = (type: SectionType): Record<string, unknown> => {
  switch (type) {
    case 'hero_banner': return { heading: '', subtext: '', image_url: null, button_label: 'Shop now', button_link: '/shop' };
    case 'categories': return {};
    case 'featured_products': return { heading: 'New arrivals', count: 8 };
    case 'about': return { show_read_more: true };
    case 'rich_text': return { heading: '', text: '' };
    case 'image_with_text': return { image_url: null, heading: '', text: '', button_label: '', button_link: '/shop', layout: 'left' };
  }
};

// Lossless bridge: a store with no saved sections gets sections derived from the
// legacy branding fields, in home_layout order (with missing keys appended in the
// default order, the same rule the fixed renderer used).
export function deriveSections(store: { home_layout: string[] | null }): { type: SectionType }[] {
  const KEY: Record<string, SectionType> = { hero: 'hero_banner', categories: 'categories', new_arrivals: 'featured_products', about: 'about' };
  const order = [...new Set([...(Array.isArray(store.home_layout) ? store.home_layout : []), 'hero', 'categories', 'new_arrivals', 'about'])];
  return order.filter((k) => k in KEY).map((k) => ({ type: KEY[k]! }));
}

export function sectionsFor(store: { sections: unknown; home_layout: string[] | null }): Section[] {
  if (Array.isArray(store.sections)) {
    const parsed = sectionsSchema.safeParse(store.sections);
    if (parsed.success) return parsed.data;
  }
  return deriveSections(store).map((d, i) => ({ id: `s${i + 1}`, type: d.type, enabled: true, settings: defaultSettings(d.type) })) as Section[];
}
