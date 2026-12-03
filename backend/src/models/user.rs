use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

use crate::error::{AppError, AppResult};

pub const DISCIPLINES: &[&str] = &[
    "boxing", "muay_thai", "kickboxing", "mma", "bjj", "wrestling", "karate", "taekwondo",
    "vovinam", "judo",
];
pub const STANCES: &[&str] = &["orthodox", "southpaw", "switch"];
pub const SKILL_LEVELS: &[&str] = &["beginner", "amateur", "pro"];
pub const MAX_PHOTOS: usize = 6;
/// Ảnh tải lên được lưu trong DB dạng đường dẫn tương đối; app tự ghép với địa chỉ API.
pub const UPLOAD_URL_PREFIX: &str = "/uploads/";

/// Hồ sơ đầy đủ của chính người dùng (có email, toạ độ).
#[derive(Debug, Clone, Serialize, FromRow)]
pub struct MyProfile {
    pub id: Uuid,
    pub email: String,
    pub display_name: String,
    pub bio: String,
    pub birth_year: Option<i32>,
    pub weight_kg: Option<f32>,
    pub height_cm: Option<i32>,
    pub stance: Option<String>,
    pub disciplines: Vec<String>,
    pub skill_level: String,
    pub photos: Vec<String>,
    pub elo: i32,
    pub wins: i32,
    pub losses: i32,
    pub draws: i32,
    pub lat: Option<f64>,
    pub lng: Option<f64>,
    pub max_distance_km: i32,
    pub weight_tolerance_kg: f32,
    pub pref_disciplines: Vec<String>,
    pub pref_skill_levels: Vec<String>,
    pub pref_age_min: Option<i32>,
    pub pref_age_max: Option<i32>,
    pub verified: bool,
    /// Hạn gói Premium (None nếu chưa từng mua; có thể đã qua).
    pub premium_until: Option<DateTime<Utc>>,
    /// Trạng thái yêu cầu xác minh gần nhất: pending | approved | rejected
    pub verification_status: Option<String>,
    #[sqlx(flatten)]
    #[serde(flatten)]
    pub reputation: Reputation,
    pub created_at: DateTime<Utc>,
}

/// Uy tín tổng hợp từ đánh giá sau trận.
#[derive(Debug, Clone, Default, Serialize, FromRow)]
pub struct Reputation {
    /// Điểm fair-play trung bình 1-5 (None nếu chưa có đánh giá)
    pub rating_avg: Option<f64>,
    pub rating_count: i64,
    /// Số lần bị báo bỏ kèo không đến
    pub no_show_count: i64,
}

/// Thẻ đối thủ hiển thị cho người khác: không lộ email / toạ độ, chỉ khoảng cách.
#[derive(Debug, Clone, Serialize, FromRow)]
pub struct FighterCard {
    pub id: Uuid,
    pub display_name: String,
    pub bio: String,
    pub age: Option<i32>,
    pub weight_kg: Option<f32>,
    pub height_cm: Option<i32>,
    pub stance: Option<String>,
    pub disciplines: Vec<String>,
    pub skill_level: String,
    pub photos: Vec<String>,
    pub elo: i32,
    pub wins: i32,
    pub losses: i32,
    pub draws: i32,
    pub distance_km: Option<f64>,
    /// Người này đã "thách đấu" mình chưa
    pub challenged_me: bool,
    pub verified: bool,
    /// Đang dùng Premium: hiện huy hiệu trên thẻ.
    pub premium: bool,
    #[sqlx(flatten)]
    #[serde(flatten)]
    pub reputation: Reputation,
}

#[derive(Debug, Default, Deserialize)]
pub struct UpdateProfileRequest {
    pub display_name: Option<String>,
    pub bio: Option<String>,
    pub birth_year: Option<i32>,
    pub weight_kg: Option<f32>,
    pub height_cm: Option<i32>,
    pub stance: Option<String>,
    pub disciplines: Option<Vec<String>>,
    pub skill_level: Option<String>,
    pub photos: Option<Vec<String>>,
    pub max_distance_km: Option<i32>,
    pub weight_tolerance_kg: Option<f32>,
    pub pref_disciplines: Option<Vec<String>>,
    pub pref_skill_levels: Option<Vec<String>>,
    pub pref_age_min: Option<i32>,
    pub pref_age_max: Option<i32>,
}

impl UpdateProfileRequest {
    pub fn validate(&mut self) -> AppResult<()> {
        if let Some(name) = &mut self.display_name {
            *name = name.trim().to_string();
            validate_display_name(name)?;
        }
        if let Some(bio) = &self.bio {
            if bio.chars().count() > 500 {
                return Err(AppError::bad_request("Giới thiệu tối đa 500 ký tự"));
            }
        }
        if let Some(year) = self.birth_year {
            let age = chrono::Datelike::year(&Utc::now()) - year;
            if !(18..=80).contains(&age) {
                return Err(AppError::bad_request("Bạn phải từ 18 tuổi trở lên"));
            }
        }
        if let Some(w) = self.weight_kg {
            if !(30.0..=250.0).contains(&w) {
                return Err(AppError::bad_request("Cân nặng không hợp lệ (30-250kg)"));
            }
        }
        if let Some(h) = self.height_cm {
            if !(100..=250).contains(&h) {
                return Err(AppError::bad_request("Chiều cao không hợp lệ (100-250cm)"));
            }
        }
        if let Some(s) = &self.stance {
            ensure_in(s, STANCES, "Thế đứng không hợp lệ")?;
        }
        if let Some(s) = &self.skill_level {
            ensure_in(s, SKILL_LEVELS, "Trình độ không hợp lệ")?;
        }
        if let Some(list) = &mut self.disciplines {
            list.sort();
            list.dedup();
            for d in list.iter() {
                ensure_in(d, DISCIPLINES, "Môn võ không hợp lệ")?;
            }
        }
        if let Some(photos) = &mut self.photos {
            if photos.len() > MAX_PHOTOS {
                return Err(AppError::bad_request(format!("Tối đa {MAX_PHOTOS} ảnh")));
            }
            let mut seen = std::collections::HashSet::new();
            photos.retain(|p| seen.insert(p.clone()));
            if photos.iter().any(|p| {
                !p.starts_with("https://") && !p.starts_with("http://") && !p.starts_with(UPLOAD_URL_PREFIX)
            }) {
                return Err(AppError::bad_request("Ảnh không hợp lệ"));
            }
        }
        if let Some(list) = &mut self.pref_disciplines {
            list.sort();
            list.dedup();
            for d in list.iter() {
                ensure_in(d, DISCIPLINES, "Môn võ trong bộ lọc không hợp lệ")?;
            }
        }
        if let Some(list) = &mut self.pref_skill_levels {
            list.sort();
            list.dedup();
            for s in list.iter() {
                ensure_in(s, SKILL_LEVELS, "Trình độ trong bộ lọc không hợp lệ")?;
            }
        }
        for age in [self.pref_age_min, self.pref_age_max].into_iter().flatten() {
            if !(18..=80).contains(&age) {
                return Err(AppError::bad_request("Độ tuổi trong bộ lọc phải từ 18 đến 80"));
            }
        }
        if let (Some(min), Some(max)) = (self.pref_age_min, self.pref_age_max) {
            if min > max {
                return Err(AppError::bad_request("Tuổi tối thiểu không được lớn hơn tối đa"));
            }
        }
        if let Some(d) = self.max_distance_km {
            if !(1..=500).contains(&d) {
                return Err(AppError::bad_request("Khoảng cách tìm kiếm 1-500km"));
            }
        }
        if let Some(t) = self.weight_tolerance_kg {
            if !(0.0..=100.0).contains(&t) {
                return Err(AppError::bad_request("Chênh lệch cân nặng 0-100kg"));
            }
        }
        Ok(())
    }
}

#[derive(Debug, Deserialize)]
pub struct UpdateLocationRequest {
    pub lat: f64,
    pub lng: f64,
}

impl UpdateLocationRequest {
    pub fn validate(&self) -> AppResult<()> {
        if !(-90.0..=90.0).contains(&self.lat) || !(-180.0..=180.0).contains(&self.lng) {
            return Err(AppError::bad_request("Toạ độ không hợp lệ"));
        }
        Ok(())
    }
}

pub fn validate_display_name(name: &str) -> AppResult<()> {
    let len = name.chars().count();
    if !(2..=40).contains(&len) {
        return Err(AppError::bad_request("Tên hiển thị phải từ 2 đến 40 ký tự"));
    }
    Ok(())
}

pub fn ensure_in(value: &str, allowed: &[&str], msg: &str) -> AppResult<()> {
    if allowed.contains(&value) {
        Ok(())
    } else {
        Err(AppError::bad_request(msg))
    }
}
