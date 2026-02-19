#!/usr/bin/env bash
set -euo pipefail

export PORT="${PORT:-8080}"
export LIBRETRANSLATE_HOST="${LIBRETRANSLATE_HOST:-libretranslate}"
export LIBRETRANSLATE_PORT="${LIBRETRANSLATE_PORT:-5000}"

# Substitute only our env vars (leave nginx variables like $uri, $host alone)
envsubst '$PORT $LIBRETRANSLATE_HOST $LIBRETRANSLATE_PORT' \
  < /etc/nginx/nginx.conf.template > /tmp/nginx.conf

mkdir -p /tmp/client_body /tmp/proxy /tmp/fastcgi /tmp/uwsgi /tmp/scgi

echo "==> nginx proxy on port $PORT"
echo "    LibreTranslate -> ${LIBRETRANSLATE_HOST}:${LIBRETRANSLATE_PORT}"

exec nginx -c /tmp/nginx.conf -g 'daemon off;'
