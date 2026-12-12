// The shop's own UPI details. One place to change, matching the phone app's upi.dart: the seller sets
// these once and every payment step uses them. Empty means payments are not set up, and the payment step
// says so instead of showing a code that would send money nowhere.
export const UPI_VPA = 'sabeelckd4@okicici';
export const UPI_PAYEE = 'Shopmate';

/** True when the shop can take a UPI payment at all. A VPA that is not the right shape counts as not set up. */
export const upiReady = (vpa?: string) => /^[a-zA-Z0-9.\-_]{2,256}@[a-zA-Z]{2,64}$/.test((vpa || UPI_VPA).trim());

/**
 * The UPI intent the QR encodes and the button opens. Both carry the same string, so a buyer who scans
 * and a buyer who taps pay exactly the same thing. Amount is rupees with two decimals, never paise.
 *
 * Encoded by hand rather than with URLSearchParams: that writes a space as "+", and UPI apps read the
 * query values as percent-encoding, so a note with a space would arrive mangled.
 */
export function upiIntent({ amountPaise, note = '', vpa, payee }: { amountPaise: number; note?: string; vpa?: string; payee?: string }): string {
  const rupees = (amountPaise / 100).toFixed(2);
  const to = (vpa || UPI_VPA).trim();
  const pairs: [string, string][] = [
    ['pa', to],
    ['pn', (payee || UPI_PAYEE || to).trim()],
    ['am', rupees],
    ['cu', 'INR'],
  ];
  if (note) pairs.push(['tn', note]);
  return 'upi://pay?' + pairs.map(([k, v]) => `${k}=${encodeURIComponent(v)}`).join('&');
}

/** The note that goes into the intent: the order's own note if it has one, otherwise its number. */
export const upiNote = (note: string | undefined | null, number: string | number | undefined) =>
  (note && note.trim()) || `Order ${number ?? ''}`.trim();
