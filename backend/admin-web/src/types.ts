// Kiểu dữ liệu trả về từ /api/admin (khớp backend/src/models/admin.rs và admin_account.rs).

export interface DayCount { day: string; count: number }

export interface Stats {
  users_total: number;
  users_new_7d: number;
  users_verified: number;
  users_banned: number;
  matches_total: number;
  matches_7d: number;
  messages_7d: number;
  bouts_completed: number;
  bouts_upcoming: number;
  pending_verifications: number;
  open_reports: number;
  disputed_bouts: number;
  gyms: number;
  signups_by_day: DayCount[];
  bouts_by_day: DayCount[];
}

export interface AdminUser {
  id: string;
  email: string;
  display_name: string;
  bio: string;
  birth_year: number | null;
  weight_kg: number | null;
  disciplines: string[];
  skill_level: string;
  photos: string[];
  elo: number;
  wins: number;
  losses: number;
  draws: number;
  verified: boolean;
  banned_at: string | null;
  ban_reason: string | null;
  created_at: string;
  open_reports: number;
  total_reports: number;
  no_show_count: number;
  rating_avg: number | null;
  rating_count: number;
  matches_count: number;
}

export interface UserPage { items: AdminUser[]; total: number }

export type VerificationStatus = 'pending' | 'approved' | 'rejected';

export interface Verification {
  id: string;
  user_id: string;
  display_name: string;
  email: string;
  photos: string[];
  pose: string;
  status: VerificationStatus;
  note: string | null;
  created_at: string;
  reviewed_at: string | null;
  previous_rejections: number;
}

export type ReportStatus = 'open' | 'dismissed' | 'actioned';

export interface Report {
  id: string;
  reason: string;
  status: ReportStatus;
  created_at: string;
  resolved_at: string | null;
  resolution_note: string | null;
  reporter_id: string;
  reporter_name: string;
  reporter_photo: string | null;
  reported_id: string;
  reported_name: string;
  reported_email: string;
  reported_photo: string | null;
  reported_verified: boolean;
  reported_banned: boolean;
  reported_open_reports: number;
}

export interface Bout {
  id: string;
  match_id: string;
  discipline: string;
  venue: string;
  scheduled_at: string;
  status: string;
  a_report: string | null;
  b_report: string | null;
  winner_id: string | null;
  is_draw: boolean;
  a_elo_delta: number | null;
  b_elo_delta: number | null;
  user_a: string;
  a_name: string;
  a_photo: string | null;
  a_elo: number;
  user_b: string;
  b_name: string;
  b_photo: string | null;
  b_elo: number;
  updated_at: string;
}

export interface UserDetail {
  user: AdminUser;
  reports_against: Report[];
  bouts: Bout[];
  verifications: Verification[];
}

export interface Gym {
  id: string;
  name: string;
  address: string;
  city: string;
  disciplines: string[];
  has_supervisor: boolean;
  open_hours: string;
  lat: number;
  lng: number;
}

export type GymInput = Omit<Gym, 'id'>;

export interface AuditEntry {
  id: string;
  admin_name: string;
  action: string;
  target_type: string;
  target_id: string | null;
  target_name: string | null;
  detail: string;
  created_at: string;
}

// ───────────── Tài khoản quản trị ─────────────

export type Role = 'owner' | 'moderator';

export interface AdminProfile {
  id: string;
  email: string;
  name: string;
  role: Role;
  created_at: string;
  last_login_at: string | null;
  recovery_codes_left: number;
}

export interface AdminAccount {
  id: string;
  email: string;
  name: string;
  role: Role;
  status: 'active' | 'invited' | 'disabled';
  locked_until: string | null;
  invite_expires_at: string | null;
  created_by_name: string | null;
  created_at: string;
  last_login_at: string | null;
  active_sessions: number;
}

export interface AdminSession {
  id: string;
  ip: string | null;
  user_agent: string | null;
  created_at: string;
  last_seen_at: string;
  expires_at: string;
  current: boolean;
}

export interface SessionResponse {
  token: string;
  expires_at: string;
  admin: AdminProfile;
  recovery_codes?: string[];
}

export interface ChallengeResponse { challenge: string; expires_in: number }

export interface EnrollResponse {
  challenge: string;
  secret: string;
  otpauth_url: string;
  qr_svg: string;
  expires_in: number;
}

export interface InviteInfo { email: string; name: string; role: Role }

export interface InviteLink { admin_id: string; invite_token: string; invite_expires_at: string }
