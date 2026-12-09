import { Navigate, Route, Routes } from 'react-router-dom';
import { useAuth } from './lib/auth';
import { useStore } from './lib/store';
import { Shell } from './components/Shell';
import { SignIn } from './pages/SignIn';
import { HomePage } from './pages/Home';
import { OrdersPage } from './pages/Orders';
import { OrderDetailPage } from './pages/OrderDetail';
import { ProductsPage } from './pages/Products';
import { ProductEditorPage } from './pages/ProductEditor';
import { Skeleton } from './components/ui';

function Splash() {
  return (
    <div className="flex min-h-screen items-center justify-center">
      <div className="w-full max-w-[280px] space-y-3">
        <Skeleton className="h-8 w-8 rounded-lg" />
        <Skeleton className="h-3 w-full" />
        <Skeleton className="h-3 w-2/3" />
      </div>
    </div>
  );
}

export function App() {
  const { ready, signedIn } = useAuth();
  const { store, ready: storeReady } = useStore();

  if (!ready) return <Splash />;
  if (!signedIn) {
    return (
      <Routes>
        <Route path="/signin" element={<SignIn />} />
        <Route path="*" element={<Navigate to="/signin" replace />} />
      </Routes>
    );
  }
  if (!storeReady) return <Splash />;

  return (
    <Routes>
      <Route path="/signin" element={<Navigate to="/" replace />} />
      <Route element={<Shell />}>
        <Route path="/" element={<HomePage />} />
        <Route path="/orders" element={<OrdersPage />} />
        <Route path="/orders/:id" element={<OrderDetailPage />} />
        <Route path="/products" element={<ProductsPage />} />
        <Route path="/products/new" element={<ProductEditorPage />} />
        <Route path="/products/:id" element={<ProductEditorPage />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}
