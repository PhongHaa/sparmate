// Định dạng thời gian (giờ Việt Nam) và các nhãn hiển thị.

const TZ = 'Asia/Ho_Chi_Minh';
const fmtDateTime = new Intl.DateTimeFormat('vi-VN', { timeZone: TZ, hour: '2-digit', minute: '2-digit', day: '2-digit', month: '2-digit', year: 'numeric' });
const fmtDate = new Intl.DateTimeFormat('vi-VN', { timeZone: TZ, day: '2-digit', month: '2-digit', year: 'numeric' });
const fmtTime = new Intl.DateTimeFormat('vi-VN', { timeZone: TZ, hour: '2-digit', minute: '2-digit' });

export const dt = (s?: string | null) => (s ? fmtDateTime.format(new Date(s)) : '—');
export const d = (s?: string | null) => (s ? fmtDate.format(new Date(s)) : '—');
export const time = (s?: string | null) => (s ? fmtTime.format(new Date(s)) : '—');
export const num = (n: number) => n.toLocaleString('vi-VN');

export function ago(s?: string | null): string {
  if (!s) return '—';
  const m = Math.round((Date.now() - new Date(s).getTime()) / 60000);
  if (m < 1) return 'vừa xong';
  if (m < 60) return `${m} phút trước`;
  const hrs = Math.round(m / 60);
  if (hrs < 24) return `${hrs} giờ trước`;
  const days = Math.round(hrs / 24);
  if (days < 30) return `${days} ngày trước`;
  return d(s);
}

export const DISCIPLINES: Record<string, string> = {
  boxing: 'Boxing', muay_thai: 'Muay Thái', kickboxing: 'Kickboxing', mma: 'MMA', bjj: 'BJJ',
  wrestling: 'Vật', karate: 'Karate', taekwondo: 'Taekwondo', vovinam: 'Vovinam', judo: 'Judo',
};
export const discipline = (k: string) => DISCIPLINES[k] ?? k;

export const SKILLS: Record<string, string> = { beginner: 'Tập sự', amateur: 'Nghiệp dư', pro: 'Chuyên nghiệp' };

export const BOUT_STATUS: Record<string, [string, string]> = {
  proposed: ['Chờ nhận', 'default'], accepted: ['Đã chốt lịch', 'processing'], declined: ['Bị từ chối', 'default'],
  cancelled: ['Đã huỷ', 'default'], disputed: ['Tranh chấp', 'warning'], completed: ['Đã đấu', 'success'],
};

export const ROLES: Record<string, string> = { owner: 'Chủ sở hữu', moderator: 'Kiểm duyệt viên' };

export const ACTIONS: Record<string, string> = {
  'user.ban': 'Khoá tài khoản', 'user.unban': 'Mở khoá', 'user.unverify': 'Gỡ xác minh',
  'verification.approve': 'Duyệt xác minh', 'verification.reject': 'Từ chối xác minh',
  'report.dismiss': 'Bỏ qua báo cáo', 'bout.resolve': 'Phân xử trận',
  'gym.create': 'Thêm phòng tập', 'gym.update': 'Sửa phòng tập', 'gym.delete': 'Xoá phòng tập',
  'admin.create': 'Mời quản trị viên', 'admin.setup': 'Kích hoạt tài khoản', 'admin.login': 'Đăng nhập',
  'admin.lockout': 'Tạm khoá do nhập sai', 'admin.update': 'Sửa quản trị viên', 'admin.disable': 'Vô hiệu hoá',
  'admin.enable': 'Bật lại tài khoản', 'admin.unlock': 'Mở khoá đăng nhập', 'admin.reset': 'Đặt lại mật khẩu + 2FA',
  'admin.password': 'Đổi mật khẩu', 'admin.recovery_codes': 'Tạo mã khôi phục', 'admin.reenroll': 'Đổi thiết bị 2FA',
  'admin.sessions_revoked': 'Đăng xuất phiên khác',
};
export const actionColor = (a: string) =>
  ['user.ban', 'admin.lockout', 'admin.disable', 'admin.reset', 'verification.reject', 'gym.delete'].includes(a) ? 'error'
    : ['verification.approve', 'admin.setup', 'user.unban', 'admin.enable'].includes(a) ? 'success' : 'default';

export const REJECT_REASONS = [
  'Ảnh mờ hoặc thiếu sáng, không thấy rõ mặt.',
  'Chưa làm đúng tư thế được yêu cầu.',
  'Khuôn mặt không khớp với ảnh hồ sơ.',
  'Ảnh hồ sơ không có mặt bạn để đối chiếu.',
];

export const BAN_REASONS = [
  'Đánh quá tay, gây chấn thương cho đối thủ.',
  'Lời lẽ xúc phạm, quấy rối.',
  'Hẹn đánh nhau ngoài đường, không phải đấu tập.',
  'Tài khoản giả mạo.',
];

/** Chỉ nhận ảnh từ /uploads của chính API hoặc http(s). */
export const safeSrc = (url?: string | null) =>
  typeof url === 'string' && (url.startsWith('/uploads/') || /^https?:\/\//.test(url)) ? url : undefined;

export function device(ua?: string | null): string {
  if (!ua) return 'Không rõ thiết bị';
  const browser = /Edg\//.test(ua) ? 'Edge' : /OPR\//.test(ua) ? 'Opera' : /Firefox\//.test(ua) ? 'Firefox'
    : /Chrome\//.test(ua) ? 'Chrome' : /Safari\//.test(ua) ? 'Safari' : ua.split(/[\s/]/)[0];
  const os = /iPhone|iPad/.test(ua) ? 'iOS' : /Android/.test(ua) ? 'Android' : /Mac OS X/.test(ua) ? 'macOS'
    : /Windows/.test(ua) ? 'Windows' : /Linux/.test(ua) ? 'Linux' : '';
  return os ? `${browser} · ${os}` : browser;
}
