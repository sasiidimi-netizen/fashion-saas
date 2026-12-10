import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './lib/auth';
import { useStore } from './lib/store';
import { Shell } from './components/Shell';
import { Spinner } from './components/ui';
import SignIn from './pages/SignIn';
import Home from './pages/Home';
import Orders from './pages/Orders';
import OrderDetail from './pages/OrderDetail';
import Products from './pages/Products';
import ProductEditor from './pages/ProductEditor';
import Analytics from './pages/Analytics';
import Customers from './pages/Customers';
import Storefront from './pages/Storefront';
import Account from './pages/Account';
import NewShop from './pages/NewShop';

function Splash() {
  return (
    <div className="flex min-h-screen items-center justify-center bg-bg">
      <div className="flex items-center gap-2 text-sm font-medium text-ink2"><Spinner /> Opening your shop…</div>
    </div>
  );
}

export default function App() {
  const { ready, signedIn } = useAuth();
  const { ready: storeReady, store } = useStore();
  if (!ready) return <Splash />;
  if (!signedIn) return <SignIn />;
  if (!storeReady) return <Splash />;
  // Signed in with no shop yet (fresh Google sign-in): set one up instead of showing an empty shell
  if (!store) return <NewShop />;
  return (
    <Shell>
      <Routes>
        <Route path="/" element={<Home />} />
        <Route path="/orders" element={<Orders />} />
        <Route path="/orders/:id" element={<OrderDetail />} />
        <Route path="/products" element={<Products />} />
        <Route path="/products/new" element={<ProductEditor />} />
        <Route path="/products/:id" element={<ProductEditor />} />
        <Route path="/analytics" element={<Analytics />} />
        <Route path="/customers" element={<Customers />} />
        <Route path="/storefront" element={<Storefront />} />
        <Route path="/account" element={<Account />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </Shell>
  );
}
