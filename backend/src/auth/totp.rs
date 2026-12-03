//! Mã xác thực 2 lớp theo thời gian (TOTP, RFC 6238): HMAC-SHA1, 6 chữ số, bước 30 giây.
//! Tương thích Google Authenticator, Microsoft Authenticator, 1Password, Authy…
use argon2::password_hash::rand_core::{OsRng, RngCore};
use hmac::{Hmac, Mac};
use sha1::Sha1;

pub const STEP_SECONDS: u64 = 30;
const DIGITS: u32 = 6;
/// Chấp nhận lệch ±1 bước (±30 giây) do đồng hồ điện thoại.
const SKEW: u64 = 1;
const BASE32: &[u8; 32] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";

/// Secret 160 bit, mã hoá base32 (không padding) như các app xác thực yêu cầu.
pub fn generate_secret() -> String {
    let mut bytes = [0u8; 20];
    OsRng.fill_bytes(&mut bytes);
    base32_encode(&bytes)
}

pub fn current_step(now_unix: u64) -> u64 {
    now_unix / STEP_SECONDS
}

pub fn now_unix() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

/// Mã ở một bước thời gian (dùng trong test).
#[cfg(test)]
pub fn code_at(secret: &str, step: u64) -> Option<String> {
    let key = base32_decode(secret)?;
    Some(hotp(&key, step))
}

/// Kiểm tra mã; trả về bước thời gian khớp (để lưu, chống dùng lại).
/// Chỉ nhận bước lớn hơn `last_step` — mã đã dùng một lần thì không dùng lại được.
pub fn verify(secret: &str, code: &str, now_unix: u64, last_step: u64) -> Option<u64> {
    let code = code.trim();
    if code.len() != DIGITS as usize || !code.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let key = base32_decode(secret)?;
    let now = current_step(now_unix);
    let mut matched = None;
    // Duyệt đủ mọi bước (không dừng sớm) để thời gian xử lý không lộ bước nào khớp.
    for step in now.saturating_sub(SKEW)..=now + SKEW {
        if constant_time_eq(hotp(&key, step).as_bytes(), code.as_bytes()) && step > last_step {
            matched = Some(step);
        }
    }
    matched
}

/// Link `otpauth://` để app xác thực quét (mã QR) hoặc mở trực tiếp.
pub fn otpauth_url(secret: &str, issuer: &str, account: &str) -> String {
    let label = percent_encode(&format!("{issuer}:{account}"));
    format!(
        "otpauth://totp/{label}?secret={secret}&issuer={}&algorithm=SHA1&digits={DIGITS}&period={STEP_SECONDS}",
        percent_encode(issuer)
    )
}

/// So sánh không phụ thuộc thời gian.
pub fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    a.len() == b.len() && a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

fn hotp(key: &[u8], counter: u64) -> String {
    let mut mac = Hmac::<Sha1>::new_from_slice(key).expect("HMAC nhận khoá mọi độ dài");
    mac.update(&counter.to_be_bytes());
    let digest = mac.finalize().into_bytes();
    let offset = (digest[19] & 0x0f) as usize;
    let bin = u32::from_be_bytes([digest[offset] & 0x7f, digest[offset + 1], digest[offset + 2], digest[offset + 3]]);
    format!("{:0width$}", bin % 10u32.pow(DIGITS), width = DIGITS as usize)
}

pub fn base32_encode(bytes: &[u8]) -> String {
    let mut out = String::with_capacity(bytes.len().div_ceil(5) * 8);
    let (mut buffer, mut bits) = (0u32, 0u32);
    for &b in bytes {
        buffer = (buffer << 8) | b as u32;
        bits += 8;
        while bits >= 5 {
            out.push(BASE32[((buffer >> (bits - 5)) & 31) as usize] as char);
            bits -= 5;
        }
    }
    if bits > 0 {
        out.push(BASE32[((buffer << (5 - bits)) & 31) as usize] as char);
    }
    out
}

pub fn base32_decode(s: &str) -> Option<Vec<u8>> {
    let mut out = Vec::with_capacity(s.len() * 5 / 8);
    let (mut buffer, mut bits) = (0u32, 0u32);
    for c in s.chars().filter(|c| !matches!(c, ' ' | '-' | '=')) {
        let v = BASE32.iter().position(|&x| x as char == c.to_ascii_uppercase())? as u32;
        buffer = (buffer << 5) | v;
        bits += 5;
        if bits >= 8 {
            out.push((buffer >> (bits - 8)) as u8);
            bits -= 8;
        }
    }
    (!out.is_empty()).then_some(out)
}

fn percent_encode(s: &str) -> String {
    s.bytes()
        .map(|b| match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => (b as char).to_string(),
            _ => format!("%{b:02X}"),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    // RFC 6238, phụ lục B (SHA1, secret ASCII "12345678901234567890"), lấy 6 chữ số cuối.
    const RFC_SECRET: &str = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";

    #[test]
    fn rfc6238_vectors() {
        assert_eq!(base32_encode(b"12345678901234567890"), RFC_SECRET);
        for (t, code) in [(59u64, "287082"), (1111111109, "081804"), (1234567890, "005924"), (2000000000, "279037")] {
            assert_eq!(code_at(RFC_SECRET, current_step(t)).unwrap(), code, "t = {t}");
        }
    }

    #[test]
    fn verifies_with_skew_and_blocks_reuse() {
        let t = 1111111109;
        let step = current_step(t);
        assert_eq!(verify(RFC_SECRET, "081804", t, 0), Some(step));
        // Mã của bước trước vẫn nhận (lệch đồng hồ)…
        let prev = code_at(RFC_SECRET, step - 1).unwrap();
        assert_eq!(verify(RFC_SECRET, &prev, t, 0), Some(step - 1));
        // …nhưng không nhận lại mã đã dùng.
        assert_eq!(verify(RFC_SECRET, "081804", t, step), None);
        // Lệch 2 bước: từ chối.
        let old = code_at(RFC_SECRET, step - 2).unwrap();
        assert_eq!(verify(RFC_SECRET, &old, t, 0), None);
        assert_eq!(verify(RFC_SECRET, "12345", t, 0), None);
        assert_eq!(verify(RFC_SECRET, "abcdef", t, 0), None);
    }

    #[test]
    fn base32_roundtrip() {
        let s = generate_secret();
        assert_eq!(s.len(), 32);
        assert_eq!(base32_encode(&base32_decode(&s).unwrap()), s);
        assert_eq!(base32_decode("gezd gnbv"), base32_decode("GEZDGNBV"));
        assert!(base32_decode("1189").is_none());
    }

    #[test]
    fn otpauth_url_is_encoded() {
        let url = otpauth_url("ABC", "Đấm Nhau", "a@b.vn");
        assert!(url.starts_with("otpauth://totp/%C4%90%E1%BA%A5m%20Nhau%3Aa%40b.vn?secret=ABC&issuer="));
    }
}
