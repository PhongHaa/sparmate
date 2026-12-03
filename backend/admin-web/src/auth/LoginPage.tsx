import { Alert, Button, Flex, Form, Input, Typography } from 'antd';
import { useState } from 'react';

import { api, ApiError, errorMessage } from '../api';
import type { ChallengeResponse, SessionResponse } from '../types';
import { AuthCard } from './AuthCard';
import { LAST_EMAIL_KEY, useAuth } from './AuthProvider';

/** Bước 1: email + mật khẩu. Bước 2: mã 6 số (hoặc mã khôi phục). */
export function LoginPage() {
  const { notice, signIn } = useAuth();
  const [challenge, setChallenge] = useState<string | null>(null);
  const [error, setError] = useState(notice);
  const [busy, setBusy] = useState(false);
  const [form] = Form.useForm<{ email: string; password: string }>();

  const submitPassword = async ({ email, password }: { email: string; password: string }) => {
    setBusy(true);
    setError('');
    try {
      const r = await api<ChallengeResponse>('/auth/login', { body: { email: email.trim(), password }, auth: false });
      localStorage.setItem(LAST_EMAIL_KEY, email.trim());
      setChallenge(r.challenge);
    } catch (e) {
      setError(errorMessage(e));
      form.setFieldValue('password', '');
    } finally {
      setBusy(false);
    }
  };

  if (challenge) {
    return (
      <CodeStep
        challenge={challenge}
        onSession={signIn}
        onRestart={(msg) => { setChallenge(null); setError(msg); }}
      />
    );
  }

  return (
    <AuthCard title="Quản trị SparMate" subtitle="Đăng nhập bằng tài khoản quản trị của bạn.">
      <Form
        form={form}
        layout="vertical"
        requiredMark={false}
        initialValues={{ email: localStorage.getItem(LAST_EMAIL_KEY) ?? '' }}
        onFinish={submitPassword}
      >
        <Form.Item name="email" label="Email" rules={[{ required: true, type: 'email', message: 'Nhập email hợp lệ' }]}>
          <Input autoComplete="username" maxLength={254} autoFocus={!localStorage.getItem(LAST_EMAIL_KEY)} />
        </Form.Item>
        <Form.Item name="password" label="Mật khẩu" rules={[{ required: true, message: 'Nhập mật khẩu' }]}>
          <Input.Password autoComplete="current-password" autoFocus={!!localStorage.getItem(LAST_EMAIL_KEY)} />
        </Form.Item>
        {error && <Alert type="error" title={error} showIcon style={{ marginBottom: 16 }} />}
        <Button type="primary" htmlType="submit" size="large" block loading={busy}>Tiếp tục</Button>
      </Form>
      <Typography.Paragraph type="secondary" style={{ textAlign: 'center', margin: '16px 0 0', fontSize: 13 }}>
        Chưa có tài khoản? Nhờ chủ sở hữu gửi link mời.
      </Typography.Paragraph>
    </AuthCard>
  );
}

function CodeStep({ challenge, onSession, onRestart }: {
  challenge: string; onSession: (s: SessionResponse) => void; onRestart: (msg: string) => void;
}) {
  const [recovery, setRecovery] = useState(false);
  const [code, setCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  const submit = async (value = code) => {
    const v = value.trim();
    if (busy || (recovery ? v.length < 10 : v.length !== 6)) return;
    setBusy(true);
    setError('');
    try {
      onSession(await api<SessionResponse>('/auth/verify', { body: { challenge, code: v }, auth: false }));
    } catch (e) {
      // Hết hạn / quá số lần / bị khoá: quay về bước mật khẩu.
      if (e instanceof ApiError && (e.status === 401 || e.status === 429)) return onRestart(e.message);
      setError(errorMessage(e));
      setCode('');
      setBusy(false);
    }
  };

  const toggle = () => {
    setRecovery(!recovery);
    setCode('');
    setError('');
  };

  return (
    <AuthCard
      title="Xác thực 2 lớp"
      subtitle={recovery
        ? 'Nhập một mã khôi phục bạn đã lưu khi bật 2FA. Mỗi mã chỉ dùng được một lần.'
        : 'Mở app xác thực trên điện thoại và nhập mã 6 số của SparMate Admin.'}
    >
      <Flex vertical gap={14}>
        {recovery ? (
          <Input
            size="large"
            className="recovery-input"
            placeholder="xxxxx-xxxxx"
            value={code}
            maxLength={13}
            autoComplete="off"
            autoFocus
            aria-label="Mã khôi phục"
            onChange={(e) => setCode(e.target.value)}
            onPressEnter={() => submit()}
          />
        ) : (
          <Input.OTP
            length={6}
            size="large"
            value={code}
            formatter={(s) => s.replace(/\D/g, '')}
            onChange={(v) => { setCode(v); void submit(v); }}
            disabled={busy}
            autoFocus
            aria-label="Mã 6 số từ app xác thực"
          />
        )}
        {error && <Alert type="error" title={error} showIcon />}
        <Button type="primary" size="large" block loading={busy} onClick={() => submit()}>Đăng nhập</Button>
        <Flex justify="space-between" wrap gap={8}>
          <Button type="link" style={{ paddingInline: 0 }} onClick={toggle}>
            {recovery ? 'Dùng mã từ app xác thực' : 'Mất điện thoại? Dùng mã khôi phục'}
          </Button>
          <Button type="link" style={{ paddingInline: 0 }} onClick={() => onRestart('')}>Quay lại</Button>
        </Flex>
      </Flex>
    </AuthCard>
  );
}
