import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { Alert, Card, Empty, Flex, Input, Segmented, Table, Tag, Typography } from 'antd';
import type { ReactNode } from 'react';
import { useEffect, useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router';

import { api, errorMessage } from '../api';
import { PageHeader } from '../components/PageHeader';
import { UserAvatar } from '../components/UserAvatar';
import { d, num } from '../format';
import type { AdminUser, UserPage } from '../types';

const PAGE_SIZE = 50;
const FILTERS = [
  { value: 'all', label: 'Tất cả' },
  { value: 'reported', label: 'Bị báo cáo' },
  { value: 'unreliable', label: 'Hay bỏ kèo' },
  { value: 'verified', label: 'Đã xác minh' },
  { value: 'banned', label: 'Đã khoá' },
];

export function Reputation({ u }: { u: AdminUser }) {
  const parts: ReactNode[] = [];
  if (u.rating_avg != null && u.rating_count) parts.push(<span key="r">★ {u.rating_avg.toFixed(1)} ({u.rating_count})</span>);
  if (u.no_show_count) parts.push(<Tag key="n" color={u.no_show_count >= 2 ? 'error' : 'warning'} style={{ marginInlineEnd: 0 }}>Bỏ kèo {u.no_show_count}</Tag>);
  return parts.length ? <Flex gap={6} align="center" wrap>{parts}</Flex> : <Typography.Text type="secondary">—</Typography.Text>;
}

export default function Users() {
  const navigate = useNavigate();
  // Bộ lọc nằm trên URL: quay lại từ trang chi tiết vẫn giữ nguyên trang / từ khoá.
  const [params, setParams] = useSearchParams();
  const q = params.get('q') ?? '';
  const filter = params.get('filter') ?? 'all';
  const page = Math.max(1, Number(params.get('page')) || 1);
  const [text, setText] = useState(q);

  const update = (next: Record<string, string | null>) => {
    const p = new URLSearchParams(params);
    for (const [k, v] of Object.entries(next)) {
      if (v == null || v === '' || (k === 'filter' && v === 'all') || (k === 'page' && v === '1')) p.delete(k);
      else p.set(k, v);
    }
    setParams(p, { replace: true });
  };

  // Gõ tìm kiếm: chờ 300ms mới gọi API.
  useEffect(() => {
    if (text.trim() === q) return;
    const t = setTimeout(() => update({ q: text.trim(), page: null }), 300);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [text]);
  useEffect(() => setText(q), [q]);

  const { data, error, isFetching } = useQuery({
    queryKey: ['users', q, filter, page],
    queryFn: () => {
      const p = new URLSearchParams({ filter, limit: String(PAGE_SIZE), offset: String((page - 1) * PAGE_SIZE) });
      if (q) p.set('q', q);
      return api<UserPage>(`/users?${p}`);
    },
    placeholderData: keepPreviousData,
  });

  return (
    <>
      <PageHeader
        title="Người dùng"
        subtitle={data ? `${num(data.total)} người` : ' '}
        extra={(
          <Input.Search
            allowClear
            placeholder="Tìm tên, email hoặc ID"
            value={text}
            onChange={(e) => setText(e.target.value)}
            onSearch={(v) => update({ q: v.trim(), page: null })}
            style={{ width: 280, maxWidth: '100%' }}
            aria-label="Tìm người dùng"
          />
        )}
      />
      <div style={{ marginBottom: 12, overflowX: 'auto' }}>
        <Segmented options={FILTERS} value={filter} onChange={(v) => update({ filter: String(v), page: null })} />
      </div>
      {error && <Alert type="error" title={errorMessage(error)} showIcon style={{ marginBottom: 12 }} />}
      <Card styles={{ body: { padding: 0 } }}>
        <Table<AdminUser>
          rowKey="id"
          loading={isFetching}
          dataSource={data?.items}
          scroll={{ x: 900 }}
          rowClassName={() => 'clickable-row'}
          onRow={(u) => ({
            onClick: () => navigate(`/users/${u.id}`),
            onKeyDown: (e) => { if (e.key === 'Enter') navigate(`/users/${u.id}`); },
            tabIndex: 0,
          })}
          locale={{ emptyText: <Empty description="Không tìm thấy ai. Thử từ khoá hoặc bộ lọc khác." /> }}
          pagination={{
            current: page,
            pageSize: PAGE_SIZE,
            total: data?.total ?? 0,
            showSizeChanger: false,
            hideOnSinglePage: true,
            showTotal: (t, [a, b]) => `${a}–${b} / ${num(t)}`,
            onChange: (p) => update({ page: String(p) }),
          }}
          columns={[
            { title: 'Võ sĩ', key: 'user', render: (_, u) => (
              <Flex gap={10} align="center" style={{ minWidth: 0 }}>
                <UserAvatar id={u.id} name={u.display_name} photo={u.photos[0]} size={32} />
                <div style={{ minWidth: 0 }}>
                  <Flex gap={6} align="center"><Typography.Text strong ellipsis>{u.display_name}</Typography.Text>{u.verified && <Tag color="blue" style={{ marginInlineEnd: 0 }}>✓</Tag>}</Flex>
                  <Typography.Text type="secondary" ellipsis style={{ fontSize: 12, display: 'block' }}>{u.email}</Typography.Text>
                </div>
              </Flex>
            ) },
            { title: 'Elo', dataIndex: 'elo', align: 'right', width: 80 },
            { title: 'T-B-H', key: 'rec', align: 'right', width: 100, render: (_, u) => <span style={{ whiteSpace: 'nowrap' }}>{u.wins}-{u.losses}-{u.draws}</span> },
            { title: 'Uy tín', key: 'rep', width: 170, render: (_, u) => <Reputation u={u} /> },
            { title: 'Báo cáo mở', dataIndex: 'open_reports', align: 'right', width: 120, className: 'nowrap', render: (n: number) => (n ? <Tag color="error" style={{ marginInlineEnd: 0 }}>{n}</Tag> : 0) },
            { title: 'Trạng thái', key: 'st', width: 110, render: (_, u) => (u.banned_at ? <Tag color="error">Đã khoá</Tag> : <Tag color="success">Hoạt động</Tag>) },
            { title: 'Tham gia', dataIndex: 'created_at', width: 110, render: d },
          ]}
        />
      </Card>
    </>
  );
}
