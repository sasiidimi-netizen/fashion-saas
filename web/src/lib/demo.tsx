/** True while this browser is looking at the shop through the one-tap demo entry. */
const KEY = 'sm_demo';

export function isDemoSession(): boolean {
  try { return localStorage.getItem(KEY) === '1'; } catch { return false; }
}

export function markDemo(on: boolean) {
  try {
    if (on) localStorage.setItem(KEY, '1');
    else localStorage.removeItem(KEY);
  } catch { /* private mode */ }
}

export const DEMO_OFF = 'Off in the demo shop';
