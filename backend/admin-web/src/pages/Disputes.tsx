import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Alert, App, Button, Card, Col, Empty, Flex, Row, Segmented, Skeleton, Typography, theme } from 'antd';
import { useState } from 'react';
import { Link } from 'react-router';

import { api, errorMessage } from '../api';
import { PageHeader } from '../components/PageHeader';
import { usePrompt } from '../components/prompt';
import { UserAvatar } from '../components/UserAvatar';
import { discipline, dt } from '../format';
import type { Bout } from '../types';

type Tab = 'disputed' | 'accepted';
const claim = (b: Bout, r: string | null) => ({ a_win: `${b.a_name} thắng`, b_win: `${b.b_name} thắng`, draw: 'Hoà' }[r ?? ''] ?? 'Chưa báo');

function Side({ id, name, photo, elo, right }: { id: string; name: string; photo: string | null; elo: number; right?: boolean }) {
  return (
    <Flex className="fighter" gap={12} align="center" style={{ flexDirection: right ? 'row-reverse' : 'row', textAlign: right ? 'right' : 'left', minWidth: 0 }}>
      <UserAvatar id={id} name={name} photo={photo} size={48} />
      <div style={{ minWidth: 0 }}>
        <Link to={`/users/${id}`} style={{ fontWeight: 600, color: 'inherit' }}>{name}</Link>
        <div><Typography.Text type="secondary">Elo {elo}</Typography.Text></div>
      </div>
    </Flex>
  );
}

function DisputeCard({ b }: { b: Bout }) {
  const qc = useQueryClient();
  const prompt = usePrompt();
  const { message } = App.useApp();
  const { token } = theme.useToken();

  const decide = async (outcome: 'a_win' | 'b_win' | 'draw' | 'cancel', label: string) => {
    const note = await prompt({
      title: `${label}?`,
      description: outcome === 'cancel'
        ? 'Trận bị huỷ, không tính Elo. Hai bên nhận thông báo.'
        : 'Kết quả được chốt, Elo của hai bên cập nhật ngay. Hai bên nhận thông báo.',
      okText: label,
      danger: outcome === 'cancel',
      input: { label: 'Ghi chú nội bộ (không bắt buộc)', placeholder: 'VD: đã xem video, trọng tài phòng tập xác nhận' },
      onOk: (note) => api(`/bouts/${b.id}/resolve`, { body: { outcome, note: note || null } }),
    });
    if (note == null) return;
    message.success('Đã phân xử');
    void qc.invalidateQueries({ queryKey: ['disputes'] });
    void qc.invalidateQueries({ queryKey: ['stats'] });
  };

  const border = `1px solid ${token.colorBorderSecondary}`;
  return (
    <Card styles={{ body: { padding: 0 } }}>
      <div className="vs-grid" style={{ padding: '18px 20px' }}>
        <Side id={b.user_a} name={b.a_name} photo={b.a_photo} elo={b.a_elo} />
        <div style={{ textAlign: 'center' }}>
          <Typography.Text strong style={{ fontSize: 18, display: 'block' }}>VS</Typography.Text>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>{discipline(b.discipline)}<br />{dt(b.scheduled_at)}</Typography.Text>
        </div>
        <Side id={b.user_b} name={b.b_name} photo={b.b_photo} elo={b.b_elo} right />
      </div>
      <Typography.Paragraph type="secondary" style={{ padding: '0 20px', margin: '0 0 12px' }}>Địa điểm: {b.venue}</Typography.Paragraph>
      <Row style={{ borderTop: border }}>
        <Col span={12} style={{ padding: '12px 20px', borderInlineEnd: border }}>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>{b.a_name} báo</Typography.Text>
          <div><Typography.Text strong>{claim(b, b.a_report)}</Typography.Text></div>
        </Col>
        <Col span={12} style={{ padding: '12px 20px' }}>
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>{b.b_name} báo</Typography.Text>
          <div><Typography.Text strong>{claim(b, b.b_report)}</Typography.Text></div>
        </Col>
      </Row>
      <Flex gap={8} wrap align="center" style={{ padding: '14px 20px', borderTop: border }}>
        <Typography.Text type="secondary" style={{ marginInlineEnd: 'auto' }}>Kết luận:</Typography.Text>
        <Button onClick={() => decide('a_win', `${b.a_name} thắng`)}>{b.a_name} thắng</Button>
        <Button onClick={() => decide('draw', 'Chốt hoà')}>Hoà</Button>
        <Button onClick={() => decide('b_win', `${b.b_name} thắng`)}>{b.b_name} thắng</Button>
        <Button danger onClick={() => decide('cancel', 'Huỷ trận')}>Huỷ trận</Button>
      </Flex>
    </Card>
  );
}

export default function Disputes() {
  const [tab, setTab] = useState<Tab>('disputed');
  const { data, error, isPending } = useQuery({
    queryKey: ['disputes', tab],
    queryFn: async () => {
      const list = await api<Bout[]>(`/bouts?status=${tab}`);
      // "Quá giờ chưa chốt": trận đã nhận nhưng giờ đấu đã qua.
      return tab === 'accepted' ? list.filter((b) => new Date(b.scheduled_at).getTime() < Date.now()) : list;
    },
  });

  return (
    <>
      <PageHeader
        title="Tranh chấp kết quả"
        subtitle="Hai bên báo kết quả khác nhau, hoặc trận đã qua giờ mà chưa ai chốt."
        extra={<Segmented value={tab} onChange={(v) => setTab(v as Tab)} options={[{ value: 'disputed', label: 'Báo lệch nhau' }, { value: 'accepted', label: 'Quá giờ chưa chốt' }]} />}
      />
      {error && <Alert type="error" title={errorMessage(error)} showIcon />}
      {isPending && <Skeleton active paragraph={{ rows: 6 }} />}
      {data && (data.length ? (
        <Flex vertical gap={16}>{data.map((b) => <DisputeCard key={b.id} b={b} />)}</Flex>
      ) : (
        <Card><Empty description="Không có trận nào cần phân xử" /></Card>
      ))}
    </>
  );
}
