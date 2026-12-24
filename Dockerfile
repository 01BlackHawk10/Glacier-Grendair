# Stage 1: Export the Godot 4.5.2 project to Web (HTML5/WASM)
FROM debian:bookworm-slim AS builder

ARG GODOT_VERSION=4.5.2-stable
ARG GODOT_TEMPLATE_DIR=4.5.2.stable

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    libfontconfig1 \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Install Godot headless binary
RUN curl -fsSL "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip" -o /tmp/godot.zip \
    && unzip -q /tmp/godot.zip -d /tmp/godot \
    && mv "/tmp/godot/Godot_v${GODOT_VERSION}_linux.x86_64" /usr/local/bin/godot \
    && chmod +x /usr/local/bin/godot \
    && rm -rf /tmp/godot /tmp/godot.zip

# Install Godot Web export templates only to keep Docker disk usage small
RUN mkdir -p "/root/.local/share/godot/export_templates/${GODOT_TEMPLATE_DIR}" \
    && curl -fsSL "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz" -o /tmp/templates.tpz \
    && unzip -q /tmp/templates.tpz "templates/web_*" "templates/version.txt" -d /tmp/templates \
    && mv /tmp/templates/templates/* "/root/.local/share/godot/export_templates/${GODOT_TEMPLATE_DIR}/" \
    && rm -rf /tmp/templates /tmp/templates.tpz

WORKDIR /game
COPY . .

RUN mkdir -p /game/build/web \
    && godot --headless --path /game --export-release "Web" /game/build/web/index.html \
    && cp -f /game/assets/icons/favicon.svg /game/build/web/favicon.svg

# Stage 2: Serve exported static files with nginx
FROM nginx:1.27-alpine

ENV PORT=10000
ENV NGINX_ENVSUBST_FILTER=^PORT$

COPY nginx.conf.template /etc/nginx/templates/default.conf.template
COPY --from=builder /game/build/web /usr/share/nginx/html

EXPOSE 10000
