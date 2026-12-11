import { createContext, useContext, useEffect, useMemo, useState } from 'react';

export type Lang = 'en' | 'ml';
const KEY = 'sm_lang';

const S: Record<string, [string, string]> = {
  'nav.overview': ['Overview', '\u0d05\u0d35\u0d32\u0d4b\u0d15\u0d28\u0d02'],
  'nav.sell': ['Sell', '\u0d35\u0d3f\u0d7d\u0d4d\u0d2a\u0d4d\u0d2a\u0d28'],
  'nav.store': ['Store', '\u0d15\u0d1f'],
  'nav.home': ['Home', '\u0d39\u0d4b\u0d02'],
  'nav.orders': ['Orders', '\u0d13\u0d7c\u0d21\u0d31\u0d41\u0d15\u0d7e'],
  'nav.products': ['Products', '\u0d09\u0d7d\u0d2a\u0d4d\u0d2a\u0d28\u0d4d\u0d28\u0d19\u0d4d\u0d19\u0d7e'],
  'nav.storefront': ['Storefront', '\u0d15\u0d1f'],
  'nav.settings': ['Settings', '\u0d15\u0d4d\u0d30\u0d2e\u0d40\u0d15\u0d30\u0d23\u0d19\u0d4d\u0d19\u0d7e'],
  'nav.home.short': ['Home', '\u0d39\u0d4b\u0d02'],
  'nav.orders.short': ['Orders', '\u0d13\u0d7c\u0d21\u0d7c'],
  'nav.products.short': ['Products', '\u0d09\u0d7d\u0d2a\u0d4d\u0d2a\u0d28\u0d4d\u0d28\u0d02'],
  'nav.settings.short': ['Settings', '\u0d38\u0d46\u0d31\u0d4d\u0d31\u0d3f\u0d19\u0d4d'],
  'page.orders': ['Orders', '\u0d13\u0d7c\u0d21\u0d31\u0d41\u0d15\u0d7e'],
  'page.products': ['Products', '\u0d09\u0d7d\u0d2a\u0d4d\u0d2a\u0d28\u0d4d\u0d28\u0d19\u0d4d\u0d19\u0d7e'],
  'page.storefront': ['Storefront', '\u0d15\u0d1f'],
  'page.settings': ['Settings', '\u0d15\u0d4d\u0d30\u0d2e\u0d40\u0d15\u0d30\u0d23\u0d19\u0d4d\u0d19\u0d7e'],
  'common.addProduct': ['Add product', '\u0d09\u0d7d\u0d2a\u0d4d\u0d2a\u0d28\u0d4d\u0d28\u0d02 \u0d1a\u0d47\u0d7c\u0d15\u0d4d\u0d15\u0d41\u0d15'],
  'common.viewStore': ['View store', '\u0d15\u0d1f \u0d15\u0d3e\u0d23\u0d41\u0d15'],
  'common.signOut': ['Sign out', '\u0d2a\u0d41\u0d31\u0d24\u0d4d\u0d24\u0d41\u0d15\u0d1f\u0d15\u0d4d\u0d15\u0d41\u0d15'],
  'plan.freetrial': ['Free trial', 'ഫ്രീ ട്രയൽ'],
  'plan.startingup': ['Starting up', 'ആരംഭിക്കുന്നു'],
  'plan.allfeatureson': ['All features on', 'എല്ലാ ഫീച്ചറുകളും ലഭ്യമാണ്'],
  'plan.manage': ['Manage plan', 'പ്ലാൻ കൈകാര്യം ചെയ്യുക'],
  'nav.storepage': ['Store page', 'കട പേജ്'],
  'lang.title': ['Language', '\u0d2d\u0d3e\u0d37'],
  'lang.hint': ['What the dashboard speaks.', 'ഡാഷ്ബോർഡ് ഏത് ഭാഷയിൽ കാണണമെന്ന് തിരഞ്ഞെടുക്കുക.'],
  'lang.en': ['English', '\u0d07\u0d02\u0d17\u0d4d\u0d32\u0d40\u0d37\u0d4d'],
  'lang.ml': ['Malayalam', '\u0d2e\u0d32\u0d2f\u0d3e\u0d33\u0d02'],
};

let current: Lang = 'en';
export function t(key: string): string {
  const row = S[key];
  if (!row) return key;
  return current === 'ml' ? row[1] : row[0];
}
export function getLang(): Lang { return current; }
export function tPlan(s: string): string {
  const k = 'plan.' + s.toLowerCase().replace(/[^a-z]/g, '');
  const row = S[k];
  return row ? (current === 'ml' ? row[1] : row[0]) : s;
}

const Ctx = createContext<{ lang: Lang; setLang: (l: Lang) => void }>({ lang: 'en', setLang: () => {} });

export function LangProvider({ children }: { children: React.ReactNode }) {
  const [lang, setLangState] = useState<Lang>(() => {
    try { const v = localStorage.getItem(KEY); if (v === 'ml' || v === 'en') { current = v; return v; } } catch {}
    return 'en';
  });
  const setLang = (l: Lang) => {
    current = l;
    try { localStorage.setItem(KEY, l); } catch {}
    setLangState(l);
  };
  useEffect(() => {
    current = lang;
    document.documentElement.lang = lang === 'ml' ? 'ml' : 'en';
    document.documentElement.classList.toggle('lang-ml', lang === 'ml');
  }, [lang]);
  const value = useMemo(() => ({ lang, setLang }), [lang]);
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>;
}

export function useLang() { return useContext(Ctx); }
