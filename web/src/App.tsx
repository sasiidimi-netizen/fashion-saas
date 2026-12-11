import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './lib/auth';
import { useStore } from './lib/store';
import { Shell } from './components/Shell';
import { useState } from 'react';
import { WifiOff } from 'lucide-react';
import { Button, Skeleton, Spinner } from './components/ui';
import SignIn from './pages/SignIn';
import Home from './pages/Home';
import Orders from './pages/Orders';
import OrderDetail from './pages/OrderDetail';
import Products from './pages/Products';
import ProductEditor from './pages/ProductEditor';
import Storefront from './pages/Storefront';
import Account from './pages/Account';
import Notifications from './pages/Notifications';
import Analytics from './pages/Analytics';
import Customers from './pages/Customers';
import NewShop from './pages/NewShop';
import PlanLock from './components/PlanLock';

// What the seller reads depends on what actually happened. No status codes, no network vocabulary.
const BOOT_COPY: Record<string, string> = {
  server: 'The server had a problem. Try again in a moment.',
  timeout: 'The server took too long to answer. Check your connection and try again.',
  offline: 'You are offline. Check your connection and try again.',
  error: 'We could not open your shop. Try again in a moment.',
};

function BootError({ onRetry, onSignOut, reason = 'offline' }: { onRetry: () => void; onSignOut: () => void; reason?: string }) {
  const [busy, setBusy] = useState(false);
  return (
    <div className="flex min-h-screen items-center justify-center bg-bg px-4">
      <div className="w-full max-w-sm rounded-card bg-surface p-6 text-center shadow-card ring-1 ring-line">
        <div className="mx-auto flex h-10 w-10 items-center justify-center rounded-full bg-surface2 text-ink2"><WifiOff size={18} /></div>
        <h1 className="mt-3 text-base font-semibold text-ink">Could not open your shop</h1>
        <p className="mt-1 text-sm text-ink2">{BOOT_COPY[reason] ?? BOOT_COPY.error}</p>
        <Button variant="primary" className="mt-4 w-full" loading={busy}
          onClick={() => { setBusy(true); onRetry(); setTimeout(() => setBusy(false), 4000); }}>Try again</Button>
        <button onClick={onSignOut} className="mt-3 text-2xs font-medium text-mut hover:text-ink">Sign out</button>
      </div>
    </div>
  );
}

// The phone app gates Orders, Products and the storefront on plan state; Settings stays open so the seller can pay.
function Gated({ children }: { children: React.ReactNode }) {
  const { plan } = useStore();
  const forced = new URLSearchParams(location.search).get('planlock');
  if (forced || (plan?.enforced && plan.locked)) return <PlanLock />;
  return <>{children}</>;
}

// The first paint is a shop, not a spinner in a void: the rail, the header and the shape of the
// page are already there, so nothing jumps when the data lands.
function Splash() {
  return (
    <div className="flex min-h-screen bg-bg" aria-busy="true" aria-label="Opening your shop">
      <aside className="fixed inset-y-0 left-0 hidden w-[236px] flex-col bg-rail px-3 py-4 lg:flex">
        <div className="flex items-center gap-3 px-1.5 py-1">
          <span className="flex h-7 w-7 items-center justify-center rounded-[8px] bg-white text-[13px] font-bold text-ink">S</span>
          <span className="text-sm font-semibold text-white">shopmate</span>
        </div>
        <div className="mt-4 space-y-1">
          {[86, 62, 74, 58, 68, 60, 52].map((w, i) => (
            <div key={i} className="flex h-9 items-center gap-3 px-2.5">
              <span className="h-4 w-4 shrink-0 rounded-[5px] bg-white/[.08]" />
              <span className="h-3 rounded-full bg-white/[.06]" style={{ width: `${w}px` }} />
            </div>
          ))}
        </div>
        <div className="mt-auto h-16 rounded-card bg-white/[.06]" />
      </aside>
      <div className="flex min-h-screen min-w-0 flex-1 flex-col lg:ml-[236px]">
        <div className="h-14 border-b border-line" />
        <main className="mx-auto w-full max-w-[1280px] px-6 py-6">
          <Skeleton className="h-8 w-72" />
          <Skeleton className="mt-2 h-4 w-40" />
          <div className="mt-6 grid grid-cols-2 gap-4 lg:grid-cols-4">
            {Array.from({ length: 4 }).map((_, i) => <Skeleton key={i} className="h-[94px] rounded-card" />)}
          </div>
          <div className="mt-4 grid grid-cols-1 gap-4 lg:grid-cols-3">
            <Skeleton className="h-[300px] rounded-card lg:col-span-2" />
            <Skeleton className="h-[300px] rounded-card" />
          </div>
        </main>
      </div>
      <span className="sr-only">Opening your shop…</span>
    </div>
  );
}

export default function App() {
  const { ready, signedIn, bootFailed, bootReason, retryBoot, signOut } = useAuth();
  const { ready: storeReady, store, error, retryStores } = useStore();
  if (!ready) return <Splash />;
  if (bootFailed) return <BootError reason={bootReason} onRetry={() => void retryBoot()} onSignOut={signOut} />;
  if (!signedIn) return <SignIn />;
  if (!storeReady) return <Splash />;
  // A shop list we could not fetch is not an empty account: offer a retry, never "create your shop".
  if (!store && error) return <BootError onRetry={retryStores} onSignOut={signOut} />;
  // Signed in with no shop yet (fresh Google sign-in): set one up instead of showing an empty shell
  if (!store) return <NewShop />;
  return (
    <Shell>
      <Routes>
        <Route path="/" element={<Home />} />
        <Route path="/orders" element={<Gated><Orders /></Gated>} />
        <Route path="/orders/:id" element={<Gated><OrderDetail /></Gated>} />
        <Route path="/products" element={<Gated><Products /></Gated>} />
        <Route path="/products/new" element={<Gated><ProductEditor /></Gated>} />
        <Route path="/products/:id" element={<Gated><ProductEditor /></Gated>} />
        <Route path="/storefront" element={<Gated><Storefront /></Gated>} />
        <Route path="/account" element={<Account />} />
        <Route path="/notifications" element={<Notifications />} />
        <Route path="/analytics" element={<Analytics />} />
        <Route path="/customers" element={<Customers />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </Shell>
  );
}
