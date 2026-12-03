import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Alert, App, Button, Card, Empty, Flex, Segmented, Skeleton, Tag, Typography } from 'antd';
import { useState } from 'react';
import { Link } from 'react-router';

import { api, errorMessage } from '../api';
import { PageHeader } from '../components/PageHeader';
import { usePrompt } from '../components/prompt';
import { UserAvatar } from '../components/UserAvatar';
import { ago, dt } from '../format';
import type { Report, ReportStatus } from '../types';
import { banUser } from './moderation';

const TABS: { value: ReportStatus; label: string }[] = [
  { value: 'open', label: 'Đang mở' },
  { value: 'actioned', label: 'Đã khoá' },
  { value: 'dismissed', label: 'Bỏ qua' },
];

export default function Reports() {
  const [tab, setTab] = useState<ReportStatus>('open');
  const qc = useQueryClient();
  const prompt = usePrompt();
  const { message } = App.useApp();
  const { data, error, isPending } = useQuery({
    queryKey: ['reports', tab],
    queryFn: () => api<Report[]>(`/reports?status=${tab}`),
  });

  const dismiss = async (r: Report) => {
    const note = await prompt({
      title: 'Bỏ qua báo cáo này?',
      description: 'Hai người vẫn chặn nhau như cũ. Không có thông báo nào được gửi.',
      okText: 'Bỏ qua',
      input: { label: 'Ghi chú nội bộ (không bắt buộc)', placeholder: 'VD: hiểu lầm, đã nói chuyện với hai bên' },
      onOk: (note) => api(`/reports/${r.id}/resolve`, { body: { action: 'dismiss', note: note || null } }),
    });
    if (note == null) return;
    message.success('Đã bỏ qua báo cáo');
    void qc.invalidateQueries({ queryKey: ['reports'] });
    void qc.invalidateQueries({ queryKey: ['stats'] });
  };
  const ban = async (r: Report) => {
    if (await banUser(prompt, qc, r.reported_id, r.reported_name, r.reason)) message.success(`Đã khoá ${r.reported_name}`);
  };

  return (
    <>
      <PageHeader
        title="Báo cáo"
        subtitle="Người bị báo cáo nhiều nhất ở trên. Báo cáo luôn kèm chặn hai chiều."
        extra={<Segmented options={TABS} value={tab} onChange={(v) => setTab(v as ReportStatus)} />}
      />
      {error && <Alert type="error" title={errorMessage(error)} showIcon />}
      {isPending && <Skeleton active paragraph={{ rows: 6 }} />}
      {data && (data.length === 0 ? (
        <Card><Empty description={tab === 'open' ? 'Không có báo cáo mới' : 'Chưa có gì ở đây'} /></Card>
      ) : (
        <Card styles={{ body: { padding: 0 } }}>
          {data.map((r) => (
            <div key={r.id} className="row-item top" style={{ flexWrap: 'wrap' }}>
              <UserAvatar id={r.reported_id} name={r.reported_name} photo={r.reported_photo} />
              <div className="grow" style={{ minWidth: 240 }}>
                <Flex gap={6} align="center" wrap>
                  <Link to={`/users/${r.reported_id}`} style={{ fontWeight: 600, color: 'inherit' }}>{r.reported_name}</Link>
                  {r.reported_verified && <Tag color="blue">Đã xác minh</Tag>}
                  {r.reported_banned && <Tag color="error">Đã khoá</Tag>}
                  {r.status === 'open' && r.reported_open_reports > 1 && <Tag color="warning">{r.reported_open_reports} báo cáo đang mở</Tag>}
                </Flex>
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>{r.reported_email}</Typography.Text>
                <div className="quote">{r.reason}</div>
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>
                  Báo cáo bởi <Link to={`/users/${r.reporter_id}`}>{r.reporter_name}</Link> · {ago(r.created_at)}
                </Typography.Text>
                {r.status !== 'open' && (
                  <div><Typography.Text type="secondary" style={{ fontSize: 12 }}>Xử lý {dt(r.resolved_at)}{r.resolution_note ? ` · ${r.resolution_note}` : ''}</Typography.Text></div>
                )}
              </div>
              {r.status === 'open' && (
                <Flex gap={8} style={{ flex: 'none' }}>
                  <Button onClick={() => dismiss(r)}>Bỏ qua</Button>
                  <Button danger disabled={r.reported_banned} onClick={() => ban(r)}>Khoá tài khoản…</Button>
                </Flex>
              )}
            </div>
          ))}
        </Card>
      ))}
    </>
  );
}
