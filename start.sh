#!/bin/sh
set -e

mkdir -p "${DATA_DIR:-/data}"

# nginx em background; api em foreground (se cair, a Northflank reinicia o container)
nginx -g 'daemon off;' &
NGINX_PID=$!

trap 'kill $NGINX_PID 2>/dev/null' TERM INT

exec node /app/server.js
