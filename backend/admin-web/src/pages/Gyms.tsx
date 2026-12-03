import { EnvironmentOutlined, PlusOutlined } from '@ant-design/icons';
import { keepPreviousData, useQuery, useQueryClient } from '@tanstack/react-query';
import { Alert, App, AutoComplete, Button, Card, Checkbox, Col, Empty, Flex, Form, Input, InputNumber, Modal, Popconfirm, Row, Switch, Table, Tag, Typography } from 'antd';
import { useEffect, useState } from 'react';

import { api, errorMessage } from '../api';
import { PageHeader } from '../components/PageHeader';
import { discipline, DISCIPLINES } from '../format';
import type { Gym, GymInput } from '../types';

const CITIES = ['TP.HCM', 'Hà Nội', 'Đà Nẵng', 'Cần Thơ', 'Hải Phòng'];

export default function Gyms() {
  const [text, setText] = useState('');
  const [q, setQ] = useState('');
  const [editing, setEditing] = useState<Gym | 'new' | null>(null);
  useEffect(() => {
    const t = setTimeout(() => setQ(text.trim()), 300);
    return () => clearTimeout(t);
  }, [text]);

  const { data, error, isFetching } = useQuery({
    queryKey: ['gyms', q],
    queryFn: () => api<Gym[]>(`/gyms${q ? `?q=${encodeURIComponent(q)}` : ''}`),
    placeholderData: keepPreviousData,
  });

  return (
    <>
      <PageHeader
        title="Phòng tập"
        subtitle={`${data ? `${data.length} phòng tập · ` : ''}Danh bạ hiện khi võ sĩ hẹn trận. Ưu tiên nơi có huấn luyện viên hoặc trọng tài.`}
        extra={<>
          <Input.Search allowClear placeholder="Tìm tên, địa chỉ, thành phố" value={text} onChange={(e) => setText(e.target.value)} onSearch={(v) => setQ(v.trim())} style={{ width: 260, maxWidth: '100%' }} aria-label="Tìm phòng tập" />
          <Button type="primary" icon={<PlusOutlined />} onClick={() => setEditing('new')}>Thêm phòng tập</Button>
        </>}
      />
      {error && <Alert type="error" title={errorMessage(error)} showIcon style={{ marginBottom: 12 }} />}
      <Card styles={{ body: { padding: 0 } }}>
        <Table<Gym>
          rowKey="id"
          loading={isFetching}
          dataSource={data}
          scroll={{ x: 820 }}
          pagination={{ pageSize: 50, hideOnSinglePage: true }}
          rowClassName={() => 'clickable-row'}
          onRow={(g) => ({ onClick: () => setEditing(g), onKeyDown: (e) => { if (e.key === 'Enter') setEditing(g); }, tabIndex: 0 })}
          locale={{ emptyText: <Empty description={q ? 'Không tìm thấy phòng tập nào' : 'Chưa có phòng tập. Thêm phòng tập đối tác để võ sĩ chọn khi hẹn trận.'} /> }}
          columns={[
            { title: 'Phòng tập', key: 'name', render: (_, g) => (
              <div><Typography.Text strong>{g.name}</Typography.Text><div><Typography.Text type="secondary" style={{ fontSize: 12 }}>{g.address}, {g.city}</Typography.Text></div></div>
            ) },
            { title: 'Môn', dataIndex: 'disciplines', render: (ds: string[]) => (
              <Flex gap={4} wrap>{ds.length ? ds.map((x) => <Tag key={x} style={{ marginInlineEnd: 0 }}>{discipline(x)}</Tag>) : <Typography.Text type="secondary">—</Typography.Text>}</Flex>
            ) },
            { title: 'Giám sát', dataIndex: 'has_supervisor', width: 100, render: (v: boolean) => (v ? <Tag color="success">Có</Tag> : <Tag color="warning">Không</Tag>) },
            { title: 'Giờ mở cửa', dataIndex: 'open_hours', width: 130, render: (v: string) => v || '—' },
            { title: '', key: 'actions', width: 190, align: 'right', render: (_, g) => (
              <Flex gap={4} justify="flex-end" align="center">
                <Button type="link" icon={<EnvironmentOutlined />} href={`https://www.google.com/maps?q=${g.lat},${g.lng}`} target="_blank" rel="noopener noreferrer" onClick={(e) => e.stopPropagation()}>Bản đồ</Button>
                <Button size="small" onClick={(e) => { e.stopPropagation(); setEditing(g); }}>Sửa</Button>
              </Flex>
            ) },
          ]}
        />
      </Card>
      {editing && <GymModal gym={editing === 'new' ? null : editing} onClose={() => setEditing(null)} />}
    </>
  );
}

function GymModal({ gym, onClose }: { gym: Gym | null; onClose: () => void }) {
  const [form] = Form.useForm<GymInput>();
  const qc = useQueryClient();
  const { message } = App.useApp();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  const done = (msg: string) => {
    message.success(msg);
    void qc.invalidateQueries({ queryKey: ['gyms'] });
    void qc.invalidateQueries({ queryKey: ['stats'] });
    onClose();
  };
  const save = async (values: GymInput) => {
    setBusy(true);
    setError('');
    try {
      const body = { ...values, open_hours: values.open_hours ?? '', disciplines: values.disciplines ?? [] };
      await api(gym ? `/gyms/${gym.id}` : '/gyms', { method: gym ? 'PATCH' : 'POST', body });
      done(gym ? 'Đã lưu phòng tập' : 'Đã thêm phòng tập');
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  };
  const remove = async () => {
    if (!gym) return;
    try {
      await api(`/gyms/${gym.id}`, { method: 'DELETE' });
      done('Đã xoá phòng tập');
    } catch (e) {
      setError(errorMessage(e));
    }
  };

  return (
    <Modal
      open
      title={gym ? 'Sửa phòng tập' : 'Thêm phòng tập'}
      width={640}
      onCancel={onClose}
      destroyOnHidden
      footer={(
        <Flex justify="space-between" gap={8}>
          {gym ? (
            <Popconfirm title={`Xoá ${gym.name}?`} description="Trận đã hẹn ở đây vẫn giữ tên địa điểm." okText="Xoá" cancelText="Huỷ" okButtonProps={{ danger: true }} onConfirm={remove}>
              <Button danger>Xoá</Button>
            </Popconfirm>
          ) : <span />}
          <Flex gap={8}>
            <Button onClick={onClose}>Huỷ</Button>
            <Button type="primary" loading={busy} onClick={() => form.submit()}>{gym ? 'Lưu' : 'Thêm'}</Button>
          </Flex>
        </Flex>
      )}
    >
      <Typography.Paragraph type="secondary">Toạ độ lấy từ Google Maps: nhấp chuột phải vào địa điểm, chọn dòng số đầu tiên.</Typography.Paragraph>
      <Form<GymInput>
        form={form}
        layout="vertical"
        requiredMark="optional"
        initialValues={gym ?? { has_supervisor: true, disciplines: [], open_hours: '' }}
        onFinish={save}
      >
        <Form.Item name="name" label="Tên" rules={[{ required: true, whitespace: true, message: 'Nhập tên phòng tập' }, { max: 120 }]}>
          <Input maxLength={120} autoFocus />
        </Form.Item>
        <Form.Item name="address" label="Địa chỉ" rules={[{ required: true, whitespace: true, message: 'Nhập địa chỉ' }, { max: 120 }]}>
          <Input maxLength={120} />
        </Form.Item>
        <Row gutter={12}>
          <Col xs={24} sm={12}>
            <Form.Item name="city" label="Thành phố" rules={[{ required: true, whitespace: true, message: 'Nhập thành phố' }]}>
              <AutoComplete options={CITIES.map((c) => ({ value: c }))} filterOption={(input, o) => !!o?.value.toLowerCase().includes(input.toLowerCase())} />
            </Form.Item>
          </Col>
          <Col xs={24} sm={12}>
            <Form.Item name="open_hours" label="Giờ mở cửa">
              <Input placeholder="06:00–21:00" maxLength={60} />
            </Form.Item>
          </Col>
          <Col xs={12}>
            <Form.Item name="lat" label="Vĩ độ (lat)" rules={[{ required: true, message: 'Nhập vĩ độ' }, { type: 'number', min: -90, max: 90, message: 'Từ -90 đến 90' }]}>
              <InputNumber style={{ width: '100%' }} placeholder="10.7755" step={0.0001} />
            </Form.Item>
          </Col>
          <Col xs={12}>
            <Form.Item name="lng" label="Kinh độ (lng)" rules={[{ required: true, message: 'Nhập kinh độ' }, { type: 'number', min: -180, max: 180, message: 'Từ -180 đến 180' }]}>
              <InputNumber style={{ width: '100%' }} placeholder="106.7032" step={0.0001} />
            </Form.Item>
          </Col>
        </Row>
        <Form.Item name="disciplines" label="Môn võ">
          <Checkbox.Group options={Object.entries(DISCIPLINES).map(([value, label]) => ({ value, label }))} />
        </Form.Item>
        <Form.Item name="has_supervisor" label="Có huấn luyện viên hoặc trọng tài giám sát" valuePropName="checked" style={{ marginBottom: 0 }}>
          <Switch />
        </Form.Item>
      </Form>
      {error && <Alert type="error" title={error} showIcon style={{ marginTop: 16 }} />}
    </Modal>
  );
}
