//! Lưu ảnh tải lên đĩa. Định dạng xác định bằng magic bytes, không tin tên file / content-type.
use std::path::PathBuf;

use uuid::Uuid;

use crate::{
    error::{AppError, AppResult},
    models::user::UPLOAD_URL_PREFIX,
    state::AppState,
};

pub const MAX_IMAGE_BYTES: usize = 8 * 1024 * 1024;
/// Ảnh hồ sơ: phục vụ công khai tại `/uploads/<file>`.
pub const PHOTOS_DIR: &str = "photos";
/// Ảnh selfie xác minh: không phục vụ qua HTTP.
pub const VERIFICATIONS_DIR: &str = "verifications";

fn sniff(bytes: &[u8]) -> Option<&'static str> {
    if bytes.starts_with(&[0xFF, 0xD8, 0xFF]) {
        Some("jpg")
    } else if bytes.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) {
        Some("png")
    } else if bytes.len() > 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        Some("webp")
    } else {
        None
    }
}

pub fn dir(state: &AppState, sub: &str) -> PathBuf {
    PathBuf::from(&state.config.upload_dir).join(sub)
}

/// Tạo các thư mục cần thiết khi khởi động.
pub async fn ensure_dirs(upload_dir: &str) -> std::io::Result<()> {
    for sub in [PHOTOS_DIR, VERIFICATIONS_DIR] {
        tokio::fs::create_dir_all(PathBuf::from(upload_dir).join(sub)).await?;
    }
    Ok(())
}

/// Kiểm tra và ghi ảnh; trả về tên file đã lưu.
pub async fn save_image(state: &AppState, sub: &str, bytes: &[u8]) -> AppResult<String> {
    if bytes.is_empty() {
        return Err(AppError::bad_request("Chưa chọn ảnh"));
    }
    if bytes.len() > MAX_IMAGE_BYTES {
        return Err(AppError::bad_request("Ảnh tối đa 8MB"));
    }
    let ext = sniff(bytes).ok_or_else(|| AppError::bad_request("Chỉ nhận ảnh JPEG, PNG hoặc WebP"))?;
    let name = format!("{}.{ext}", Uuid::new_v4());
    tokio::fs::write(dir(state, sub).join(&name), bytes)
        .await
        .map_err(AppError::internal)?;
    Ok(name)
}

/// Xoá file của một ảnh hồ sơ (`/uploads/<file>`). Ảnh URL ngoài thì bỏ qua.
/// Đọc ảnh selfie xác minh (không phục vụ công khai). Trả về (bytes, content-type).
pub async fn read_private(state: &AppState, sub: &str, name: &str) -> AppResult<(Vec<u8>, &'static str)> {
    if name.is_empty() || name.contains('/') || name.contains('\\') || name.contains("..") {
        return Err(AppError::not_found("Không tìm thấy ảnh"));
    }
    let bytes = tokio::fs::read(dir(state, sub).join(name))
        .await
        .map_err(|_| AppError::not_found("Không tìm thấy ảnh"))?;
    let mime = match sniff(&bytes) {
        Some("png") => "image/png",
        Some("webp") => "image/webp",
        _ => "image/jpeg",
    };
    Ok((bytes, mime))
}

pub async fn delete_photo(state: &AppState, url_path: &str) {
    let Some(name) = url_path.strip_prefix(UPLOAD_URL_PREFIX) else { return };
    delete_file(state, PHOTOS_DIR, name).await;
}

pub async fn delete_file(state: &AppState, sub: &str, name: &str) {
    // Chỉ nhận tên file trần để không xoá nhầm ra ngoài thư mục.
    if name.is_empty() || name.contains('/') || name.contains('\\') || name.contains("..") {
        return;
    }
    if let Err(e) = tokio::fs::remove_file(dir(state, sub).join(name)).await {
        if e.kind() != std::io::ErrorKind::NotFound {
            tracing::warn!(error = %e, name, "Không xoá được file ảnh");
        }
    }
}

#[cfg(test)]
mod tests {
    use super::sniff;

    #[test]
    fn detects_formats() {
        assert_eq!(sniff(&[0xFF, 0xD8, 0xFF, 0xE0]), Some("jpg"));
        assert_eq!(sniff(b"\x89PNG\r\n\x1a\n...."), Some("png"));
        assert_eq!(sniff(b"RIFF\0\0\0\0WEBPVP8 "), Some("webp"));
        assert_eq!(sniff(b"GIF89a"), None);
        assert_eq!(sniff(b"<svg>"), None);
    }
}
