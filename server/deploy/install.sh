#!/usr/bin/env bash
# 在 Ubuntu 上安装/更新 cola-sync（直连模式，不用 nginx）
# 用法（root）: bash deploy/install.sh
# 可选环境变量:
#   COLA_SYNC_PORT        监听端口，默认 8000
#   COLA_SYNC_START_MODE  systemd（默认）或 direct（nohup 后台，不用 systemd）
#   COLA_SYNC_PIP_INDEX   pip 镜像，默认阿里云
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "请用 root 执行: sudo bash $0" >&2
  exit 1
fi

SRC="$(cd "$(dirname "$0")/.." && pwd)"
DEST="/opt/cola-sync"
DATA="/var/lib/cola-sync"
PORT="${COLA_SYNC_PORT:-8000}"
PIP_INDEX="${COLA_SYNC_PIP_INDEX:-https://mirrors.aliyun.com/pypi/simple}"

echo "==> 安装系统依赖"
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y python3 python3-venv curl rsync

echo "==> 创建运行用户与目录"
if ! id cola-sync >/dev/null 2>&1; then
  useradd --system --home "$DEST" --shell /usr/sbin/nologin cola-sync
fi
mkdir -p "$DEST" "$DATA"
chown -R cola-sync:cola-sync "$DEST" "$DATA"
chmod 700 "$DATA"

echo "==> 准备代码目录 $DEST"
mkdir -p "$DEST/app" "$DEST/tools" "$DEST/deploy"
if [ "$SRC" != "$DEST" ]; then
  cp -a "$SRC/app/." "$DEST/app/"
  if [ -d "$SRC/tools" ]; then
    cp -a "$SRC/tools/." "$DEST/tools/"
  fi
  cp -a "$SRC/deploy/." "$DEST/deploy/"
  cp -a "$SRC/requirements.txt" "$DEST/requirements.txt"
  if [ -f "$SRC/README.md" ]; then
    cp -a "$SRC/README.md" "$DEST/README.md"
  fi
else
  echo "代码已在 ${DEST}，跳过拷贝"
fi

echo "==> 安装 Python 依赖"
if [ ! -x "$DEST/venv/bin/python" ]; then
  python3 -m venv "$DEST/venv"
fi
"$DEST/venv/bin/pip" install --upgrade pip
"$DEST/venv/bin/pip" install -r "$DEST/requirements.txt" -i "$PIP_INDEX"

echo "==> 配置 Token"
if [ ! -f /etc/cola-sync.env ]; then
  TOKEN="$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
  printf 'COLA_SYNC_TOKEN=%s\nCOLA_SYNC_ROOT=%s\nCOLA_SYNC_HISTORY=20\n' \
    "$TOKEN" "$DATA" > /etc/cola-sync.env
  chmod 600 /etc/cola-sync.env
  echo "已生成 /etc/cola-sync.env"
else
  echo "沿用已有的 /etc/cola-sync.env"
fi

chown -R cola-sync:cola-sync "$DEST"
START_MODE="${COLA_SYNC_START_MODE:-systemd}"

if [ "$START_MODE" = "direct" ]; then
  echo "==> 后台启动（direct 模式，不使用 systemd）"
  systemctl disable --now cola-sync 2>/dev/null || true
  bash "$DEST/deploy/start.sh" "$PORT"
else
  echo "==> 安装 systemd 服务（直连 0.0.0.0:${PORT}）"
  sed "s/--port 8000/--port $PORT/" "$DEST/deploy/cola-sync-direct.service" \
    > /etc/systemd/system/cola-sync.service
  systemctl daemon-reload
  systemctl enable cola-sync
  systemctl restart cola-sync

  echo "==> 等待服务就绪"
  OK=0
  for _ in $(seq 1 20); do
    if curl -fsS "http://127.0.0.1:$PORT/api/v1/health" >/dev/null 2>&1; then
      OK=1
      break
    fi
    sleep 1
  done
  if [ "$OK" -ne 1 ]; then
    echo "服务未就绪，最近日志：" >&2
    journalctl -u cola-sync -n 50 --no-pager >&2 || true
    exit 1
  fi
fi

echo
echo "部署完成 ✅"
echo "  监听端口: $PORT"
echo "  数据目录: $DATA"
echo "  健康检查: http://127.0.0.1:$PORT/api/v1/health"
echo "  Token:   $(grep '^COLA_SYNC_TOKEN=' /etc/cola-sync.env | cut -d= -f2-)"
echo
echo "记得在云安全组 / ufw 放行 TCP ${PORT}，并把 App 地址填成 http://<公网IP>:${PORT}"
if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
  echo "检测到 ufw 已启用，请手动执行: ufw allow $PORT/tcp"
fi
