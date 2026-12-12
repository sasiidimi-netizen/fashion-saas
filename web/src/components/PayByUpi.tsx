import { useEffect, useState } from 'react';
import QRCode from 'qrcode';
import { ArrowUpRight } from 'lucide-react';
import { Button } from './ui';
import { upiIntent, upiNote, upiReady, UPI_VPA } from '../lib/upi';
import { inr } from '../lib/format';

/**
 * The payment step for one order: a code to scan, a button that opens the buyer's UPI app, and the plain
 * truth that a UPI code gives no callback, so the seller confirms the payment themselves.
 *
 * The code is drawn here from the same string the button opens. No image service, no network call, nothing
 * that can be slow or wrong on a bad connection.
 */
export function PayByUpi({ amountPaise, note, orderNumber }: { amountPaise: number; note?: string | null; orderNumber?: string | number }) {
  const ready = upiReady();
  const intent = ready ? upiIntent({ amountPaise, note: upiNote(note, orderNumber) }) : '';
  const [png, setPng] = useState<string | null>(null);
  const [noApp, setNoApp] = useState(false);

  // Draw the code once per intent. A 416px bitmap in a 208px box is the same 2x rule the product photos use.
  useEffect(() => {
    if (!intent) return;
    let live = true;
    setPng(null);
    QRCode.toDataURL(intent, { margin: 0, width: 416, color: { dark: '#0D0D0D', light: '#FFFFFF' }, errorCorrectionLevel: 'M' })
      .then((d) => { if (live) setPng(d); })
      .catch(() => { if (live) setPng(null); });
    return () => { live = false; };
  }, [intent]);

  if (!ready) {
    return (
      <div>
        <p className="text-base font-semibold text-ink">Payments are not set up yet</p>
        <p className="mt-2 text-sm leading-relaxed text-ink2">
          Add your shop's UPI ID and a buyer can pay by scanning a code here. Nothing is charged until you do.
        </p>
      </div>
    );
  }

  const openApp = () => {
    setNoApp(false);
    // If the page is still here a moment later, no UPI app took the link. Say so instead of leaving a tap
    // with no answer.
    const t = setTimeout(() => { if (!document.hidden) setNoApp(true); }, 1500);
    document.addEventListener('visibilitychange', () => clearTimeout(t), { once: true });
    window.location.href = intent;
  };

  return (
    <div className="text-center">
      <p className="tnum text-2xl font-semibold tracking-[-.01em] text-ink">{inr(amountPaise)}</p>
      <p className="mt-1 text-sm text-ink2">Scan with any UPI app</p>
      <div className="mx-auto mt-4 w-fit rounded-card bg-white p-3.5 ring-1 ring-line">
        {png
          ? <img src={png} data-intent={intent} alt={`UPI code for ${inr(amountPaise)}`} width={208} height={208} className="block h-[208px] w-[208px]" />
          : <div className="h-[208px] w-[208px] rounded-btn bg-surface2" aria-hidden />}
      </div>
      <p className="mt-3 select-text text-sm text-ink2">{UPI_VPA}</p>
      <Button variant="primary" className="mt-4 w-full" onClick={openApp}>
        Open UPI app <ArrowUpRight size={14} />
      </Button>
      {noApp && (
        <p className="mt-2 rounded-btn bg-warnSoft px-3 py-2 text-xs font-medium text-warn">
          No UPI app answered here. Scan the code with any UPI app instead.
        </p>
      )}
      <p className="mt-3 text-2xs leading-relaxed text-mut">
        A UPI code does not tell the app when money arrives. Once the buyer pays, check your UPI app and mark the order yourself.
      </p>
    </div>
  );
}
