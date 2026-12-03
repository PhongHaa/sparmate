import { Alert, Card, Col, Row, Skeleton, Statistic, Typography, theme } from 'antd';
import type { ReactNode } from 'react';
import { useNavigate } from 'react-router';

import { errorMessage } from '../api';
import { BarChart } from '../components/BarChart';
import { PageHeader } from '../components/PageHeader';
import { useStats } from '../queries';

function StatCard({ title, value, sub, alert, to }: { title: string; value: number; sub?: ReactNode; alert?: boolean; to?: string }) {
  const navigate = useNavigate();
  const { token } = theme.useToken();
  return (
    <Card
      hoverable={!!to}
      onClick={to ? () => navigate(to) : undefined}
      onKeyDown={to ? (e) => { if (e.key === 'Enter') navigate(to); } : undefined}
      tabIndex={to ? 0 : undefined}
      role={to ? 'link' : undefined}
      style={{ height: '100%' }}
      styles={{ body: { padding: '16px 18px' } }}
    >
      <Statistic title={title} value={value} groupSeparator="." styles={{ content: { fontWeight: 700, color: alert ? token.colorError : undefined } }} />
      {sub && <Typography.Text type="secondary" style={{ fontSize: 12 }}>{sub}</Typography.Text>}
    </Card>
  );
}

export default function Overview() {
  const { data: s, error, isPending } = useStats();
  const pct = s && s.users_total ? Math.round((s.users_verified / s.users_total) * 100) : 0;
  return (
    <>
      <PageHeader title="Tổng quan" subtitle="Số liệu tự cập nhật mỗi 30 giây" />
      {error && <Alert type="error" title={errorMessage(error)} showIcon />}
      {isPending && <Skeleton active paragraph={{ rows: 8 }} />}
      {s && (
        <>
          <Typography.Title level={5} className="section-title" style={{ marginTop: 0 }}>Cần xử lý</Typography.Title>
          <Row gutter={[12, 12]}>
            <Col xs={24} sm={8}><StatCard title="Chờ xác minh" value={s.pending_verifications} alert={s.pending_verifications > 0} to="/verifications" sub={s.pending_verifications ? 'Mở hàng chờ →' : 'Đã xử lý hết'} /></Col>
            <Col xs={24} sm={8}><StatCard title="Báo cáo đang mở" value={s.open_reports} alert={s.open_reports > 0} to="/reports" sub={s.open_reports ? 'Mở hàng chờ →' : 'Không có báo cáo mới'} /></Col>
            <Col xs={24} sm={8}><StatCard title="Trận tranh chấp" value={s.disputed_bouts} alert={s.disputed_bouts > 0} to="/disputes" sub={s.disputed_bouts ? 'Cần phân xử →' : 'Không có tranh chấp'} /></Col>
          </Row>
          <Typography.Title level={5} className="section-title">Cộng đồng</Typography.Title>
          <div className="community-grid">
            <StatCard title="Võ sĩ" value={s.users_total} to="/users" sub={`+${s.users_new_7d} trong 7 ngày`} />
            <StatCard title="Đã xác minh" value={s.users_verified} to="/users?filter=verified" sub={`${pct}% tổng số`} />
            <StatCard title="Bị khoá" value={s.users_banned} to="/users?filter=banned" />
            <StatCard title="Kèo" value={s.matches_total} sub={`+${s.matches_7d} trong 7 ngày`} />
            <StatCard title="Tin nhắn 7 ngày" value={s.messages_7d} />
            <StatCard title="Trận đã đấu" value={s.bouts_completed} sub={`${s.bouts_upcoming} trận sắp diễn ra`} />
            <StatCard title="Phòng tập" value={s.gyms} to="/gyms" />
          </div>
          <Typography.Title level={5} className="section-title">Xu hướng</Typography.Title>
          <Row gutter={[16, 16]}>
            <Col xs={24} lg={12}><BarChart title="Đăng ký mới" series={s.signups_by_day} /></Col>
            <Col xs={24} lg={12}><BarChart title="Trận đã đấu" series={s.bouts_by_day} /></Col>
          </Row>
        </>
      )}
    </>
  );
}
