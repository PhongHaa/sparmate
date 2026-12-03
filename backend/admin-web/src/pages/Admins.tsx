import { CheckOutlined, CopyOutlined, PlusOutlined } from '@ant-design/icons';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Alert, App, Button, Card, Flex, Form, Input, Modal, Radio, Space, Table, Tag, Typography } from 'antd';
import type { RadioGroupProps } from 'antd';
import { useState } from 'react';
import { Link } from 'react-router';

import { api, errorMessage } from '../api';
import { useAuth } from '../auth/AuthProvider';
import { PageHeader } from '../components/PageHeader';
import { usePrompt } from '../components/prompt';
import { UserAvatar } from '../components/UserAvatar';
import { ago, dt, ROLES } from '../format';
import type { AdminAccount, InviteLink, Role } from '../types';

const inviteUrl = (token: string) => `${location.origin}/admin/#/invite/${token}`;

const ROLE_OPTIONS = [
  { value: 'moderator', label: 'Kiểm duyệt viên', desc: 'Xác minh, báo cáo, tranh chấp, người dùng, phòng tập.' },
  { value: 'owner', label: 'Chủ sở hữu', desc: 'Toàn quyền, kể cả quản lý quản trị viên.' },
];

// Form.Item truyền value/onChange vào con trực tiếp: phải chuyển tiếp xuống Radio.Group.
function RolePicker(props: { value?: Role; onChange?: RadioGroupProps['onChange'] }) {
  return (
    <Radio.Group {...props} style={{ width: '100%' }}>
      <Flex vertical gap={8}>
        {ROLE_OPTIONS.map((r) => (
          <Radio key={r.value} value={r.value}>
            <strong>{r.label}</strong>
            <div><Typography.Text type="secondary" style={{ fontSize: 12 }}>{r.desc}</Typography.Text></div>
          </Radio>
        ))}
      </Flex>
    </Radio.Group>
  );
}

export default function Admins() {
  const { me } = useAuth();
  const qc = useQueryClient();
  const prompt = usePrompt();
  const { message } = App.useApp();
  const [inviting, setInviting] = useState(false);
  const [editing, setEditing] = useState<AdminAccount | null>(null);
  const [link, setLink] = useState<(InviteLink & { name: string }) | null>(null);
  const { data, error, isPending } = useQuery({ queryKey: ['admins'], queryFn: () => api<AdminAccount[]>('/admins') });

  const refresh = () => void qc.invalidateQueries({ queryKey: ['admins'] });
  const act = async (a: AdminAccount, path: string, ok: string) => {
    try {
      await api(`/admins/${a.id}/${path}`, { method: 'POST' });
      message.success(ok);
      refresh();
    } catch (e) {
      message.error(errorMessage(e));
    }
  };
  const disable = async (a: AdminAccount) => {
    const ok = await prompt({
      title: `Vô hiệu hoá ${a.name}?`,
      description: 'Đăng xuất ngay trên mọi thiết bị và không đăng nhập được nữa. Nhật ký thao tác của họ vẫn được giữ. Có thể bật lại sau.',
      okText: 'Vô hiệu hoá',
      danger: true,
      onOk: () => api(`/admins/${a.id}/disable`, { method: 'POST' }),
    });
    if (ok != null) { message.success(`Đã vô hiệu hoá ${a.name}`); refresh(); }
  };
  const reset = async (a: AdminAccount) => {
    const invited = a.status === 'invited';
    let result: InviteLink | null = null;
    const ok = await prompt({
      title: invited ? `Tạo link mời mới cho ${a.name}?` : `Đặt lại mật khẩu và 2FA của ${a.name}?`,
      description: invited
        ? 'Link cũ sẽ hết hiệu lực.'
        : `${a.name} bị đăng xuất ngay; mật khẩu, app xác thực và mã khôi phục cũ bị xoá. Bạn nhận link mới để gửi cho họ thiết lập lại.`,
      okText: invited ? 'Tạo link' : 'Đặt lại',
      danger: !invited,
      onOk: async () => { result = await api<InviteLink>(`/admins/${a.id}/reset`, { method: 'POST' }); },
    });
    if (ok != null && result) { refresh(); setLink({ ...(result as InviteLink), name: a.name }); }
  };

  const status = (a: AdminAccount) => {
    if (a.status === 'disabled') return <Tag color="error">Vô hiệu</Tag>;
    if (a.status === 'invited') {
      const expired = !a.invite_expires_at || new Date(a.invite_expires_at).getTime() < Date.now();
      return (
        <div>
          <Tag color={expired ? 'warning' : 'processing'}>{expired ? 'Link mời hết hạn' : 'Chờ thiết lập'}</Tag>
          {!expired && <div><Typography.Text type="secondary" style={{ fontSize: 12 }}>Link hết hạn {dt(a.invite_expires_at)}</Typography.Text></div>}
        </div>
      );
    }
    return (
      <div>
        {a.locked_until ? <Tag color="warning">Tạm khoá đến {dt(a.locked_until)}</Tag> : <Tag color="success">Hoạt động</Tag>}
        <div><Typography.Text type="secondary" style={{ fontSize: 12 }}>{a.active_sessions ? `${a.active_sessions} phiên đang mở` : 'Không có phiên mở'}</Typography.Text></div>
      </div>
    );
  };

  const actions = (a: AdminAccount) => {
    if (a.id === me?.id) return <Link to="/account">Tài khoản của tôi</Link>;
    return (
      <Flex gap={6} wrap justify="flex-end">
        <Button size="small" onClick={() => setEditing(a)}>Sửa</Button>
        {a.locked_until && <Button size="small" onClick={() => act(a, 'unlock', `Đã mở khoá ${a.name}`)}>Mở khoá</Button>}
        {a.status !== 'disabled' && <Button size="small" onClick={() => reset(a)}>{a.status === 'invited' ? 'Tạo link mới' : 'Đặt lại 2FA'}</Button>}
        {a.status === 'disabled'
          ? <Button size="small" onClick={() => act(a, 'enable', `Đã bật lại ${a.name}`)}>Bật lại</Button>
          : <Button size="small" danger onClick={() => disable(a)}>Vô hiệu hoá</Button>}
      </Flex>
    );
  };

  return (
    <>
      <PageHeader
        title="Quản trị viên"
        subtitle="Mỗi người một tài khoản riêng, bắt buộc xác thực 2 lớp."
        extra={<Button type="primary" icon={<PlusOutlined />} onClick={() => setInviting(true)}>Mời quản trị viên</Button>}
      />
      {error && <Alert type="error" title={errorMessage(error)} showIcon style={{ marginBottom: 12 }} />}
      <Card styles={{ body: { padding: 0 } }}>
        <Table<AdminAccount>
          rowKey="id"
          loading={isPending}
          dataSource={data}
          pagination={false}
          scroll={{ x: 900 }}
          columns={[
            { title: 'Quản trị viên', key: 'who', render: (_, a) => (
              <Flex gap={10} align="center">
                <UserAvatar id={a.id} name={a.name} size={32} />
                <div style={{ minWidth: 0 }}>
                  <Flex gap={6} align="center"><Typography.Text strong style={{ whiteSpace: 'nowrap' }}>{a.name}</Typography.Text>{a.id === me?.id && <Tag style={{ marginInlineEnd: 0 }}>Bạn</Tag>}</Flex>
                  <Typography.Text type="secondary" style={{ fontSize: 12 }}>{a.email}</Typography.Text>
                </div>
              </Flex>
            ) },
            { title: 'Vai trò', dataIndex: 'role', width: 150, render: (r: Role) => <Tag color={r === 'owner' ? 'volcano' : 'blue'}>{ROLES[r]}</Tag> },
            { title: 'Trạng thái', key: 'status', width: 210, render: (_, a) => status(a) },
            { title: 'Đăng nhập gần nhất', dataIndex: 'last_login_at', width: 170, className: 'nowrap', render: (v: string | null) => <Typography.Text type="secondary">{v ? ago(v) : 'Chưa đăng nhập'}</Typography.Text> },
            { title: '', key: 'actions', width: 300, align: 'right', render: (_, a) => actions(a) },
          ]}
        />
      </Card>
      <Typography.Paragraph type="secondary" style={{ margin: '14px 4px', fontSize: 13 }}>
        Mất quyền truy cập toàn bộ chủ sở hữu? Chạy trên máy chủ: <Typography.Text code>dam-nhau-api admin-invite &lt;email&gt;</Typography.Text>
      </Typography.Paragraph>
      <InviteModal open={inviting} onClose={() => setInviting(false)} onCreated={(l) => { setInviting(false); refresh(); setLink(l); }} />
      {editing && <EditModal admin={editing} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); refresh(); message.success('Đã lưu'); }} />}
      <LinkModal link={link} onClose={() => setLink(null)} />
    </>
  );
}

function InviteModal({ open, onClose, onCreated }: { open: boolean; onClose: () => void; onCreated: (l: InviteLink & { name: string }) => void }) {
  const [form] = Form.useForm<{ email: string; name: string; role: Role }>();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  return (
    <Modal
      open={open}
      title="Mời quản trị viên"
      okText="Tạo link mời"
      cancelText="Huỷ"
      confirmLoading={busy}
      onOk={() => form.submit()}
      onCancel={onClose}
      afterClose={() => { form.resetFields(); setError(''); }}
      destroyOnHidden
    >
      <Typography.Paragraph type="secondary">Bạn sẽ nhận một link dùng một lần. Người được mời tự đặt mật khẩu và bật 2FA.</Typography.Paragraph>
      <Form
        form={form}
        layout="vertical"
        requiredMark={false}
        initialValues={{ role: 'moderator' }}
        onFinish={async (v) => {
          setBusy(true);
          setError('');
          try {
            const l = await api<InviteLink>('/admins', { body: { email: v.email.trim(), name: v.name.trim(), role: v.role } });
            onCreated({ ...l, name: v.name.trim() });
          } catch (e) {
            setError(errorMessage(e));
          } finally {
            setBusy(false);
          }
        }}
      >
        <Form.Item name="email" label="Email" rules={[{ required: true, type: 'email', message: 'Nhập email hợp lệ' }]}>
          <Input maxLength={254} autoComplete="off" placeholder="ten@congty.vn" autoFocus />
        </Form.Item>
        <Form.Item name="name" label="Tên" rules={[{ required: true, whitespace: true, message: 'Nhập tên' }]}>
          <Input maxLength={60} autoComplete="off" placeholder="Tên hiển thị trong nhật ký" />
        </Form.Item>
        <Form.Item name="role" label="Vai trò" style={{ marginBottom: 0 }}><RolePicker /></Form.Item>
      </Form>
      {error && <Alert type="error" title={error} showIcon style={{ marginTop: 16 }} />}
    </Modal>
  );
}

function EditModal({ admin, onClose, onSaved }: { admin: AdminAccount; onClose: () => void; onSaved: () => void }) {
  const [form] = Form.useForm<{ name: string; role: Role }>();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  return (
    <Modal open title={`Sửa ${admin.name}`} okText="Lưu" cancelText="Huỷ" confirmLoading={busy} onOk={() => form.submit()} onCancel={onClose} destroyOnHidden>
      <Typography.Paragraph type="secondary">{admin.email}</Typography.Paragraph>
      <Form
        form={form}
        layout="vertical"
        requiredMark={false}
        initialValues={{ name: admin.name, role: admin.role }}
        onFinish={async (v) => {
          setBusy(true);
          setError('');
          try {
            await api(`/admins/${admin.id}`, { method: 'PATCH', body: { name: v.name.trim(), role: v.role } });
            onSaved();
          } catch (e) {
            setError(errorMessage(e));
          } finally {
            setBusy(false);
          }
        }}
      >
        <Form.Item name="name" label="Tên" rules={[{ required: true, whitespace: true, message: 'Nhập tên' }]}><Input maxLength={60} /></Form.Item>
        <Form.Item name="role" label="Vai trò" style={{ marginBottom: 0 }}><RolePicker /></Form.Item>
      </Form>
      {error && <Alert type="error" title={error} showIcon style={{ marginTop: 16 }} />}
    </Modal>
  );
}

function LinkModal({ link, onClose }: { link: (InviteLink & { name: string }) | null; onClose: () => void }) {
  const url = link ? inviteUrl(link.invite_token) : '';
  const { message } = App.useApp();
  const [copied, setCopied] = useState(false);
  const copy = async () => {
    try {
      if (navigator.clipboard) await navigator.clipboard.writeText(url);
      // http:// (không phải localhost) không có Clipboard API: dùng cách cũ.
      else {
        const input = document.querySelector<HTMLInputElement>('input[aria-label="Link mời"]');
        input?.select();
        if (!document.execCommand('copy')) throw new Error('copy');
      }
      setCopied(true);
    } catch {
      message.warning('Trình duyệt chặn sao chép. Bôi đen link rồi nhấn Ctrl/⌘ + C.');
    }
  };
  return (
    <Modal
      open={!!link}
      title={link ? `Gửi link mời cho ${link.name}` : ''}
      onCancel={onClose}
      afterClose={() => setCopied(false)}
      footer={<Button onClick={onClose}>Xong</Button>}
      destroyOnHidden
      width={560}
    >
      <Typography.Paragraph type="secondary">
        Link dùng một lần, hết hạn {dt(link?.invite_expires_at)}. Gửi qua tin nhắn riêng, không đăng vào nhóm chung. Link sẽ không hiển thị lại.
      </Typography.Paragraph>
      <Space.Compact style={{ width: '100%' }}>
        <Input readOnly value={url} onFocus={(e) => e.target.select()} aria-label="Link mời" style={{ fontFamily: 'ui-monospace, SFMono-Regular, Menlo, monospace', fontSize: 12 }} />
        <Button type="primary" icon={copied ? <CheckOutlined /> : <CopyOutlined />} onClick={copy}>{copied ? 'Đã chép' : 'Sao chép'}</Button>
      </Space.Compact>
    </Modal>
  );
}
