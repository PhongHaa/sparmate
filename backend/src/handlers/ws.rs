use axum::{
    extract::{
        ws::{Message as WsMessage, WebSocket, WebSocketUpgrade},
        Query, State,
    },
    response::Response,
};
use futures_util::{SinkExt, StreamExt};
use serde::Deserialize;
use tokio::sync::mpsc;
use uuid::Uuid;

use crate::{
    auth::jwt,
    error::{AppError, AppResult},
    repositories::user_repo,
    state::AppState,
};

#[derive(Deserialize)]
pub struct WsQuery {
    token: String,
}

/// `GET /ws?token=<jwt>` — kênh một chiều server -> client cho sự kiện realtime.
/// (Trình duyệt/WebSocket client không gửi được header Authorization nên dùng query.)
pub async fn handler(
    ws: WebSocketUpgrade,
    State(state): State<AppState>,
    Query(q): Query<WsQuery>,
) -> AppResult<Response> {
    let user_id = jwt::verify(&q.token, &state.config.jwt_secret)?;
    if !user_repo::is_active(&state.db, user_id).await? {
        return Err(AppError::Unauthorized);
    }
    Ok(ws.on_upgrade(move |socket| handle_socket(socket, state, user_id)))
}

async fn handle_socket(socket: WebSocket, state: AppState, user_id: Uuid) {
    let (mut sink, mut stream) = socket.split();
    let (tx, mut rx) = mpsc::unbounded_channel::<String>();
    let conn_id = state.hub.register(user_id, tx).await;
    tracing::debug!(%user_id, conn_id, "WebSocket kết nối");

    let mut send_task = tokio::spawn(async move {
        while let Some(payload) = rx.recv().await {
            if sink.send(WsMessage::Text(payload.into())).await.is_err() {
                break;
            }
        }
    });

    // Client không cần gửi gì; chỉ đọc để phát hiện đóng kết nối (ping/pong do axum xử lý).
    let mut recv_task = tokio::spawn(async move {
        while let Some(Ok(msg)) = stream.next().await {
            if matches!(msg, WsMessage::Close(_)) {
                break;
            }
        }
    });

    tokio::select! {
        _ = &mut send_task => recv_task.abort(),
        _ = &mut recv_task => send_task.abort(),
    }

    state.hub.unregister(user_id, conn_id).await;
    tracing::debug!(%user_id, conn_id, "WebSocket ngắt");
}
