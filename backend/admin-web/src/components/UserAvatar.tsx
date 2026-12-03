import { Avatar } from 'antd';

import { safeSrc } from '../format';

const PALETTE = ['#e8590c', '#2f9e44', '#1971c2', '#9c36b5', '#c2255c', '#0c8599', '#f08c00', '#5f3dc4'];

const hash = (s: string) => {
  let x = 0;
  for (const c of s) x = (x * 31 + c.charCodeAt(0)) | 0;
  return Math.abs(x);
};

export const initials = (name: string) =>
  name.trim().split(/\s+/).slice(-2).map((p) => p[0]).join('').toUpperCase() || '?';

/** Ảnh đại diện; không có ảnh thì hiện chữ cái đầu trên nền màu cố định theo id. */
export function UserAvatar({ id, name, photo, size = 40 }: { id: string; name: string; photo?: string | null; size?: number }) {
  const src = safeSrc(photo);
  return (
    <Avatar
      size={size}
      src={src ? <img src={src} alt="" referrerPolicy="no-referrer" loading="lazy" /> : undefined}
      style={{ background: src ? undefined : PALETTE[hash(id) % PALETTE.length], flex: 'none', fontWeight: 600 }}
    >
      {initials(name)}
    </Avatar>
  );
}
