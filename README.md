# Self-Hosting Container

Nginx reverse proxy + [LibreTranslate](https://libretranslate.com) in a clean, reproducible setup built with NixOS and Docker. Deploy to any VPS, Fly.io, Railway, or similar platform.

## Quick Start

```sh
cp .env.example .env
docker compose up
```

Open http://localhost:8080 for the dashboard, or http://localhost:8080/translate/ for LibreTranslate directly.

## Build Options

### Docker Compose (recommended)

```sh
docker compose up -d
```

### Nix-native Docker image (smallest, fully reproducible)

```sh
nix build .#dockerImage
docker load < result
docker run -p 8080:8080 self-hosted-proxy:latest
```

### Standalone Dockerfile

```sh
docker build -t self-hosted-proxy .
docker run -p 8080:8080 self-hosted-proxy
```

## Configuration

All settings via environment variables. Copy `.env.example` to `.env` to customize.

| Variable | Default | Description |
|----------|---------|-------------|
| `PORT` | `8080` | Proxy listen port |
| `LT_LANGUAGES` | `en,es,fr` | Languages to load (comma-separated) |
| `LT_CHAR_LIMIT` | `5000` | Max characters per translation request |
| `LT_REQ_LIMIT` | `100` | Max requests per minute per client |

## Deploy

### Fly.io

```sh
fly launch
fly deploy
```

### Railway / Render

Connect your repository -- the Dockerfile will be auto-detected.

### Any VPS (DigitalOcean, Linode, Hetzner)

```sh
git clone <your-repo>
cd self-hosting-container
cp .env.example .env
docker compose up -d
```

## Adding Services

1. Add the service to `docker-compose.yml`
2. Add an `upstream` block and `location` block in `nginx/nginx.conf.template`
3. Add a link card in `public/index.html`

Example for SearXNG:

```yaml
# docker-compose.yml
services:
  searxng:
    image: searxng/searxng:latest
    volumes:
      - searxng_data:/etc/searxng
    restart: unless-stopped
```

```nginx
# nginx/nginx.conf.template -- add upstream at the top
upstream searxng_backend {
    server searxng:8080;
}

# add inside the server block
location /search/ {
    proxy_pass http://searxng_backend/;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```

## Project Structure

```
flake.nix                  # Nix: reproducible Docker image + dev shell
Dockerfile                 # Multi-stage build for PaaS deployment
docker-compose.yml         # Service orchestration
nginx/
  nginx.conf.template      # Nginx reverse proxy config
public/
  index.html               # Dashboard landing page
entrypoint.sh              # Container entrypoint (standalone fallback)
.env.example               # Environment variable template
```

## How It Works

The setup has two layers:

**Nginx reverse proxy** (built with Nix for reproducibility) listens on `$PORT` and routes traffic to backend services. The `flake.nix` pins all dependencies (nginx, bash, coreutils, envsubst) to exact versions via nixpkgs.

**Backend services** (LibreTranslate, etc.) run in their own containers via docker-compose. Each gets a `location` block in the nginx config and an `upstream` definition.

The Dockerfile uses a multi-stage build: Nix resolves all dependencies in stage 1, then only the minimal runtime closure (~100MB of /nix/store paths) is copied to a slim Debian base in stage 2.

The Nix-native path (`nix build .#dockerImage`) uses `dockerTools.buildLayeredImage` to produce an even smaller image with no base OS overhead.

## Resource Requirements

| Setup | RAM | Disk | Notes |
|-------|-----|------|-------|
| Proxy only | 64 MB | 100 MB | Just nginx |
| + LibreTranslate (3 langs) | 2 GB | 8 GB | en, es, fr |
| + LibreTranslate (all langs) | 4+ GB | 16+ GB | ~45 languages |

Limit languages with `LT_LANGUAGES` to reduce resource usage.
