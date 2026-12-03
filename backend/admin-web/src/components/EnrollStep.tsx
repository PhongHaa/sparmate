import { CopyOutlined } from '@ant-design/icons';
import { Alert, App, Button, Flex, Grid, Input, Typography } from 'antd';
import { useState } from 'react';

import { errorMessage } from '../api';
import type { EnrollResponse } from '../types';
import { useSvgUrl } from './useBlobUrl';

/** Quét mã QR + nhập mã 6 số đầu tiên (dùng cho lời mời và đổi điện thoại). */
export function EnrollStep({ enr, onCode, extra }: { enr: EnrollResponse; onCode: (code: string) => Promise<void>; extra?: React.ReactNode }) {
  const { message } = App.useApp();
  const qr = useSvgUrl(enr.qr_svg);
  const screens = Grid.useBreakpoint();
  const [code, setCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  // Nhấn vào link otpauth:// chỉ có ích khi đang mở trang trên chính điện thoại có app xác thực.
  const onPhone = typeof matchMedia !== 'undefined' && matchMedia('(pointer: coarse)').matches;

  const submit = async (value = code) => {
    if (value.length !== 6 || busy) return;
    setBusy(true);
    setError('');
    try {
      await onCode(value);
    } catch (e) {
      setError(errorMessage(e));
      setCode('');
    } finally {
      setBusy(false);
    }
  };

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(enr.secret.replace(/\s/g, ''));
      message.success('Đã sao chép khoá');
    } catch {
      message.error('Trình duyệt chặn sao chép, hãy chọn và sao chép thủ công.');
    }
  };

  return (
    <div>
      <Flex gap={20} align="center" vertical={!screens.sm} style={{ marginBottom: 20 }}>
        <img className="qr" src={qr} alt="Mã QR để thêm vào app xác thực" width={164} height={164} />
        <div style={{ minWidth: 0, flex: 1 }}>
          <ol className="steps-list">
            <li>Mở Google Authenticator, Microsoft Authenticator, 1Password… trên điện thoại.</li>
            <li>Quét mã QR, hoặc nhập khoá thiết lập:</li>
          </ol>
          <Typography.Text code className="secret">{enr.secret}</Typography.Text>
          <Flex gap={4} wrap style={{ marginTop: 6 }}>
            <Button size="small" type="link" icon={<CopyOutlined />} onClick={copy} style={{ paddingInline: 0 }}>Sao chép khoá</Button>
            {onPhone && enr.otpauth_url.startsWith('otpauth://') && (
              <Button size="small" type="link" href={enr.otpauth_url}>Mở bằng app xác thực</Button>
            )}
          </Flex>
        </div>
      </Flex>
      <Typography.Text strong>Nhập mã 6 số app vừa hiện</Typography.Text>
      <Flex vertical gap={12} style={{ marginTop: 8 }}>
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
        {error && <Alert type="error" title={error} showIcon />}
        <Button type="primary" size="large" block loading={busy} disabled={code.length !== 6} onClick={() => submit()}>Xác nhận</Button>
        {extra}
      </Flex>
    </div>
  );
}
