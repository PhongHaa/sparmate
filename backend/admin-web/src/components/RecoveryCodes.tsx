import { CopyOutlined, DownloadOutlined } from '@ant-design/icons';
import { Alert, App, Button, Checkbox, Flex } from 'antd';
import { useState } from 'react';

import { dt } from '../format';

/** Bộ mã khôi phục vừa tạo: chỉ hiện một lần, bắt xác nhận đã lưu. */
export function RecoveryCodes({ codes, email, onDone, doneText = 'Xong' }: { codes: string[]; email: string; onDone: () => void; doneText?: string }) {
  const { message } = App.useApp();
  const [saved, setSaved] = useState(false);
  const text = [
    'Mã khôi phục 2FA · Quản trị SparMate', `Tài khoản: ${email}`, `Tạo lúc: ${dt(new Date().toISOString())}`, '',
    ...codes, '', 'Mỗi mã chỉ dùng được một lần, thay cho mã 6 số khi mất điện thoại.',
  ].join('\n');

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(text);
      message.success('Đã sao chép mã khôi phục');
    } catch {
      message.error('Trình duyệt chặn sao chép, hãy tải tệp .txt.');
    }
  };
  const download = () => {
    const url = URL.createObjectURL(new Blob([text], { type: 'text/plain;charset=utf-8' }));
    const a = document.createElement('a');
    a.href = url;
    a.download = 'dam-nhau-ma-khoi-phuc.txt';
    document.body.append(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  };

  return (
    <Flex vertical gap={14}>
      <Alert type="warning" showIcon title="Lưu các mã này ở nơi an toàn (trình quản lý mật khẩu). Đây là lần duy nhất chúng được hiển thị." />
      <div className="recovery-grid">{codes.map((c) => <span key={c}>{c}</span>)}</div>
      <Flex gap={8}>
        <Button block icon={<CopyOutlined />} onClick={copy}>Sao chép</Button>
        <Button block icon={<DownloadOutlined />} onClick={download}>Tải tệp .txt</Button>
      </Flex>
      <Checkbox checked={saved} onChange={(e) => setSaved(e.target.checked)}>Tôi đã lưu mã khôi phục ở nơi an toàn</Checkbox>
      <Button type="primary" size="large" block disabled={!saved} onClick={onDone}>{doneText}</Button>
    </Flex>
  );
}
