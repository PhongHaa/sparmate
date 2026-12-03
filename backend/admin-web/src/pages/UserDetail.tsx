import { ArrowLeftOutlined } from '@ant-design/icons';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Alert, App, Button, Card, Col, Descriptions, Empty, Flex, Image, Result, Row, Skeleton, Tag, Typography, theme } from 'antd';
import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router';

import { api, ApiError, errorMessage } from '../api';
import { PageHeader } from '../components/PageHeader';
import { usePrompt } from '../components/prompt';
import { UserAvatar } from '../components/UserAvatar';
import { BOUT_STATUS, discipline, dt, safeSrc, SKILLS } from '../format';
import type { UserDetail as Detail, Verification } from '../types';
import { banUser } from './moderation';
import { SelfieModal } from './Verifications';

const REPORT_STATUS: Record<string, [string, string]> = { open: ['Đang mở', 'warning'], dismissed: ['Bỏ qua', 'default'], actioned: ['Đã xử lý', 'default'] };
const VERIFY_STATUS: Record<string, [string, string]> = { pending: ['Chờ duyệt', 'warning'], approved: ['Đã duyệt', 'success'], rejected: ['Từ chối', 'error'] };

export default function UserDetail() {
  const { id = '' } = useParams();
  const navigate = useNavigate();
  const qc = useQueryClient();
  const prompt = usePrompt();
  const { message } = App.useApp();
  const { token } = theme.useToken();
  const [viewing, setViewing] = useState<Verification | null>(null);
  const { data, error, isPending } = useQuery({
    queryKey: ['user', id],
    queryFn: () => api<Detail>(`/users/${encodeURIComponent(id)}`),
  });
  const back = <Button type="link" icon={<ArrowLeftOutlined />} onClick={() => navigate(-1)} style={{ paddingInline: 0, marginBottom: 4 }}>Người dùng</Button>;

  if (isPending) return <>{back}<Skeleton active avatar paragraph={{ rows: 8 }} /></>;
  if (error || !data) {
    const notFound = error instanceof ApiError && (error.status === 404 || error.status === 400);
    return <Result status={notFound ? '404' : 'error'} title={notFound ? 'Không tìm thấy người dùng' : 'Không tải được'} subTitle={errorMessage(error)} extra={<Link to="/users">Về danh sách</Link>} />;
  }

  const u = data.user;
  const refresh = () => {
    void qc.invalidateQueries({ queryKey: ['user', id] });
    void qc.invalidateQueries({ queryKey: ['users'] });
    void qc.invalidateQueries({ queryKey: ['stats'] });
  };
  const age = u.birth_year ? new Date().getFullYear() - u.birth_year : null;
  const photos = u.photos.map(safeSrc).filter((p): p is string => !!p);

  const unban = async () => {
    const ok = await prompt({
      title: `Mở khoá ${u.display_name}?`,
      description: 'Người này đăng nhập lại được và xuất hiện lại trong Đấu trường. Kèo đã huỷ không được khôi phục.',
      okText: 'Mở khoá',
      onOk: () => api(`/users/${u.id}/unban`, { method: 'POST' }),
    });
    if (ok != null) { message.success('Đã mở khoá'); refresh(); }
  };
  const unverify = async () => {
    const note = await prompt({
      title: `Gỡ dấu xác minh của ${u.display_name}?`,
      description: 'Dấu tích xanh biến mất. Người dùng có thể gửi xác minh lại.',
      okText: 'Gỡ xác minh',
      danger: true,
      input: { label: 'Lý do nội bộ (không bắt buộc)' },
      onOk: (note) => api(`/users/${u.id}/unverify`, { body: { note: note || null } }),
    });
    if (note != null) { message.success('Đã gỡ xác minh'); refresh(); }
  };
  const ban = async () => {
    if (await banUser(prompt, qc, u.id, u.display_name)) message.success(`Đã khoá ${u.display_name}`);
  };

  return (
    <>
      {back}
      <PageHeader
        title={u.display_name}
        subtitle={u.email}
        extra={<>
          {u.verified && <Button onClick={unverify}>Gỡ xác minh</Button>}
          {u.banned_at ? <Button onClick={unban}>Mở khoá</Button> : <Button danger onClick={ban}>Khoá tài khoản…</Button>}
        </>}
      />
      {u.banned_at && <Alert type="error" showIcon style={{ marginBottom: 16 }} title={`Đã khoá từ ${dt(u.banned_at)}`} description={u.ban_reason || 'Không ghi lý do'} />}
      <Row gutter={[16, 16]}>
        <Col xs={24} lg={14}>
          <Flex vertical gap={16}>
            <Card>
              <Flex gap={18} align="center" wrap>
                <UserAvatar id={u.id} name={u.display_name} photo={u.photos[0]} size={72} />
                <div className="grow">
                  <Flex gap={8} align="center"><Typography.Title level={4} style={{ margin: 0 }}>{u.display_name}</Typography.Title>{u.verified && <Tag color="blue">Đã xác minh</Tag>}</Flex>
                  <Typography.Text type="secondary">{u.email}</Typography.Text>
                  <div><Typography.Text type="secondary" copyable={{ text: u.id, tooltips: ['Sao chép ID', 'Đã sao chép'] }} style={{ fontSize: 12 }}>{u.id}</Typography.Text></div>
                  <Flex gap={6} wrap style={{ marginTop: 8 }}>
                    {u.disciplines.map((x) => <Tag key={x} color="volcano" style={{ marginInlineEnd: 0 }}>{discipline(x)}</Tag>)}
                    <Tag style={{ marginInlineEnd: 0 }}>{SKILLS[u.skill_level] ?? u.skill_level}</Tag>
                  </Flex>
                </div>
              </Flex>
              <div className="stat-grid" style={{ background: token.colorBorderSecondary, borderColor: token.colorBorderSecondary }}>
                {[
                  [u.elo, 'Elo'],
                  [`${u.wins}-${u.losses}-${u.draws}`, 'Thắng-Thua-Hoà'],
                  [u.rating_avg != null && u.rating_count ? `★ ${u.rating_avg.toFixed(1)}` : '—', `Uy tín · ${u.rating_count} đánh giá`],
                  [u.matches_count, 'Kèo'],
                ].map(([v, l]) => (
                  <div key={String(l)} style={{ background: token.colorBgContainer }}>
                    <div style={{ fontSize: 18, fontWeight: 700 }}>{v}</div>
                    <Typography.Text type="secondary" style={{ fontSize: 12 }}>{l}</Typography.Text>
                  </div>
                ))}
              </div>
              <Descriptions size="small" column={1} style={{ marginTop: 16 }} items={[
                { key: 'age', label: 'Tuổi', children: age ? `${age} (sinh ${u.birth_year})` : '—' },
                { key: 'w', label: 'Cân nặng', children: u.weight_kg ? `${Math.round(u.weight_kg)} kg` : '—' },
                { key: 'n', label: 'Bỏ kèo', children: u.no_show_count ? <Tag color={u.no_show_count >= 2 ? 'error' : 'warning'}>{u.no_show_count} lần</Tag> : 'Chưa lần nào' },
                { key: 'j', label: 'Tham gia', children: dt(u.created_at) },
                { key: 'b', label: 'Giới thiệu', children: <span style={{ whiteSpace: 'pre-wrap' }}>{u.bio || '—'}</span> },
              ]} />
            </Card>
            {photos.length > 0 && (
              <Card title={`Ảnh hồ sơ (${photos.length})`}>
                <Image.PreviewGroup>
                  <Flex gap={8} wrap>
                    {photos.map((p) => <Image key={p} src={p} width={96} height={128} style={{ objectFit: 'cover', borderRadius: 8 }} referrerPolicy="no-referrer" preview={{ cover: 'Xem' }} />)}
                  </Flex>
                </Image.PreviewGroup>
              </Card>
            )}
            <Card title={`Trận đấu (${data.bouts.length})`} styles={{ body: { padding: 0 } }}>
              {data.bouts.length ? data.bouts.map((b) => {
                const meA = b.user_a === u.id;
                const [oid, oname, ophoto] = meA ? [b.user_b, b.b_name, b.b_photo] : [b.user_a, b.a_name, b.a_photo];
                const [label, color] = BOUT_STATUS[b.status] ?? [b.status, 'default'];
                let result = '';
                if (b.status === 'completed') {
                  const delta = meA ? b.a_elo_delta : b.b_elo_delta;
                  result = `${b.is_draw ? 'Hoà' : b.winner_id === u.id ? 'Thắng' : 'Thua'}${delta != null ? ` · Elo ${delta > 0 ? '+' : ''}${delta}` : ''}`;
                }
                return (
                  <div key={b.id} className="row-item">
                    <UserAvatar id={oid} name={oname} photo={ophoto} size={32} />
                    <div className="grow">
                      <div>vs <Link to={`/users/${oid}`}>{oname}</Link> · {discipline(b.discipline)}</div>
                      <Typography.Text type="secondary" ellipsis style={{ fontSize: 12, display: 'block' }}>{dt(b.scheduled_at)} · {b.venue}</Typography.Text>
                    </div>
                    {result && <span style={{ whiteSpace: 'nowrap' }}>{result}</span>}
                    <Tag color={color} style={{ marginInlineEnd: 0 }}>{label}</Tag>
                  </div>
                );
              }) : <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="Chưa có trận nào" />}
            </Card>
          </Flex>
        </Col>
        <Col xs={24} lg={10}>
          <Flex vertical gap={16}>
            <Card title={`Bị báo cáo (${data.reports_against.length})`} styles={{ body: { padding: 0 } }}>
              {data.reports_against.length ? data.reports_against.map((r) => {
                const [label, color] = REPORT_STATUS[r.status] ?? [r.status, 'default'];
                return (
                  <div key={r.id} className="row-item top">
                    <div className="grow">
                      <div style={{ whiteSpace: 'pre-wrap', wordBreak: 'break-word' }}>{r.reason}</div>
                      <Typography.Text type="secondary" style={{ fontSize: 12 }}>bởi <Link to={`/users/${r.reporter_id}`}>{r.reporter_name}</Link> · {dt(r.created_at)}</Typography.Text>
                      {r.resolution_note && <div><Typography.Text type="secondary" style={{ fontSize: 12 }}>→ {r.resolution_note}</Typography.Text></div>}
                    </div>
                    <Tag color={color} style={{ marginInlineEnd: 0 }}>{label}</Tag>
                  </div>
                );
              }) : <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="Chưa bị ai báo cáo" />}
            </Card>
            <Card title="Xác minh danh tính" styles={{ body: { padding: 0 } }}>
              {data.verifications.length ? data.verifications.map((v) => {
                const [label, color] = VERIFY_STATUS[v.status] ?? [v.status, 'default'];
                return (
                  <div
                    key={v.id}
                    className="row-item clickable-row"
                   
                    role="button"
                    tabIndex={0}
                    onClick={() => setViewing(v)}
                    onKeyDown={(e) => { if (e.key === 'Enter') setViewing(v); }}
                  >
                    <div className="grow">
                      <div>{v.pose}</div>
                      <Typography.Text type="secondary" style={{ fontSize: 12 }}>{dt(v.created_at)}{v.note ? ` · ${v.note}` : ''}</Typography.Text>
                    </div>
                    <Tag color={color} style={{ marginInlineEnd: 0 }}>{label}</Tag>
                  </div>
                );
              }) : <Empty image={Empty.PRESENTED_IMAGE_SIMPLE} description="Chưa gửi yêu cầu xác minh" />}
            </Card>
          </Flex>
        </Col>
      </Row>
      <SelfieModal v={viewing} onClose={() => setViewing(null)} />
    </>
  );
}
