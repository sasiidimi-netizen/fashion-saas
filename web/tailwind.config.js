/** Shopmate admin: one design language with the phone app (Polaris tokens). */
export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        bg: '#F1F1F1', surface: '#FFFFFF', surface2: '#FAFAFA',
        ink: '#303030', ink2: '#616161', mut: '#8A8A8A', line: '#E3E3E3', line2: '#EDEDED',
        pri: '#303030', priHover: '#1A1A1A',
        ok: '#047B5D', okSoft: '#E3F1EC', warn: '#8A6116', warnSoft: '#FFF4E0',
        bad: '#C70A24', badSoft: '#FDECEE', info: '#005BD3', infoSoft: '#EAF1FF',
        rail: '#1A1A1A', railHi: '#2B2B2B', railMut: '#B5B5B5',
      },
      fontFamily: { sans: ['"Inter Variable"', 'Inter', '"Noto Sans Malayalam"', 'system-ui', '-apple-system', 'sans-serif'] },
      borderRadius: { btn: '8px', card: '12px', sheet: '16px' },
      boxShadow: {
        card: '0 1px 0 rgba(26,26,26,.04), 0 1px 3px rgba(26,26,26,.06)',
        pop: '0 6px 24px rgba(26,26,26,.14)',
      },
      fontSize: {
        '2xs': ['12px', '16px'], xs: ['12px', '16px'], sm: ['14px', '20px'], base: ['14px', '20px'],
        lg: ['16px', '24px'], xl: ['20px', '28px'], '2xl': ['24px', '32px'], '3xl': ['30px', '36px'],
      },
    },
  },
  plugins: [],
};
