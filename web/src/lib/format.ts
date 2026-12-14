// Exactly the app's rupees() in simple_app/lib/api.dart, so one number reads the same on both
// surfaces: "Rs 20,388", no decimals when the paise are zero, Indian grouping.
export function inr(paise: number | null | undefined): string {
  const p = Math.trunc(Number(paise ?? 0));
  const neg = p < 0;
  const a = Math.abs(p);
  const whole = Math.trunc(a / 100), frac = a % 100;
  const s = String(whole);
  let out = s;
  if (s.length > 3) {
    let rest = s.slice(0, s.length - 3);
    const parts: string[] = [];
    while (rest.length > 2) { parts.unshift(rest.slice(rest.length - 2)); rest = rest.slice(0, rest.length - 2); }
    if (rest) parts.unshift(rest);
    out = parts.join(',') + ',' + s.slice(s.length - 3);
  }
  return (neg ? '-Rs ' : 'Rs ') + out + (frac === 0 ? '' : '.' + String(frac).padStart(2, '0'));
}
const IST = 'Asia/Kolkata';
export function when(iso?: string | null): string {
  if (!iso) return '';
  const d = new Date(iso); if (isNaN(+d)) return '';
  const mins = (Date.now() - +d) / 60000;
  if (mins >= 0 && mins < 60) return mins < 1 ? 'just now' : `${Math.floor(mins)} min ago`;
  const date = d.toLocaleDateString('en-IN', { day: 'numeric', month: 'short', timeZone: IST });
  const time = d.toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit', hour12: true, timeZone: IST }).toLowerCase();
  return `${date}, ${time}`;
}
export const dayKey = (iso: string) => new Date(iso).toLocaleDateString('en-CA', { timeZone: IST });
export const plural = (n: number, one: string, many = one + 's') => `${n} ${n === 1 ? one : many}`;
export const phoneShow = (p?: string | null) => (p ? p.replace(/^(\+?91)?(\d{5})(\d{5})$/, '+91 $2 $3') : '');
