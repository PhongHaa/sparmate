import { useQuery } from '@tanstack/react-query';
import { Alert, Card, Input, Segmented, Table, Tag, Typography } from 'antd';
import { useMemo, useState } from 'react';
import { Link } from 'react-router';

import { api, errorMessage } from '../api';
import { PageHeader } from '../components/PageHeader';
import { ACTIONS, actionColor, dt } from '../format';
import type { AuditEntry } from '../types';

type Tab = 'moderation' | 'security' | 'all';

export default function Audit() {
  const [tab, setTab] = useState<Tab>('moderation');
  const [text, setText] = useState('');
  const { data, error, isPending } = useQuery({ queryKey: ['audit'], queryFn: () => api<AuditEntry[]>('/audit?limit=500') });

  const list = useMemo(() => {
    const needle = text.trim().toLowerCase();
    return (data ?? []).filter((a) => {
      const isAdmin = a.action.startsWith('admin.');
      if (tab !== 'all' && (tab === 'security') !== isAdmin) return false;
      if (!needle) return true;
      return [a.admin_name, a.target_name ?? '', a.detail, ACTIONS[a.action] ?? a.action].some((s) => s.toLowerCase().includes(needle));
    });
  }, [data, tab, text]);

  const target = (a: AuditEntry) => {
    if (a.target_type === 'user' && a.target_id) return <Link to={`/users/${a.target_id}`}>{a.target_name || 'Tài khoản đã xoá'}</Link>;
    if (a.target_type === 'gym') return a.target_name || 'Phòng tập đã xoá';
    if (a.target_type === 'admin') return a.target_name || 'Quản trị viên đã xoá';
    return a.target_type === 'bout' ? 'Trận đấu' : '—';
  };

  return (
    <>
      <PageHeader
        title="Nhật ký thao tác"
        subtitle="Ai làm gì, lúc nào trên trang quản trị (500 thao tác gần nhất)."
        extra={<>
          <Input.Search allowClear placeholder="Tìm người làm, đối tượng, chi tiết" value={text} onChange={(e) => setText(e.target.value)} style={{ width: 260, maxWidth: '100%' }} aria-label="Tìm trong nhật ký" />
          <Segmented value={tab} onChange={(v) => setTab(v as Tab)} options={[{ value: 'moderation', label: 'Kiểm duyệt' }, { value: 'security', label: 'Tài khoản quản trị' }, { value: 'all', label: 'Tất cả' }]} />
        </>}
      />
      {error && <Alert type="error" title={errorMessage(error)} showIcon style={{ marginBottom: 12 }} />}
      <Card styles={{ body: { padding: 0 } }}>
        <Table<AuditEntry>
          rowKey="id"
          loading={isPending}
          dataSource={list}
          scroll={{ x: 900 }}
          pagination={{ pageSize: 50, hideOnSinglePage: true, showSizeChanger: false }}
          locale={{ emptyText: 'Chưa có thao tác nào' }}
          columns={[
            { title: 'Thời gian', dataIndex: 'created_at', width: 150, render: (v: string) => <Typography.Text type="secondary" style={{ whiteSpace: 'nowrap' }}>{dt(v)}</Typography.Text> },
            { title: 'Người làm', dataIndex: 'admin_name', width: 160 },
            { title: 'Thao tác', dataIndex: 'action', width: 190, render: (a: string) => <Tag color={actionColor(a)}>{ACTIONS[a] ?? a}</Tag> },
            { title: 'Đối tượng', key: 'target', width: 170, render: (_, a) => target(a) },
            { title: 'Chi tiết', dataIndex: 'detail', render: (v: string) => <Typography.Text type="secondary">{v || '—'}</Typography.Text> },
          ]}
        />
      </Card>
    </>
  );
}
