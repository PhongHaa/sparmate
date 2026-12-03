import { useQuery } from '@tanstack/react-query';

import { api } from './api';
import type { Stats } from './types';

/** Số liệu tổng quan + badge hàng chờ. Làm mới 30 giây/lần, không tính là "đang thao tác". */
export const useStats = () =>
  useQuery({
    queryKey: ['stats'],
    queryFn: () => api<Stats>('/stats', { background: true }),
    refetchInterval: 30_000,
  });
