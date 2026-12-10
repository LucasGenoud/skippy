# Full-stack image: builds both web clients and the Rust backend, then serves
# the selected client and the API from one runtime on :8787.

# --- 1. Flutter web bundle ---------------------------------------------------
# Flutter comes from its own tag rather than a prebuilt image: the cirruslabs
# image stopped at 3.44, older than the Dart SDK the lockfile needs.
FROM debian:trixie-slim AS web
ARG FLUTTER_VERSION=3.47.1
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates curl git unzip xz-utils \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch ${FLUTTER_VERSION} \
        https://github.com/flutter/flutter.git /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
RUN flutter config --no-analytics --no-cli-animations \
    && flutter precache --web
WORKDIR /src
ARG CLIENT_VERSION=0.0.0
ARG VERSION_SUFFIX=-dev+local
COPY app/pubspec.yaml app/pubspec.lock ./
RUN flutter pub get
COPY app/ ./
# --wasm ships a WebAssembly (skwasm) build alongside a plain JS fallback;
# the loader picks at runtime, so browsers without WasmGC still work. The
# wasm renderer noticeably smooths animation-heavy screens like the grid.
RUN flutter build web --wasm --release \
    --dart-define=SKIPPY_CLIENT_VERSION=${CLIENT_VERSION}${VERSION_SUFFIX}

# --- 2. Next.js web client ---------------------------------------------------
FROM node:22-slim AS web-next
WORKDIR /src
COPY web/package.json web/package-lock.json ./
RUN npm ci
COPY web/ ./
ARG CLIENT_VERSION=0.0.0
ARG VERSION_SUFFIX=-dev+local
RUN NEXT_PUBLIC_SKIPPY_CLIENT_VERSION=${CLIENT_VERSION}${VERSION_SUFFIX} npm run build

# --- 3. Rust server ----------------------------------------------------------
FROM rust:trixie AS server
WORKDIR /src
ARG SERVER_VERSION=0.0.0
ARG VERSION_SUFFIX=-dev+local
ENV SERVER_VERSION=${SERVER_VERSION}${VERSION_SUFFIX}
COPY backend/ ./
RUN cargo build --release

# --- 4. Runtime ----------------------------------------------------------------
FROM debian:trixie-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates gosu passwd \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system sticky-notes \
    && useradd --system --gid sticky-notes --home-dir /nonexistent \
        --shell /usr/sbin/nologin sticky-notes \
    && install -d -o sticky-notes -g sticky-notes /data
WORKDIR /app
COPY --from=server /src/target/release/sticky-notes-server /app/
COPY --from=web /src/build/web /app/web
COPY --from=web-next /src/out /app/web-next
COPY --chmod=0755 docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh

ENV WEB=/app/web \
    WEB_NEXT=/app/web-next \
    DB=/data/sticky_notes.db \
    UPLOADS=/data/uploads \
    BACKUP_DIR=/backups

VOLUME ["/data"]
EXPOSE 8787
ENTRYPOINT ["/usr/local/bin/docker-entrypoint.sh"]
CMD ["/app/sticky-notes-server"]
