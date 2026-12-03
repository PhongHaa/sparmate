import { Card, Flex, Steps, Typography } from 'antd';
import type { ReactNode } from 'react';
import { useEffect } from 'react';

import { LogoMark } from '../components/LogoMark';

/** Khung thẻ ở giữa màn hình cho đăng nhập / nhận lời mời. */
export function AuthCard({ title, subtitle, step, wide, children }: {
  title: ReactNode; subtitle?: ReactNode; step?: { current: number; items: string[] }; wide?: boolean; children?: ReactNode;
}) {
  useEffect(() => {
    if (typeof title === 'string') document.title = title.includes('SparMate') ? title : `${title} · Quản trị SparMate`;
  }, [title]);
  return (
    <Flex className="auth-page" align="center" justify="center">
      <Card className="auth-card" style={{ width: wide ? 480 : 400 }}>
        <div className="app-mark"><LogoMark /></div>
        {step && (
          <Steps size="small" titlePlacement="vertical" current={step.current} items={step.items.map((t) => ({ title: t }))} style={{ margin: '18px 0 4px' }} responsive={false} />
        )}
        <Typography.Title level={3} style={{ margin: '16px 0 4px' }}>{title}</Typography.Title>
        {subtitle && <Typography.Paragraph type="secondary">{subtitle}</Typography.Paragraph>}
        {children}
      </Card>
    </Flex>
  );
}
