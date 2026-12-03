import { useEffect, useState } from 'react';

import { apiBlob } from '../api';

/** Tải ảnh cần đăng nhập (selfie xác minh) thành blob URL; tự thu hồi khi không dùng. */
export function useBlobUrl(path: string | null) {
  const [state, setState] = useState<{ url: string | null; error: boolean }>({ url: null, error: false });
  useEffect(() => {
    if (!path) return;
    let url: string | null = null;
    let cancelled = false;
    setState({ url: null, error: false });
    apiBlob(path)
      .then((b) => {
        if (cancelled) return;
        url = URL.createObjectURL(b);
        setState({ url, error: false });
      })
      .catch(() => { if (!cancelled) setState({ url: null, error: true }); });
    return () => {
      cancelled = true;
      if (url) URL.revokeObjectURL(url);
    };
  }, [path]);
  return state;
}

/** Blob URL cho chuỗi SVG (mã QR từ máy chủ), hiển thị qua <img> nên không chạy script. */
export function useSvgUrl(svg: string) {
  const [url, setUrl] = useState<string>();
  useEffect(() => {
    const u = URL.createObjectURL(new Blob([svg], { type: 'image/svg+xml' }));
    setUrl(u);
    return () => URL.revokeObjectURL(u);
  }, [svg]);
  return url;
}
