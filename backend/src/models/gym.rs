use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

#[derive(Debug, Clone, Serialize, FromRow)]
pub struct Gym {
    pub id: Uuid,
    pub name: String,
    pub address: String,
    pub city: String,
    pub disciplines: Vec<String>,
    pub has_supervisor: bool,
    pub open_hours: String,
    pub lat: f64,
    pub lng: f64,
    /// Khoảng cách tới người xem (None nếu người xem chưa bật vị trí)
    pub distance_km: Option<f64>,
}

#[derive(Debug, Deserialize)]
pub struct GymsQuery {
    pub q: Option<String>,
    pub discipline: Option<String>,
    pub limit: Option<i64>,
}
