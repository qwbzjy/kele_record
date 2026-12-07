#!/usr/bin/env bash
# 一键部署：本机打包 -> scp 上传 -> 远端安装
# 用法: bash deploy/deploy.sh root@<公网IP> [端口]
set -euo pipefail
cd "$(dirname "$0")/.."

HOST="${1:-}"
PORT="${2:-8000}"
if [ -z "$HOST" ]; then
  echo "用法: bash deploy/deploy.sh root@<公网IP> [端口]" >&2
  exit 1
fi

ARCHIVE="$(bash deploy/package.sh)"
BASENAME="$(basename "$ARCHIVE")"

echo "==> 上传到 $HOST:/tmp/$BASENAME"
scp "$ARCHIVE" "$HOST:/tmp/$BASENAME"

echo "==> 远端解压并安装"
ssh "$HOST" "mkdir -p /opt/cola-sync && tar xzf /tmp/$BASENAME -C /opt/cola-sync --strip-components=1 && COLA_SYNC_PORT=$PORT bash /opt/cola-sync/deploy/install.sh"
