//! Token ngẫu nhiên (refresh token, mã đặt lại mật khẩu) và băm SHA-256 để lưu DB.
use argon2::password_hash::rand_core::{OsRng, RngCore};
use sha2::{Digest, Sha256};

/// 32 byte ngẫu nhiên dạng hex (256 bit) cho refresh token.
pub fn random_token() -> String {
    let mut bytes = [0u8; 32];
    OsRng.fill_bytes(&mut bytes);
    hex(&bytes)
}

/// Mã 6 chữ số cho email đặt lại mật khẩu.
pub fn six_digit_code() -> String {
    format!("{:06}", OsRng.next_u32() % 1_000_000)
}

/// Mã khôi phục 2FA dạng `xxxxx-xxxxx` (50 bit, bỏ ký tự dễ nhầm như 0/o, 1/l).
pub fn recovery_code() -> String {
    const ALPHABET: &[u8; 32] = b"abcdefghijkmnpqrstuvwxyz23456789";
    let mut bytes = [0u8; 10];
    OsRng.fill_bytes(&mut bytes);
    let s: String = bytes.iter().map(|b| ALPHABET[(*b & 31) as usize] as char).collect();
    format!("{}-{}", &s[..5], &s[5..])
}

/// Chuẩn hoá mã khôi phục người dùng gõ: chữ thường, bỏ dấu gạch và khoảng trắng.
pub fn normalize_recovery_code(input: &str) -> String {
    input.chars().filter(|c| c.is_ascii_alphanumeric()).map(|c| c.to_ascii_lowercase()).collect()
}

pub fn sha256_hex(input: &str) -> String {
    hex(&Sha256::digest(input.as_bytes()))
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shapes() {
        assert_eq!(random_token().len(), 64);
        assert_eq!(six_digit_code().len(), 6);
        let rc = recovery_code();
        assert_eq!(rc.len(), 11);
        assert_eq!(normalize_recovery_code(&rc.to_uppercase().replace('-', " - ")), rc.replace('-', ""));
        assert_ne!(random_token(), random_token());
        assert_eq!(
            sha256_hex("abc"),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }
}
