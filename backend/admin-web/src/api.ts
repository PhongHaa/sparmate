// Gọi /api/admin. Token phiên nằm trong sessionStorage của tab (đóng tab là mất);
// máy chủ chỉ lưu bản băm, phiên hết hạn sau 12 giờ hoặc 30 phút không thao tác.

export class ApiError extends Error {
  status: number;
  constructor(message: string, status: number) {
    super(message);
    this.status = status;
  }
}

const TOKEN_KEY = 'dn_admin_token';

export const tokenStore = {
  get: () => sessionStorage.getItem(TOKEN_KEY),
  set: (token: string | null) => {
    if (token) sessionStorage.setItem(TOKEN_KEY, token);
    else sessionStorage.removeItem(TOKEN_KEY);
  },
};

/** Phát sự kiện `expired` khi phiên hết hạn / bị thu hồi (API trả 401). */
export const authEvents = new EventTarget();

export interface ApiOptions {
  method?: 'GET' | 'POST' | 'PATCH' | 'DELETE';
  body?: unknown;
  /** false cho các bước đăng nhập: lỗi 401 không làm mất phiên. */
  auth?: boolean;
  /** Request chạy nền (đếm badge): không tính là "đang thao tác". */
  background?: boolean;
}

async function request(path: string, { method, body, auth = true, background = false }: ApiOptions): Promise<Response> {
  const headers: Record<string, string> = {};
  const token = tokenStore.get();
  if (auth && token) headers.Authorization = `Bearer ${token}`;
  if (background) headers['X-Admin-Background'] = '1';
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  let res: Response;
  try {
    res = await fetch(`/api/admin${path}`, {
      method: method ?? (body !== undefined ? 'POST' : 'GET'),
      headers,
      body: body !== undefined ? JSON.stringify(body) : undefined,
      cache: 'no-store',
    });
  } catch {
    throw new ApiError('Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.', 0);
  }
  if (res.status === 401 && auth && token) {
    tokenStore.set(null);
    authEvents.dispatchEvent(new CustomEvent('expired', { detail: 'Phiên đăng nhập đã hết hạn hoặc đã bị đăng xuất. Đăng nhập lại.' }));
    throw new ApiError('Phiên đăng nhập đã hết hạn', 401);
  }
  if (!res.ok) {
    let msg = `Lỗi máy chủ (${res.status})`;
    try {
      msg = ((await res.json()) as { error?: string }).error || msg;
    } catch {
      /* không phải JSON */
    }
    throw new ApiError(msg, res.status);
  }
  return res;
}

export async function api<T = void>(path: string, opts: ApiOptions = {}): Promise<T> {
  const res = await request(path, opts);
  return (res.status === 204 ? undefined : await res.json()) as T;
}

export async function apiBlob(path: string): Promise<Blob> {
  return (await request(path, {})).blob();
}

export const errorMessage = (e: unknown) => (e instanceof Error ? e.message : 'Có lỗi xảy ra');
