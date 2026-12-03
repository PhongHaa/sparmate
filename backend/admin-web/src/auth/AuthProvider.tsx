import { useQueryClient } from '@tanstack/react-query';
import type { ReactNode } from 'react';
import { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';

import { api, ApiError, authEvents, tokenStore } from '../api';
import type { AdminProfile, SessionResponse } from '../types';

interface AuthState {
  me: AdminProfile | null;
  ready: boolean;
  /** Lời nhắn hiện ở trang đăng nhập (vd. phiên hết hạn). */
  notice: string;
  isOwner: boolean;
  signIn: (s: SessionResponse) => void;
  signOut: () => void;
  setMe: (me: AdminProfile) => void;
}

const AuthContext = createContext<AuthState | null>(null);

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth ngoài AuthProvider');
  return ctx;
}

export const LAST_EMAIL_KEY = 'dn_admin_last_email';

export function AuthProvider({ children }: { children: ReactNode }) {
  const qc = useQueryClient();
  const [me, setMeState] = useState<AdminProfile | null>(null);
  const [ready, setReady] = useState(!tokenStore.get());
  const [notice, setNotice] = useState('');

  const setMe = useCallback((p: AdminProfile) => {
    setMeState(p);
    localStorage.setItem(LAST_EMAIL_KEY, p.email);
  }, []);

  // Có token trong tab (tải lại trang): hỏi lại máy chủ phiên còn hiệu lực không.
  useEffect(() => {
    if (!tokenStore.get()) return;
    api<AdminProfile>('/session')
      .then(setMe)
      .catch((e: unknown) => {
        if (!(e instanceof ApiError && e.status === 401)) setNotice(e instanceof Error ? e.message : 'Không tải được phiên đăng nhập');
        tokenStore.set(null);
      })
      .finally(() => setReady(true));
  }, [setMe]);

  useEffect(() => {
    const onExpired = (e: Event) => {
      setMeState(null);
      setNotice((e as CustomEvent<string>).detail);
      qc.clear();
    };
    authEvents.addEventListener('expired', onExpired);
    return () => authEvents.removeEventListener('expired', onExpired);
  }, [qc]);

  const signIn = useCallback((s: SessionResponse) => {
    tokenStore.set(s.token);
    setNotice('');
    setMe(s.admin);
  }, [setMe]);

  const signOut = useCallback(() => {
    const token = tokenStore.get();
    tokenStore.set(null);
    setMeState(null);
    setNotice('');
    qc.clear();
    // Thu hồi phiên trên máy chủ; gửi thẳng token cũ vì phiên trong tab đã xoá.
    if (token) fetch('/api/admin/auth/logout', { method: 'POST', headers: { Authorization: `Bearer ${token}` } }).catch(() => {});
  }, [qc]);

  const value = useMemo(
    () => ({ me, ready, notice, isOwner: me?.role === 'owner', signIn, signOut, setMe }),
    [me, ready, notice, signIn, signOut, setMe],
  );
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}
