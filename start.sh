#!/bin/sh
set -e

mkdir -p "${DATA_DIR:-/data}"

# nginx e mcp em background; api em foreground (se cair, a Northflank reinicia o container)
nginx -g 'daemon off;' &
NGINX_PID=$!

MCP_PORT=3100 OPENGYM_API_URL="http://127.0.0.1:${PORT:-3000}" node /app/mcp/src/http.js &
MCP_PID=$!

trap 'kill $NGINX_PID $MCP_PID 2>/dev/null' TERM INT

exec node /app/server.js
