# Trang quản trị (React + Ant Design) → /web/admin
FROM node:22-slim AS admin
WORKDIR /web/admin-web
COPY admin-web/package.json admin-web/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY admin-web ./
RUN npm run build

FROM rust:1-slim-bookworm AS builder
WORKDIR /app
COPY Cargo.toml Cargo.lock* ./
COPY migrations ./migrations
COPY src ./src
RUN cargo build --release

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
COPY --from=builder /app/target/release/dam-nhau-api /usr/local/bin/dam-nhau-api
# Trang quản trị tĩnh, phục vụ tại /admin
COPY --from=admin /web/admin /srv/admin
ENV ADMIN_UI_DIR=/srv/admin
EXPOSE 8080
CMD ["dam-nhau-api"]
