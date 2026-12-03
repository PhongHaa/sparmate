import { Card, Flex, Tooltip, Typography, theme } from 'antd';

import { d } from '../format';
import type { DayCount } from '../types';

/** Biểu đồ cột 14 ngày, nhẹ, không cần thư viện biểu đồ. */
export function BarChart({ title, series }: { title: string; series: DayCount[] }) {
  const { token } = theme.useToken();
  const max = Math.max(1, ...series.map((x) => x.count));
  const total = series.reduce((a, x) => a + x.count, 0);
  const label = (day: string) => `${day.slice(8, 10)}/${day.slice(5, 7)}`;
  return (
    <Card title={title} extra={<Typography.Text type="secondary">{total} trong 14 ngày</Typography.Text>}>
      <Flex align="flex-end" gap={6} style={{ height: 140 }} role="img" aria-label={`${title}: ${series.map((x) => `${d(x.day)} ${x.count}`).join(', ')}`}>
        {series.map((x) => (
          <Tooltip key={x.day} title={`${d(x.day)}: ${x.count}`}>
            <Flex vertical align="center" justify="flex-end" gap={4} style={{ flex: 1, height: '100%' }}>
              <span style={{ fontSize: 11, color: token.colorTextSecondary, minHeight: 14 }}>{x.count || ''}</span>
              <div
                style={{
                  width: '100%', maxWidth: 26, borderRadius: '4px 4px 2px 2px', minHeight: 2,
                  height: `${Math.max(2, (x.count / max) * 100)}%`,
                  background: x.count ? token.colorPrimary : token.colorFillSecondary,
                }}
              />
            </Flex>
          </Tooltip>
        ))}
      </Flex>
      <Flex gap={6} style={{ marginTop: 6 }} aria-hidden>
        {series.map((x, i) => (
          <span key={x.day} style={{ flex: 1, textAlign: 'center', fontSize: 11, color: token.colorTextTertiary, whiteSpace: 'nowrap' }}>
            {i % 3 === 0 || i === series.length - 1 ? label(x.day) : ''}
          </span>
        ))}
      </Flex>
    </Card>
  );
}
