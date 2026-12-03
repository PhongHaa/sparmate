use std::{
    collections::HashMap,
    sync::atomic::{AtomicU64, Ordering},
};

use tokio::sync::{mpsc::UnboundedSender, RwLock};
use uuid::Uuid;

use super::WsEvent;

/// Quản lý kết nối WebSocket theo user (một user có thể mở nhiều thiết bị).
///
/// Chạy trong bộ nhớ của một instance. Khi scale nhiều instance, thay bằng
/// Redis Pub/Sub hoặc NATS để fan-out sự kiện giữa các node.
pub struct Hub {
    next_id: AtomicU64,
    clients: RwLock<HashMap<Uuid, Vec<(u64, UnboundedSender<String>)>>>,
}

impl Hub {
    pub fn new() -> Self {
        Self {
            next_id: AtomicU64::new(1),
            clients: RwLock::new(HashMap::new()),
        }
    }

    pub async fn register(&self, user_id: Uuid, tx: UnboundedSender<String>) -> u64 {
        let conn_id = self.next_id.fetch_add(1, Ordering::Relaxed);
        self.clients
            .write()
            .await
            .entry(user_id)
            .or_default()
            .push((conn_id, tx));
        conn_id
    }

    pub async fn unregister(&self, user_id: Uuid, conn_id: u64) {
        let mut clients = self.clients.write().await;
        if let Some(list) = clients.get_mut(&user_id) {
            list.retain(|(id, _)| *id != conn_id);
            if list.is_empty() {
                clients.remove(&user_id);
            }
        }
    }

    /// Ngắt mọi kết nối của một user (khi bị khoá): bỏ sender thì vòng gửi tự đóng socket.
    pub async fn disconnect(&self, user_id: Uuid) {
        self.clients.write().await.remove(&user_id);
    }

    pub async fn send(&self, user_id: Uuid, event: &WsEvent) {
        let payload = match serde_json::to_string(event) {
            Ok(p) => p,
            Err(e) => {
                tracing::error!(error = %e, "Không serialize được WsEvent");
                return;
            }
        };
        let clients = self.clients.read().await;
        if let Some(list) = clients.get(&user_id) {
            for (_, tx) in list {
                let _ = tx.send(payload.clone());
            }
        }
    }
}
