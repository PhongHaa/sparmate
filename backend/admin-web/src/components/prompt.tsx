// Hộp thoại xác nhận có ô nhập (lý do khoá, ghi chú…): `const text = await prompt({...})`.
// Trả về chuỗi đã nhập, hoặc null nếu huỷ. `onOk` (nếu có) chạy khi bấm xác nhận, nút hiện trạng thái
// đang xử lý và hộp thoại giữ nguyên nếu lỗi.
import { Alert, Button, Flex, Form, Input, Modal, Typography } from 'antd';
import type { ReactNode } from 'react';
import { createContext, useCallback, useContext, useRef, useState } from 'react';

import { errorMessage } from '../api';

export interface PromptOptions {
  title: ReactNode;
  description?: ReactNode;
  okText?: string;
  danger?: boolean;
  /** Không có = chỉ xác nhận, không có ô nhập. */
  input?: { label: string; placeholder?: string; initial?: string; required?: boolean; multiline?: boolean; suggestions?: string[]; maxLength?: number };
  onOk?: (value: string) => Promise<unknown>;
}

type Resolver = (v: string | null) => void;
const PromptContext = createContext<(o: PromptOptions) => Promise<string | null>>(() => Promise.resolve(null));

export const usePrompt = () => useContext(PromptContext);

export function PromptProvider({ children }: { children: ReactNode }) {
  const [opts, setOpts] = useState<PromptOptions | null>(null);
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const resolver = useRef<Resolver | null>(null);
  const [form] = Form.useForm<{ value: string }>();

  const prompt = useCallback((o: PromptOptions) => {
    resolver.current?.(null);
    setOpts(o);
    setError('');
    setBusy(false);
    form.setFieldsValue({ value: o.input?.initial ?? '' });
    setOpen(true);
    return new Promise<string | null>((resolve) => { resolver.current = resolve; });
  }, [form]);

  const finish = (v: string | null) => {
    resolver.current?.(v);
    resolver.current = null;
    setOpen(false);
  };

  const submit = async () => {
    if (!opts) return;
    let value = '';
    if (opts.input) {
      try {
        value = ((await form.validateFields()).value ?? '').trim();
      } catch {
        return;
      }
    }
    if (opts.onOk) {
      setBusy(true);
      setError('');
      try {
        await opts.onOk(value);
      } catch (e) {
        setError(errorMessage(e));
        setBusy(false);
        return;
      }
      setBusy(false);
    }
    finish(value);
  };

  const input = opts?.input;
  return (
    <PromptContext.Provider value={prompt}>
      {children}
      <Modal
        open={open}
        title={opts?.title}
        okText={opts?.okText ?? 'Đồng ý'}
        cancelText="Huỷ"
        okButtonProps={{ danger: opts?.danger, loading: busy }}
        onOk={submit}
        onCancel={() => !busy && finish(null)}
        destroyOnHidden
        forceRender
      >
        {opts?.description && <Typography.Paragraph type="secondary">{opts.description}</Typography.Paragraph>}
        <Form form={form} layout="vertical" onFinish={submit} requiredMark={false} style={{ display: input ? undefined : 'none' }}>
          <Form.Item
            name="value"
            label={input?.label}
            rules={input?.required ? [{ required: true, whitespace: true, message: `Nhập ${input.label.toLowerCase()}` }] : []}
            style={{ marginBottom: input?.suggestions ? (input.multiline ? 30 : 10) : 0 }}
          >
            {input?.multiline
              ? <Input.TextArea autoSize={{ minRows: 3, maxRows: 8 }} maxLength={input.maxLength ?? 500} showCount placeholder={input.placeholder} autoFocus />
              : <Input maxLength={input?.maxLength ?? 300} placeholder={input?.placeholder} autoFocus />}
          </Form.Item>
          {input?.suggestions && (
            <Flex gap={6} wrap>
              {input.suggestions.map((s) => (
                <Button key={s} size="small" style={{ height: 'auto', minHeight: 24, whiteSpace: 'normal', textAlign: 'left', fontSize: 12 }} onClick={() => form.setFieldsValue({ value: s })}>{s}</Button>
              ))}
            </Flex>
          )}
        </Form>
        {error && <Alert type="error" title={error} showIcon style={{ marginTop: 12 }} />}
      </Modal>
    </PromptContext.Provider>
  );
}
