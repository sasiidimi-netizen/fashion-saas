import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './lib/auth';
import { useStore } from './lib/store';
import { Shell } from './components/Shell';
import { useState } from 'react';
import { WifiOff } from 'lucide-react';
import { Button, Spinner } from './components/ui';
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

function Splash() {
  return (
    <div className="flex min-h-screen items-center justify-center bg-bg">
      <div className="flex items-center gap-2 text-sm font-medium text-ink2"><Spinner /> Opening your shop…</div>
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
