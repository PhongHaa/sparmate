import { Flex, Typography } from 'antd';
import type { ReactNode } from 'react';
import { useEffect } from 'react';

export function PageHeader({ title, subtitle, extra, docTitle }: { title: ReactNode; subtitle?: ReactNode; extra?: ReactNode; docTitle?: string }) {
  useEffect(() => {
    const t = docTitle ?? (typeof title === 'string' ? title : '');
    document.title = t ? `${t} · Quản trị SparMate` : 'Quản trị · SparMate';
  }, [title, docTitle]);
  return (
    <Flex className="page-header" justify="space-between" align="flex-end" gap={16} wrap>
      <div style={{ minWidth: 0 }}>
        <Typography.Title level={3} style={{ margin: 0 }}>{title}</Typography.Title>
        {subtitle && <Typography.Text type="secondary">{subtitle}</Typography.Text>}
      </div>
      {extra && <Flex gap={8} wrap align="center">{extra}</Flex>}
    </Flex>
  );
}
