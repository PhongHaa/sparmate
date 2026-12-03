import { Alert, Button, Flex, Form, Input, Spin } from 'antd';
import { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router';

import { api, ApiError, errorMessage, tokenStore } from '../api';
import { EnrollStep } from '../components/EnrollStep';
import { RecoveryCodes } from '../components/RecoveryCodes';
import { ROLES } from '../format';
import type { EnrollResponse, InviteInfo, SessionResponse } from '../types';
import { AuthCard } from './AuthCard';
import { useAuth } from './AuthProvider';

const STEPS = ['Mật khẩu', 'Bật 2FA', 'Mã khôi phục'];

/** Nhận lời mời: đặt mật khẩu → quét QR + nhập mã → lưu mã khôi phục. */
export function InvitePage() {
  const { token = '' } = useParams();
  const navigate = useNavigate();
  const { signIn } = useAuth();
  const [info, setInfo] = useState<InviteInfo | null>(null);
  const [loadError, setLoadError] = useState<ApiError | null>(null);
  const [attempt, setAttempt] = useState(0);
  const [enr, setEnr] = useState<EnrollResponse | null>(null);
  const [session, setSession] = useState<SessionResponse | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    setLoadError(null);
    setInfo(null);
    if (!/^[0-9a-f]{64}$/.test(token)) {
      setLoadError(new ApiError('Link mời không đúng định dạng. Hãy mở đúng link chủ sở hữu gửi.', 400));
      return;
    }
    api<InviteInfo>('/auth/invite', { body: { token }, auth: false })
      .then((i) => { if (!cancelled) setInfo(i); })
      .catch((e: ApiError) => { if (!cancelled) setLoadError(e); });
    return () => { cancelled = true; };
  }, [token, attempt]);

  const leave = () => navigate('/', { replace: true });

  if (loadError) {
    const later = loadError.status === 429 || loadError.status === 0 || loadError.status >= 500;
    return (
      <AuthCard title={later ? 'Chưa mở được link mời' : 'Link mời không dùng được'} subtitle={loadError.message}>
        <Flex vertical gap={8}>
          {later && <Button type="primary" block onClick={() => setAttempt((a) => a + 1)}>Thử lại</Button>}
          <Button block onClick={leave}>Về trang đăng nhập</Button>
        </Flex>
      </AuthCard>
    );
  }
  if (!info) {
    return <AuthCard title="Đang kiểm tra link mời…"><Flex justify="center"><Spin /></Flex></AuthCard>;
  }

  if (session?.recovery_codes) {
    return (
      <AuthCard title="Lưu mã khôi phục" subtitle="Dùng khi mất điện thoại để vẫn đăng nhập được." step={{ current: 2, items: STEPS }} wide>
        <RecoveryCodes
          codes={session.recovery_codes}
          email={session.admin.email}
          doneText="Vào trang quản trị"
          onDone={() => { signIn(session); navigate('/', { replace: true }); }}
        />
      </AuthCard>
    );
  }

  if (enr) {
    return (
      <AuthCard title="Bật xác thực 2 lớp" subtitle="Bắt buộc với mọi quản trị viên." step={{ current: 1, items: STEPS }} wide>
        <EnrollStep
          enr={enr}
          onCode={async (code) => {
            const s = await api<SessionResponse>('/auth/invite/finish', { body: { challenge: enr.challenge, code }, auth: false });
            // Lưu token ngay (phiên đã tạo trên máy chủ) nhưng chỉ vào trang sau khi người dùng xác nhận đã lưu mã.
            tokenStore.set(s.token);
            setSession(s);
          }}
        />
      </AuthCard>
    );
  }

  return (
    <AuthCard
      title={`Chào ${info.name}`}
      subtitle={`Bạn được mời làm ${(ROLES[info.role] ?? info.role).toLowerCase()} trang quản trị SparMate. Đặt mật khẩu để bắt đầu.`}
      step={{ current: 0, items: STEPS }}
    >
      <Form
        layout="vertical"
        requiredMark={false}
        onFinish={async ({ password }: { password: string }) => {
          setBusy(true);
          setError('');
          try {
            setEnr(await api<EnrollResponse>('/auth/invite/start', { body: { token, password }, auth: false }));
          } catch (e) {
            setError(errorMessage(e));
          } finally {
            setBusy(false);
          }
        }}
      >
        <Form.Item label="Email">
          <Input value={info.email} readOnly autoComplete="username" />
        </Form.Item>
        <Form.Item
          name="password"
          label="Mật khẩu"
          extra="Ít nhất 12 ký tự. Nên dùng trình quản lý mật khẩu để tạo."
          rules={[{ required: true, message: 'Nhập mật khẩu' }, { min: 12, message: 'Mật khẩu cần ít nhất 12 ký tự' }, { max: 128, message: 'Tối đa 128 ký tự' }]}
        >
          <Input.Password autoComplete="new-password" autoFocus />
        </Form.Item>
        <Form.Item
          name="confirm"
          label="Nhập lại mật khẩu"
          dependencies={['password']}
          rules={[
            { required: true, message: 'Nhập lại mật khẩu' },
            ({ getFieldValue }) => ({
              validator: (_, v) => (!v || v === getFieldValue('password') ? Promise.resolve() : Promise.reject(new Error('Hai lần nhập chưa khớp'))),
            }),
          ]}
        >
          <Input.Password autoComplete="new-password" />
        </Form.Item>
        {error && <Alert type="error" title={error} showIcon style={{ marginBottom: 16 }} />}
        <Button type="primary" htmlType="submit" size="large" block loading={busy}>Tiếp tục</Button>
      </Form>
    </AuthCard>
  );
}
