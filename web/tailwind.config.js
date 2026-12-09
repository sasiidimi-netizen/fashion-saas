export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        ink: '#16151A', 'ink-2': '#3A3843', muted: '#6E6B78', line: '#E7E3DE', paper: '#FBFAF8', card: '#FFFFFF',
        accent: '#C4482C', 'accent-soft': '#FBEDE8',
        success: '#1F7A4D', 'success-soft': '#E7F4EC', warn: '#A85B00', 'warn-soft': '#FDF1E0',
        danger: '#B3261E', 'danger-soft': '#FBEAE9', info: '#1D4ED8', 'info-soft': '#E8EEFB',
      },
      fontFamily: { sans: ['"Inter Variable"', 'Inter', 'system-ui', 'sans-serif'], display: ['"Instrument Serif"', 'Georgia', 'serif'] },
      borderRadius: { md: '8px', lg: '12px', xl: '16px' },
      boxShadow: { pop: '0 1px 2px rgba(22,21,26,.06), 0 8px 24px rgba(22,21,26,.06)' },
    },
  },
  plugins: [],
};
