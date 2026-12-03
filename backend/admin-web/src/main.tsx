import { QueryCache, QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { App as AntApp, ConfigProvider, theme } from 'antd';
import viVN from 'antd/locale/vi_VN';
import dayjs from 'dayjs';
import 'dayjs/locale/vi';
import { StrictMode, useLayoutEffect, useSyncExternalStore } from 'react';
import { createRoot } from 'react-dom/client';
import { HashRouter } from 'react-router';

import { ApiError } from './api';
import { App } from './App';
import { AuthProvider } from './auth/AuthProvider';
import { PromptProvider } from './components/prompt';
import './styles.css';

dayjs.locale('vi');

const queryClient = new QueryClient({
  queryCache: new QueryCache(),
  defaultOptions: {
    queries: {
      // Lỗi 401 đã được xử lý (về trang đăng nhập); lỗi 4xx khác không thử lại.
      retry: (count, e) => !(e instanceof ApiError && e.status >= 400 && e.status < 500) && count < 2,
      refetchOnWindowFocus: true,
      staleTime: 10_000,
    },
  },
});

const darkQuery = matchMedia('(prefers-color-scheme: dark)');
const subscribe = (cb: () => void) => {
  darkQuery.addEventListener('change', cb);
  return () => darkQuery.removeEventListener('change', cb);
};

function Root() {
  const dark = useSyncExternalStore(subscribe, () => darkQuery.matches);
  // Nền trang (cả trang đăng nhập / link mời và vùng kéo quá đà) theo đúng chế độ sáng / tối.
  useLayoutEffect(() => {
    document.documentElement.style.colorScheme = dark ? 'dark' : 'light';
    document.body.style.background = dark ? '#141414' : '#f5f5f7';
  }, [dark]);
  return (
    <ConfigProvider
      locale={viVN}
      theme={{
        algorithm: dark ? theme.darkAlgorithm : theme.defaultAlgorithm,
        token: {
          colorPrimary: dark ? '#f5552a' : '#d93a14',
          colorLink: dark ? '#f5552a' : '#d93a14',
          borderRadius: 8,
          fontFamily: '-apple-system, BlinkMacSystemFont, "SF Pro Text", Inter, "Segoe UI", Roboto, sans-serif',
          colorBgLayout: dark ? '#141414' : '#f5f5f7',
        },
        components: {
          Menu: { itemBorderRadius: 8, itemMarginInline: 8, itemHeight: 38, groupTitleFontSize: 12 },
          Layout: { headerHeight: 56, headerPadding: '0 20px' },
        },
      }}
    >
      <AntApp>
        <QueryClientProvider client={queryClient}>
          <HashRouter>
            <AuthProvider>
              <PromptProvider>
                <App />
              </PromptProvider>
            </AuthProvider>
          </HashRouter>
        </QueryClientProvider>
      </AntApp>
    </ConfigProvider>
  );
}

createRoot(document.getElementById('root')!).render(<StrictMode><Root /></StrictMode>);
