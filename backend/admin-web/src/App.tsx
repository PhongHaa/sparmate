import { Flex, Spin } from 'antd';
import { lazy, Suspense } from 'react';
import { Navigate, Route, Routes } from 'react-router';

import { useAuth } from './auth/AuthProvider';
import { InvitePage } from './auth/InvitePage';
import { LoginPage } from './auth/LoginPage';
import { AppLayout } from './layout/AppLayout';

const Overview = lazy(() => import('./pages/Overview'));
const Verifications = lazy(() => import('./pages/Verifications'));
const Reports = lazy(() => import('./pages/Reports'));
const Disputes = lazy(() => import('./pages/Disputes'));
const Users = lazy(() => import('./pages/Users'));
const UserDetail = lazy(() => import('./pages/UserDetail'));
const Gyms = lazy(() => import('./pages/Gyms'));
const Audit = lazy(() => import('./pages/Audit'));
const Admins = lazy(() => import('./pages/Admins'));
const Account = lazy(() => import('./pages/Account'));

const Loading = () => <Flex justify="center" style={{ padding: 64 }}><Spin size="large" /></Flex>;

export function App() {
  const { me, ready } = useAuth();
  return (
    <Routes>
      <Route path="/invite/:token" element={<InvitePage />} />
      <Route path="*" element={!ready ? <Loading /> : me ? <Protected /> : <LoginPage />} />
    </Routes>
  );
}

function Protected() {
  const { isOwner } = useAuth();
  return (
    <Routes>
      <Route element={<AppLayout />}>
        <Route index element={<Suspense fallback={<Loading />}><Overview /></Suspense>} />
        {/* Link cũ của bản trang quản trị trước */}
        <Route path="overview" element={<Navigate to="/" replace />} />
        <Route path="verifications" element={<Suspense fallback={<Loading />}><Verifications /></Suspense>} />
        <Route path="reports" element={<Suspense fallback={<Loading />}><Reports /></Suspense>} />
        <Route path="disputes" element={<Suspense fallback={<Loading />}><Disputes /></Suspense>} />
        <Route path="users" element={<Suspense fallback={<Loading />}><Users /></Suspense>} />
        <Route path="users/:id" element={<Suspense fallback={<Loading />}><UserDetail /></Suspense>} />
        <Route path="gyms" element={<Suspense fallback={<Loading />}><Gyms /></Suspense>} />
        <Route path="audit" element={<Suspense fallback={<Loading />}><Audit /></Suspense>} />
        <Route path="admins" element={isOwner ? <Suspense fallback={<Loading />}><Admins /></Suspense> : <Navigate to="/" replace />} />
        <Route path="account" element={<Suspense fallback={<Loading />}><Account /></Suspense>} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}
