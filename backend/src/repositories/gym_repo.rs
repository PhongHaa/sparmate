use sqlx::PgExecutor;
use uuid::Uuid;

use crate::{error::AppResult, models::gym::Gym};

const SELECT: &str = "
    SELECT g.id, g.name, g.address, g.city, g.disciplines, g.has_supervisor, g.open_hours,
           ST_Y(g.location::geometry) AS lat, ST_X(g.location::geometry) AS lng,
           CASE WHEN me.location IS NULL THEN NULL
                ELSE ST_Distance(g.location, me.location) / 1000.0 END AS distance_km
    FROM gyms g
    LEFT JOIN (SELECT location FROM users WHERE id = $1) me ON true";

/// Phòng tập gần người xem nhất trước; lọc theo tên/địa chỉ và môn võ.
pub async fn search<'e>(
    ex: impl PgExecutor<'e>,
    viewer: Uuid,
    q: Option<&str>,
    discipline: Option<&str>,
    limit: i64,
) -> AppResult<Vec<Gym>> {
    let pattern = q.map(|q| format!("%{}%", q.replace('\\', "\\\\").replace('%', "\\%").replace('_', "\\_")));
    Ok(sqlx::query_as::<_, Gym>(&format!(
        "{SELECT}
         WHERE ($2::text IS NULL OR g.name ILIKE $2 OR g.address ILIKE $2 OR g.city ILIKE $2)
           AND ($3::text IS NULL OR $3 = ANY (g.disciplines))
         ORDER BY distance_km NULLS LAST, g.name
         LIMIT $4"
    ))
    .bind(viewer)
    .bind(pattern)
    .bind(discipline)
    .bind(limit)
    .fetch_all(ex)
    .await?)
}

pub async fn get<'e>(ex: impl PgExecutor<'e>, viewer: Uuid, id: Uuid) -> AppResult<Option<Gym>> {
    Ok(sqlx::query_as::<_, Gym>(&format!("{SELECT} WHERE g.id = $2"))
        .bind(viewer)
        .bind(id)
        .fetch_optional(ex)
        .await?)
}
