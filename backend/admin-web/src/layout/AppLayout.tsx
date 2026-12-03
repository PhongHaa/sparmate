import {
  AlertOutlined, AuditOutlined, BankOutlined, CrownOutlined, DashboardOutlined, FlagOutlined, LogoutOutlined,
  MenuOutlined, SafetyCertificateOutlined, TeamOutlined, UserOutlined,
} from '@ant-design/icons';
import { Badge, Button, Drawer, Dropdown, Flex, Grid, Layout, Menu, Typography, theme } from 'antd';
import type { MenuProps } from 'antd';
import { useEffect, useState } from 'react';
import { Outlet, useLocation, useNavigate } from 'react-router';

import { useAuth } from '../auth/AuthProvider';
import { LogoMark } from '../components/LogoMark';
import { UserAvatar } from '../components/UserAvatar';
import { ROLES } from '../format';
import { useStats } from '../queries';

const { Sider, Header, Content } = Layout;

function Brand() {
  return (
    <Flex align="center" gap={10} className="brand">
      <span className="app-mark small"><LogoMark /></span>
      <Typography.Text strong style={{ fontSize: 15 }}>SparMate</Typography.Text>
      <span className="brand-pill">Admin</span>
    </Flex>
  );
}

export function AppLayout() {
  const { me, isOwner, signOut } = useAuth();
  const { token } = theme.useToken();
  const screens = Grid.useBreakpoint();
  const desktop = !!screens.lg;
  const [drawer, setDrawer] = useState(false);
  const navigate = useNavigate();
  const location = useLocation();
  const { data: stats } = useStats();

  const section = `/${location.pathname.split('/')[1] ?? ''}`;
  useEffect(() => setDrawer(false), [location.pathname]);

  const label = (text: string, count?: number) => (
    <Flex justify="space-between" align="center">
      <span>{text}</span>
      {!!count && <Badge count={count} overflowCount={99} size="small" />}
    </Flex>
  );
  const items: MenuProps['items'] = [
    { type: 'group', label: 'Hàng chờ', children: [
      { key: '/', icon: <DashboardOutlined />, label: 'Tổng quan' },
      { key: '/verifications', icon: <SafetyCertificateOutlined />, label: label('Xác minh', stats?.pending_verifications) },
      { key: '/reports', icon: <FlagOutlined />, label: label('Báo cáo', stats?.open_reports) },
      { key: '/disputes', icon: <AlertOutlined />, label: label('Tranh chấp', stats?.disputed_bouts) },
    ] },
    { type: 'group', label: 'Dữ liệu', children: [
      { key: '/users', icon: <TeamOutlined />, label: 'Người dùng' },
      { key: '/gyms', icon: <BankOutlined />, label: 'Phòng tập' },
    ] },
    { type: 'group', label: 'Hệ thống', children: [
      { key: '/audit', icon: <AuditOutlined />, label: 'Nhật ký' },
      ...(isOwner ? [{ key: '/admins', icon: <CrownOutlined />, label: 'Quản trị viên' }] : []),
      { key: '/account', icon: <UserOutlined />, label: 'Tài khoản' },
    ] },
  ];

  const menu = (
    <Menu
      mode="inline"
      items={items}
      selectedKeys={[section]}
      onClick={({ key }) => navigate(key)}
      style={{ borderInlineEnd: 0, background: 'transparent' }}
    />
  );

  const userMenu: MenuProps = {
    items: [
      { key: 'who', label: <div style={{ maxWidth: 220 }}><div style={{ fontWeight: 600 }}>{me?.name}</div><Typography.Text type="secondary" style={{ fontSize: 12 }}>{me?.email}</Typography.Text></div>, disabled: true },
      { type: 'divider' },
      { key: 'account', icon: <UserOutlined />, label: 'Tài khoản của tôi' },
      { key: 'logout', icon: <LogoutOutlined />, label: 'Đăng xuất', danger: true },
    ],
    onClick: ({ key }) => {
      if (key === 'account') navigate('/account');
      if (key === 'logout') signOut();
    },
  };

  return (
    <Layout style={{ minHeight: '100vh' }}>
      {desktop && (
        <Sider width={232} theme="light" className="sider" style={{ background: token.colorBgLayout, borderInlineEnd: `1px solid ${token.colorBorderSecondary}` }}>
          <Brand />
          {menu}
        </Sider>
      )}
      {!desktop && (
        <Drawer open={drawer} onClose={() => setDrawer(false)} placement="left" size={260} title={<Brand />} styles={{ body: { padding: 8 } }}>
          {menu}
        </Drawer>
      )}
      <Layout>
        <Header className="topbar" style={{ background: token.colorBgContainer, borderBottom: `1px solid ${token.colorBorderSecondary}` }}>
          <Flex align="center" gap={8} style={{ minWidth: 0 }}>
            {!desktop && <Button type="text" icon={<MenuOutlined />} onClick={() => setDrawer(true)} aria-label="Mở menu" />}
            {!desktop && <Brand />}
          </Flex>
          {me && (
            <Dropdown menu={userMenu} trigger={['click']} placement="bottomRight">
              <Button type="text" className="me-button" aria-label="Tài khoản">
                <UserAvatar id={me.id} name={me.name} size={28} />
                {screens.sm && (
                  <span className="me-text">
                    <span>{me.name}</span>
                    <span className="me-role">{ROLES[me.role]}</span>
                  </span>
                )}
              </Button>
            </Dropdown>
          )}
        </Header>
        <Content className="content">
          <Outlet />
        </Content>
      </Layout>
    </Layout>
  );
}
