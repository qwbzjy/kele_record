#!/usr/bin/env bash
# 打包 server/ 为可上传的 tar.gz（排除缓存、venv、dist）
# 用法: bash deploy/package.sh [版本名]
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-$(date +%Y%m%d-%H%M%S)}"
NAME="cola-sync-server-$VERSION"
OUT_DIR="dist"

mkdir -p "$OUT_DIR"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

mkdir -p "$STAGE/cola-sync"
rsync -a \
  --exclude '__pycache__' \
  --exclude '*.pyc' \
  --exclude '.DS_Store' \
  --exclude 'venv' \
  --exclude 'dist' \
  ./ "$STAGE/cola-sync/"

# macOS 的 bsdtar 默认把扩展属性写进 pax 头，Linux 解压时会告警
TAR_FLAGS=(--no-xattrs)
if tar --version 2>/dev/null | grep -qi 'bsdtar'; then
  export COPYFILE_DISABLE=1
  TAR_FLAGS+=(--no-mac-metadata)
fi

tar -C "$STAGE" "${TAR_FLAGS[@]}" -czf "$OUT_DIR/$NAME.tar.gz" cola-sync

echo "已生成: $(pwd)/$OUT_DIR/$NAME.tar.gz" >&2
echo "大小: $(du -h "$OUT_DIR/$NAME.tar.gz" | cut -f1)" >&2
echo "$(pwd)/$OUT_DIR/$NAME.tar.gz"
