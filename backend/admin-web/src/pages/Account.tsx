import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Alert, App, Button, Card, Col, Descriptions, Flex, Form, Input, Modal, Row, Skeleton, Tag, Typography } from 'antd';
import type { ReactNode } from 'react';
import { useEffect, useState } from 'react';

import { api, errorMessage } from '../api';
import { useAuth } from '../auth/AuthProvider';
import { EnrollStep } from '../components/EnrollStep';
import { PageHeader } from '../components/PageHeader';
import { usePrompt } from '../components/prompt';
import { RecoveryCodes } from '../components/RecoveryCodes';
import { UserAvatar } from '../components/UserAvatar';
import { ago, d, device, dt, ROLES } from '../format';
import type { AdminProfile, AdminSession, EnrollResponse } from '../types';

function Setting({ title, desc, action }: { title: ReactNode; desc: ReactNode; action: ReactNode }) {
  return (
    <div className="row-item" style={{ padding: '16px 20px', flexWrap: 'wrap' }}>
      <div className="grow" style={{ minWidth: 220 }}>
        <Typography.Text strong>{title}</Typography.Text>
        <div><Typography.Text type="secondary" style={{ fontSize: 13 }}>{desc}</Typography.Text></div>
      </div>
      {action}
    </div>
  );
}

export default function Account() {
  const { setMe } = useAuth();
  const qc = useQueryClient();
  const prompt = usePrompt();
  const { message } = App.useApp();
  const [modal, setModal] = useState<'password' | 'codes' | 'device' | null>(null);
  const profile = useQuery({ queryKey: ['me'], queryFn: () => api<AdminProfile>('/session') });
  const sessions = useQuery({ queryKey: ['me', 'sessions'], queryFn: () => api<AdminSession[]>('/me/sessions') });

  useEffect(() => { if (profile.data) setMe(profile.data); }, [profile.data, setMe]);
  const refresh = () => void qc.invalidateQueries({ queryKey: ['me'] });

  const me = profile.data;
  if (profile.error) return <Alert type="error" title={errorMessage(profile.error)} showIcon />;
  if (!me) return <Skeleton active avatar paragraph={{ rows: 8 }} />;

  const others = (sessions.data ?? []).filter((s) => !s.current).length;
  const left = me.recovery_codes_left;

  const revokeOthers = async () => {
    const ok = await prompt({
      title: `Đăng xuất ${others} phiên khác?`,
      description: 'Các trình duyệt khác phải đăng nhập lại bằng mật khẩu và mã 2FA.',
      okText: 'Đăng xuất',
      danger: true,
      onOk: () => api('/me/sessions/revoke-others', { method: 'POST' }),
    });
    if (ok != null) { message.success('Đã đăng xuất các phiên khác'); refresh(); }
  };
  const revoke = async (s: AdminSession) => {
    try {
      await api(`/me/sessions/${s.id}`, { method: 'DELETE' });
      message.success('Đã đăng xuất phiên');
      refresh();
    } catch (e) {
      message.error(errorMessage(e));
    }
  };

  return (
    <>
      <PageHeader title="Tài khoản của tôi" subtitle="Mật khẩu, xác thực 2 lớp và các phiên đăng nhập." />
      <Flex vertical gap={16}>
        <Card>
          <Row gutter={[18, 12]} align="middle">
            <Col flex="none"><UserAvatar id={me.id} name={me.name} size={64} /></Col>
            <Col flex="auto">
              <Typography.Title level={4} style={{ margin: 0 }}>{me.name}</Typography.Title>
              <Typography.Text type="secondary">{me.email}</Typography.Text>
              <Flex gap={6} style={{ marginTop: 8 }}>
                <Tag color={me.role === 'owner' ? 'volcano' : 'blue'}>{ROLES[me.role]}</Tag>
                <Tag color="success">2FA đang bật</Tag>
              </Flex>
            </Col>
            <Col flex="none">
              <Descriptions size="small" column={1} items={[
                { key: 'l', label: 'Đăng nhập', children: dt(me.last_login_at) },
                { key: 'c', label: 'Tạo lúc', children: d(me.created_at) },
              ]} />
            </Col>
          </Row>
        </Card>

        <Card title="Bảo mật" styles={{ body: { padding: 0 } }}>
          <Setting title="Mật khẩu" desc="Đổi mật khẩu sẽ đăng xuất mọi phiên khác." action={<Button onClick={() => setModal('password')}>Đổi mật khẩu</Button>} />
          <Setting title="App xác thực" desc="Đổi điện thoại thì chuyển mã sang máy mới tại đây. Máy cũ hết dùng được khi bạn xác nhận xong." action={<Button onClick={() => setModal('device')}>Đổi thiết bị</Button>} />
          <Setting
            title={<>Mã khôi phục {left <= 3 && <Tag color="warning" style={{ marginInlineStart: 6 }}>{left === 0 ? 'Đã hết' : 'Sắp hết'}</Tag>}</>}
            desc={`Còn ${left}/10 mã chưa dùng. Dùng khi mất điện thoại, mỗi mã một lần.`}
            action={<Button onClick={() => setModal('codes')}>Tạo bộ mới</Button>}
          />
        </Card>

        <Card
          title="Phiên đăng nhập"
          extra={others > 0 && <Button danger size="small" onClick={revokeOthers}>Đăng xuất các phiên khác</Button>}
          styles={{ body: { padding: 0 } }}
        >
          {sessions.isPending && <Skeleton active style={{ padding: 16 }} />}
          {sessions.data?.map((s) => (
            <div key={s.id} className="row-item" style={{ padding: '12px 20px' }}>
              <div className="grow">
                <Flex gap={8} align="center"><Typography.Text strong>{device(s.user_agent)}</Typography.Text>{s.current && <Tag color="success">Phiên này</Tag>}</Flex>
                <Typography.Text type="secondary" style={{ fontSize: 12 }}>IP {s.ip || '?'} · đăng nhập {dt(s.created_at)} · hoạt động {ago(s.last_seen_at)}</Typography.Text>
              </div>
              {!s.current && <Button type="link" danger onClick={() => revoke(s)}>Đăng xuất</Button>}
            </div>
          ))}
        </Card>
      </Flex>

      {modal === 'password' && <PasswordModal email={me.email} onClose={() => setModal(null)} onDone={() => { setModal(null); message.success('Đã đổi mật khẩu. Các phiên khác đã bị đăng xuất.'); refresh(); }} />}
      {modal === 'codes' && <CodesModal email={me.email} onClose={() => { setModal(null); refresh(); }} />}
      {modal === 'device' && <DeviceModal onClose={() => setModal(null)} onDone={() => { setModal(null); message.success('Đã chuyển xác thực 2 lớp sang thiết bị mới'); refresh(); }} />}
    </>
  );
}

function PasswordModal({ email, onClose, onDone }: { email: string; onClose: () => void; onDone: () => void }) {
  const [form] = Form.useForm<{ current: string; next: string; confirm: string; code: string }>();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  return (
    <Modal open title="Đổi mật khẩu" okText="Đổi mật khẩu" cancelText="Huỷ" confirmLoading={busy} onOk={() => form.submit()} onCancel={onClose} destroyOnHidden>
      <Typography.Paragraph type="secondary">Các phiên đăng nhập khác sẽ bị đăng xuất.</Typography.Paragraph>
      <Form
        form={form}
        layout="vertical"
        requiredMark={false}
        onFinish={async (v) => {
          setBusy(true);
          setError('');
          try {
            await api('/me/password', { body: { current_password: v.current, new_password: v.next, code: v.code } });
            onDone();
          } catch (e) {
            setError(errorMessage(e));
            form.setFieldValue('code', '');
          } finally {
            setBusy(false);
          }
        }}
      >
        <input type="email" autoComplete="username" value={email} readOnly hidden />
        <Form.Item name="current" label="Mật khẩu hiện tại" rules={[{ required: true, message: 'Nhập mật khẩu hiện tại' }]}>
          <Input.Password autoComplete="current-password" autoFocus />
        </Form.Item>
        <Form.Item name="next" label="Mật khẩu mới" extra="Ít nhất 12 ký tự. Nên dùng trình quản lý mật khẩu để tạo." rules={[{ required: true, message: 'Nhập mật khẩu mới' }, { min: 12, message: 'Ít nhất 12 ký tự' }, { max: 128 }]}>
          <Input.Password autoComplete="new-password" />
        </Form.Item>
        <Form.Item
          name="confirm"
          label="Nhập lại mật khẩu mới"
          dependencies={['next']}
          rules={[{ required: true, message: 'Nhập lại mật khẩu mới' }, ({ getFieldValue }) => ({
            validator: (_, v) => (!v || v === getFieldValue('next') ? Promise.resolve() : Promise.reject(new Error('Hai lần nhập chưa khớp'))),
          })]}
        >
          <Input.Password autoComplete="new-password" />
        </Form.Item>
        <Form.Item name="code" label="Mã 6 số từ app xác thực" rules={[{ required: true, len: 6, message: 'Nhập đủ 6 số' }]} style={{ marginBottom: 0 }}>
          <Input.OTP length={6} formatter={(s) => s.replace(/\D/g, '')} />
        </Form.Item>
      </Form>
      {error && <Alert type="error" title={error} showIcon style={{ marginTop: 16 }} />}
    </Modal>
  );
}

function CodesModal({ email, onClose }: { email: string; onClose: () => void }) {
  const [codes, setCodes] = useState<string[] | null>(null);
  const [code, setCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const submit = async (v = code) => {
    if (v.length !== 6 || busy) return;
    setBusy(true);
    setError('');
    try {
      setCodes((await api<{ recovery_codes: string[] }>('/me/recovery-codes', { body: { code: v } })).recovery_codes);
    } catch (e) {
      setError(errorMessage(e));
      setCode('');
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal
      open
      title={codes ? 'Mã khôi phục mới' : 'Tạo bộ mã khôi phục mới'}
      onCancel={codes ? undefined : onClose}
      closable={!codes}
      mask={{ closable: !codes }}
      keyboard={!codes}
      footer={codes ? null : [
        <Button key="c" onClick={onClose}>Huỷ</Button>,
        <Button key="o" type="primary" loading={busy} disabled={code.length !== 6} onClick={() => submit()}>Tạo mã</Button>,
      ]}
      destroyOnHidden
    >
      {codes ? (
        <RecoveryCodes codes={codes} email={email} onDone={onClose} />
      ) : (
        <Flex vertical gap={12}>
          <Typography.Text type="secondary">Các mã cũ sẽ hết hiệu lực. Nhập mã 6 số để xác nhận.</Typography.Text>
          <Input.OTP length={6} size="large" value={code} formatter={(s) => s.replace(/\D/g, '')} onChange={(v) => { setCode(v); void submit(v); }} autoFocus />
          {error && <Alert type="error" title={error} showIcon />}
        </Flex>
      )}
    </Modal>
  );
}

function DeviceModal({ onClose, onDone }: { onClose: () => void; onDone: () => void }) {
  const [enr, setEnr] = useState<EnrollResponse | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  return (
    <Modal open title={enr ? 'Quét mã bằng điện thoại mới' : 'Chuyển sang điện thoại mới'} onCancel={onClose} footer={null} destroyOnHidden width={520}>
      {enr ? (
        <EnrollStep
          enr={enr}
          onCode={async (code) => {
            await api('/me/2fa/finish', { body: { challenge: enr.challenge, code } });
            onDone();
          }}
          extra={<Button block onClick={onClose}>Huỷ</Button>}
        />
      ) : (
        <Form
          layout="vertical"
          requiredMark={false}
          onFinish={async ({ password }: { password: string }) => {
            setBusy(true);
            setError('');
            try {
              setEnr(await api<EnrollResponse>('/me/2fa/start', { body: { password } }));
            } catch (e) {
              setError(errorMessage(e));
            } finally {
              setBusy(false);
            }
          }}
        >
          <Typography.Paragraph type="secondary">Nhập mật khẩu để lấy mã QR mới. Mã trên máy cũ vẫn dùng được cho tới khi bạn xác nhận xong.</Typography.Paragraph>
          <Form.Item name="password" label="Mật khẩu" rules={[{ required: true, message: 'Nhập mật khẩu' }]}>
            <Input.Password autoComplete="current-password" autoFocus />
          </Form.Item>
          {error && <Alert type="error" title={error} showIcon style={{ marginBottom: 16 }} />}
          <Flex gap={8} justify="flex-end">
            <Button onClick={onClose}>Huỷ</Button>
            <Button type="primary" htmlType="submit" loading={busy}>Tiếp tục</Button>
          </Flex>
        </Form>
      )}
    </Modal>
  );
}
