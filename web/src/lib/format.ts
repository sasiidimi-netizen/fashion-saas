export function inr(paise: number | null | undefined): string {
  const v = Number(paise ?? 0) / 100;
  const whole = Math.trunc(Math.abs(v));
  const frac = Math.round((Math.abs(v) - whole) * 100);
  const s = String(whole);
  let out = s.length <= 3 ? s : s.slice(0, -3).replace(/\B(?=(\d{2})+(?!\d))/g, ',') + ',' + s.slice(-3);
  if (frac) out += '.' + String(frac).padStart(2, '0');
  return (v < 0 ? '-' : '') + '₹' + out;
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
