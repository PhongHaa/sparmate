use uuid::Uuid;

use crate::{
    error::AppResult,
    models::{
        gym::{Gym, GymsQuery},
        user::{ensure_in, DISCIPLINES},
    },
    repositories::gym_repo,
    state::AppState,
};

pub async fn search(state: &AppState, me: Uuid, q: GymsQuery) -> AppResult<Vec<Gym>> {
    let text = q.q.as_deref().map(str::trim).filter(|s| !s.is_empty());
    let discipline = q.discipline.as_deref().filter(|d| !d.is_empty());
    if let Some(d) = discipline {
        ensure_in(d, DISCIPLINES, "Môn võ không hợp lệ")?;
    }
    gym_repo::search(&state.db, me, text, discipline, q.limit.unwrap_or(30).clamp(1, 100)).await
}
