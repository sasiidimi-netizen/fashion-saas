/** Shopmate admin: one design language with the phone app (Polaris tokens). */
export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        // Straight from the app's theme.dart: white page, hairlines, one ink.
        bg: '#FFFFFF', surface: '#FFFFFF', surface2: '#F7F7F7',
        // mut is the 12px caption colour, so it has to clear 4.5:1 on white and on #F7F7F7: #8A8A8A measured 3.45:1
        ink: '#0D0D0D', ink2: '#5E5E5E', mut: '#6E6E6E', line: '#E8E8E8', line2: '#F1F1F1',
        pri: '#0D0D0D', priHover: '#000000',
        // The mark's two greens, from the app's logo. Used by the vector itself; kept here so a future
        // screen that tints to the brand has one place to read it from.
        mark: '#95BF47', markShade: '#5E8E3E',
        ok: '#047B5D', okSoft: '#E3F1EC', warn: '#8A6116', warnSoft: '#FFF4E0',
        bad: '#C70A24', badSoft: '#FDECEE', info: '#005BD3', infoSoft: '#EAF1FF',
        rail: '#1A1A1A', railHi: '#2B2B2B', railMut: '#B5B5B5',
      },
      fontFamily: { sans: ['"Inter Variable"', 'Inter', 'system-ui', '-apple-system', 'sans-serif'] },
      // radius-200 / 300 / 400 in Polaris terms: 12 button, 16 card, 24 sheet
      borderRadius: { btn: '12px', card: '16px', sheet: '24px' },
      boxShadow: {
        card: 'none',
        pop: '0 8px 28px rgba(13,13,13,.16), 0 1px 2px rgba(13,13,13,.08)',
        inset: 'inset 0 0 0 1px #E8E8E8',
      },
      // The app's ramp (Tx in theme.dart), whole numbers only: 10 micro, 12 cap, 13 body,
      // 14 card title, 15 control, 18 section, 26 screen title, 30 hero.
      fontSize: {
        '2xs': ['12px', '16px'], xs: ['13px', '18px'], sm: ['14px', '20px'], base: ['15px', '22px'],
        lg: ['18px', '26px'], xl: ['20px', '28px'], '2xl': ['26px', '32px'], '3xl': ['30px', '36px'],
      },
      transitionTimingFunction: { out: 'cubic-bezier(.25,.46,.45,.94)' },
    },
  },
  plugins: [],
};
