// Thao tác kiểm duyệt dùng ở nhiều trang (khoá tài khoản…).
import type { useQueryClient } from '@tanstack/react-query';

import { api } from '../api';
import type { PromptOptions } from '../components/prompt';
import { BAN_REASONS } from '../format';

type Prompt = (o: PromptOptions) => Promise<string | null>;

/** Hỏi lý do rồi khoá tài khoản. Trả về true nếu đã khoá. */
export async function banUser(prompt: Prompt, qc: ReturnType<typeof useQueryClient>, id: string, name: string, suggested = '') {
  const reason = await prompt({
    title: `Khoá tài khoản ${name}?`,
    description: 'Người này bị đăng xuất mọi thiết bị, biến khỏi Đấu trường và danh sách kèo, trận sắp tới bị huỷ, mọi báo cáo đang mở về họ được đóng. Có thể mở khoá lại.',
    okText: 'Khoá tài khoản',
    danger: true,
    input: { label: 'Lý do (người dùng thấy khi đăng nhập)', required: true, multiline: true, initial: suggested, suggestions: BAN_REASONS },
    onOk: (reason) => api(`/users/${id}/ban`, { body: { reason } }),
  });
  if (reason == null) return false;
  for (const key of ['stats', 'reports', 'users', 'user', 'disputes']) void qc.invalidateQueries({ queryKey: [key] });
  return true;
}
