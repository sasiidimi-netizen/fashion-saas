export type Status = 'new' | 'preparing' | 'ready' | 'on_the_way' | 'delivered' | 'cancelled' | 'returned';
export const STATUSES: Status[] = ['new', 'preparing', 'ready', 'on_the_way', 'delivered', 'cancelled', 'returned'];
// The phone app and the worker call "packed" `ready`. Same state, one database value.
export function label(s: Status, method?: string): string {
  const pickup = method && method !== 'delivery';
  return ({ new: 'Pending', preparing: 'Confirmed', ready: 'Confirmed', on_the_way: 'Shipped', delivered: pickup ? 'Picked up' : 'Delivered', cancelled: 'Cancelled', returned: 'Returned' } as const)[s] ?? s;
}
// Colours follow the phone app (orders.dart _chipCol): new amber, confirmed green, shipped blue,
// done green, cancelled red, returned amber. One hue per state family, never two states in one hue.
export const tone: Record<Status, 'warn' | 'info' | 'ok' | 'bad' | 'muted'> = { new: 'warn', preparing: 'ok', ready: 'ok', on_the_way: 'info', delivered: 'ok', cancelled: 'bad', returned: 'warn' };
export interface Next { to: Status; label: string; help: string }
export function nextStep(s: Status, method: string): Next | null {
  const pickup = method !== 'delivery';
  switch (s) {
    case 'new': return { to: 'preparing', label: 'Confirm order', help: 'The buyer is told you have the order.' };
    case 'preparing': return { to: 'ready', label: pickup ? 'Mark ready for pickup' : 'Mark packed', help: pickup ? 'Tell the buyer it is ready at the shop.' : 'Pack it. The order still shows Confirmed until you mark it shipped.' };
    case 'ready': return pickup ? { to: 'delivered', label: 'Mark picked up', help: 'The buyer collected the order.' } : { to: 'on_the_way', label: 'Mark shipped', help: 'Add the courier and tracking if you have them. Send tracking on WhatsApp after this.' };
    case 'on_the_way': return { to: 'delivered', label: 'Mark delivered', help: 'The return window starts from today.' };
    default: return null;
  }
}
export const canCancel = (s: Status) => s === 'new' || s === 'preparing' || s === 'ready' || s === 'on_the_way';
export const canReturn = (s: Status) => s === 'on_the_way';
export const CANCEL_REASONS = ['Customer asked', 'Out of stock', 'Could not deliver', 'Other'];
