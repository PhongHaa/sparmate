//! Đọc form multipart: một file ảnh (`file`) và các trường chữ.
use std::collections::HashMap;

use axum::extract::Multipart;

use crate::{
    error::{AppError, AppResult},
    services::media::MAX_IMAGE_BYTES,
};

pub struct Form {
    pub file: Option<Vec<u8>>,
    pub fields: HashMap<String, String>,
}

pub async fn read(mut multipart: Multipart) -> AppResult<Form> {
    let mut form = Form { file: None, fields: HashMap::new() };
    while let Some(field) = multipart
        .next_field()
        .await
        .map_err(|_| AppError::bad_request("Dữ liệu tải lên không hợp lệ"))?
    {
        let name = field.name().unwrap_or_default().to_string();
        if name == "file" {
            let bytes = field
                .bytes()
                .await
                .map_err(|_| AppError::bad_request("Ảnh quá lớn hoặc bị gián đoạn khi tải lên"))?;
            if bytes.len() > MAX_IMAGE_BYTES {
                return Err(AppError::bad_request("Ảnh tối đa 8MB"));
            }
            form.file = Some(bytes.to_vec());
        } else {
            let text = field
                .text()
                .await
                .map_err(|_| AppError::bad_request("Dữ liệu tải lên không hợp lệ"))?;
            form.fields.insert(name, text);
        }
    }
    Ok(form)
}
