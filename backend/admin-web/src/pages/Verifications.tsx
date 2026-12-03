import { CheckOutlined, CloseOutlined } from '@ant-design/icons';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Alert, App, Button, Card, Col, Descriptions, Empty, Flex, Image, Row, Segmented, Skeleton, Table, Tag, Typography, theme } from 'antd';
import { useEffect, useState } from 'react';
import { Link } from 'react-router';

import { api, errorMessage } from '../api';
import { PageHeader } from '../components/PageHeader';
import { usePrompt } from '../components/prompt';
import { useBlobUrl } from '../components/useBlobUrl';
import { UserAvatar } from '../components/UserAvatar';
import { ago, dt, REJECT_REASONS, safeSrc } from '../format';
import type { Verification, VerificationStatus } from '../types';

const TABS: { value: VerificationStatus; label: string }[] = [
  { value: 'pending', label: 'Chờ duyệt' },
  { value: 'approved', label: 'Đã duyệt' },
  { value: 'rejected', label: 'Từ chối' },
];

export function Selfie({ id, alt, height }: { id: string; alt: string; height?: number }) {
  const { url, error } = useBlobUrl(`/verifications/${id}/selfie`);
  if (error) return <div className="photo-empty">Không tải được ảnh</div>;
  if (!url) return <Skeleton.Image active style={{ width: '100%', height: height ?? 260 }} />;
  return <Image src={url} alt={alt} className="photo-main" rootClassName="photo-wrap" style={height ? { height, aspectRatio: 'auto', objectFit: 'contain' } : undefined} preview={{ cover: 'Phóng to' }} />;
}

function ProfilePhotos({ photos, name }: { photos: string[]; name: string }) {
  const [current, setCurrent] = useState(0);
  if (!photos.length) return <div className="photo-empty">Không có ảnh hồ sơ</div>;
  return (
    <Image.PreviewGroup items={photos} preview={{ current, onChange: setCurrent }}>
      <Image src={photos[current]} alt={`Ảnh hồ sơ của ${name}`} className="photo-main" rootClassName="photo-wrap" referrerPolicy="no-referrer" preview={{ cover: 'Phóng to' }} />
      {photos.length > 1 && (
        <div className="thumbs">
          {photos.map((p, i) => (
            <button key={p} type="button" className={`thumb${i === current ? ' on' : ''}`} onClick={() => setCurrent(i)} aria-label={`Ảnh hồ sơ ${i + 1}`}>
              <img src={p} alt="" referrerPolicy="no-referrer" />
            </button>
          ))}
        </div>
      )}
    </Image.PreviewGroup>
  );
}

function PendingCard({ v }: { v: Verification }) {
  const qc = useQueryClient();
  const prompt = usePrompt();
  const { message } = App.useApp();
  const { token } = theme.useToken();
  const photos = v.photos.map(safeSrc).filter((p): p is string => !!p);
  const done = () => {
    void qc.invalidateQueries({ queryKey: ['verifications'] });
    void qc.invalidateQueries({ queryKey: ['stats'] });
  };
  const approve = useMutation({
    mutationFn: () => api(`/verifications/${v.id}/review`, { body: { approve: true } }),
    onSuccess: () => { message.success(`Đã xác minh ${v.display_name}`); done(); },
    onError: (e) => message.error(errorMessage(e)),
  });
  const reject = async () => {
    const note = await prompt({
      title: `Từ chối xác minh ${v.display_name}?`,
      description: 'Lý do được gửi cho người dùng trong thông báo, họ có thể chụp lại.',
      okText: 'Từ chối',
      danger: true,
      input: { label: 'Lý do', required: true, multiline: true, suggestions: REJECT_REASONS },
      onOk: (note) => api(`/verifications/${v.id}/review`, { body: { approve: false, note } }),
    });
    if (note != null) { message.success('Đã từ chối và báo cho người dùng'); done(); }
  };

  return (
    <Card styles={{ body: { padding: 0 } }} style={{ overflow: 'hidden' }}>
      <Row>
        <Col xs={12} lg={8} style={{ padding: 14, borderInlineEnd: `1px solid ${token.colorBorderSecondary}` }}>
          <div className="cap">Selfie xác minh</div>
          <Selfie id={v.id} alt={`Ảnh selfie của ${v.display_name}`} />
        </Col>
        <Col xs={12} lg={8} style={{ padding: 14, borderInlineEnd: `1px solid ${token.colorBorderSecondary}` }}>
          <div className="cap">Ảnh hồ sơ ({photos.length})</div>
          <ProfilePhotos photos={photos} name={v.display_name} />
        </Col>
        <Col xs={24} lg={8} style={{ padding: 18, display: 'flex', flexDirection: 'column', gap: 14 }}>
          <div>
            <Link to={`/users/${v.user_id}`} style={{ fontSize: 16, fontWeight: 600, color: 'inherit' }}>{v.display_name}</Link>
            <div><Typography.Text type="secondary">{v.email}</Typography.Text></div>
          </div>
          <div>
            <Typography.Text type="secondary" style={{ fontSize: 12 }}>Tư thế yêu cầu</Typography.Text>
            <div style={{ marginTop: 4, padding: '8px 12px', borderRadius: token.borderRadius, fontWeight: 600, lineHeight: 1.45, background: token.colorInfoBg, border: `1px solid ${token.colorInfoBorder}` }}>{v.pose}</div>
          </div>
          <Descriptions size="small" column={1} items={[
            { key: 'sent', label: 'Gửi lúc', children: `${dt(v.created_at)} (${ago(v.created_at)})` },
            { key: 'rej', label: 'Bị từ chối', children: v.previous_rejections ? <Tag color="warning">{v.previous_rejections} lần trước</Tag> : 'Chưa lần nào' },
          ]} />
          <Typography.Text type="secondary" style={{ fontSize: 12 }}>
            Duyệt khi: cùng một người, mặt rõ, đúng tư thế, không phải ảnh chụp lại màn hình.
          </Typography.Text>
          <Flex vertical gap={8} style={{ marginTop: 'auto' }}>
            <Button type="primary" icon={<CheckOutlined />} loading={approve.isPending} onClick={() => approve.mutate()}>Duyệt — đúng người</Button>
            <Button danger icon={<CloseOutlined />} disabled={approve.isPending} onClick={reject}>Từ chối…</Button>
          </Flex>
        </Col>
      </Row>
    </Card>
  );
}

export default function Verifications() {
  const [tab, setTab] = useState<VerificationStatus>('pending');
  const [viewing, setViewing] = useState<Verification | null>(null);
  const { data, error, isPending } = useQuery({
    queryKey: ['verifications', tab],
    queryFn: () => api<Verification[]>(`/verifications?status=${tab}`),
  });

  return (
    <>
      <PageHeader
        title="Xác minh danh tính"
        subtitle="So khuôn mặt trong selfie với ảnh hồ sơ và kiểm tra đúng tư thế."
        extra={<Segmented options={TABS} value={tab} onChange={(v) => setTab(v as VerificationStatus)} />}
      />
      {error && <Alert type="error" title={errorMessage(error)} showIcon />}
      {isPending && <Skeleton active paragraph={{ rows: 6 }} />}
      {data && tab === 'pending' && (data.length ? (
        <Flex vertical gap={16}>
          <Typography.Text type="secondary">{data.length} yêu cầu, cũ nhất ở trên.</Typography.Text>
          {data.map((v) => <PendingCard key={v.id} v={v} />)}
        </Flex>
      ) : (
        <Card><Empty description="Hàng chờ xác minh đã trống" /></Card>
      ))}
      {data && tab !== 'pending' && (
        <Card styles={{ body: { padding: 0 } }}>
          <Table<Verification>
            rowKey="id"
            dataSource={data}
            pagination={{ pageSize: 50, hideOnSinglePage: true }}
            scroll={{ x: 760 }}
            locale={{ emptyText: <Empty description="Chưa có gì ở đây" /> }}
            columns={[
              { title: 'Võ sĩ', key: 'user', render: (_, v) => (
                <Flex gap={10} align="center">
                  <UserAvatar id={v.user_id} name={v.display_name} photo={v.photos[0]} size={32} />
                  <div style={{ minWidth: 0 }}><Link to={`/users/${v.user_id}`}>{v.display_name}</Link><div><Typography.Text type="secondary" style={{ fontSize: 12 }}>{v.email}</Typography.Text></div></div>
                </Flex>
              ) },
              { title: 'Tư thế', dataIndex: 'pose' },
              { title: 'Ghi chú', dataIndex: 'note', render: (n) => n || '—' },
              { title: 'Gửi lúc', dataIndex: 'created_at', render: dt, width: 150 },
              { title: 'Xử lý lúc', dataIndex: 'reviewed_at', render: dt, width: 150 },
              { title: '', key: 'a', width: 100, render: (_, v) => <Button type="link" onClick={() => setViewing(v)}>Xem ảnh</Button> },
            ]}
          />
        </Card>
      )}
      <SelfieModal v={viewing} onClose={() => setViewing(null)} />
    </>
  );
}

/** Xem selfie đã xử lý (phóng to toàn màn hình). */
export function SelfieModal({ v, onClose }: { v: Verification | null; onClose: () => void }) {
  return v ? <SelfiePreview key={v.id} v={v} onClose={onClose} /> : null;
}

function SelfiePreview({ v, onClose }: { v: Verification; onClose: () => void }) {
  const { url, error } = useBlobUrl(`/verifications/${v.id}/selfie`);
  const { message } = App.useApp();
  useEffect(() => {
    if (error) {
      message.error('Không tải được ảnh selfie');
      onClose();
    }
  }, [error, message, onClose]);
  if (!url) return null;
  return (
    <Image
      style={{ display: 'none' }}
      src={url}
      alt={`Selfie của ${v.display_name}`}
      preview={{ open: true, onOpenChange: (o) => { if (!o) onClose(); } }}
    />
  );
}
