#!/usr/bin/env bash
# 后台启动 cola-sync（不用 systemd），可指定端口和 Token
# 用法: sudo bash deploy/start.sh [端口] [Token]     端口默认 8000；Token 优先于 env 文件
set -euo pipefail

PORT="${1:-8000}"
TOKEN_ARG="${2:-}"
case "$PORT" in
  ''|*[!0-9]*) echo "端口必须是数字: $PORT" >&2; exit 1 ;;
esac

DEST="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$DEST/$(basename "$0")"
ENV_FILE="${COLA_SYNC_ENV_FILE:-/etc/cola-sync.env}"
RUN_USER="${COLA_SYNC_USER:-cola-sync}"
LOG="${COLA_SYNC_LOG:-/var/lib/cola-sync/cola-sync.log}"
PIDFILE="${COLA_SYNC_PIDFILE:-/var/lib/cola-sync/cola-sync.pid}"

[ -x "$DEST/venv/bin/uvicorn" ] || {
  echo "找不到 $DEST/venv/bin/uvicorn，请先执行 deploy/install.sh 或手动建 venv" >&2
  exit 1
}
if [ ! -f "$ENV_FILE" ] && [ -z "$TOKEN_ARG" ]; then
  echo "找不到 ${ENV_FILE}，且没有传入 Token（用法: start.sh 端口 Token）" >&2
  exit 1
fi

# 以 root 运行时：先读取环境变量，再切到运行用户。
# 这样 /etc/cola-sync.env 保持 600 root 权限，cola-sync 用户无需读取。
if [ "$(id -u)" -eq 0 ] && [ "$RUN_USER" != "root" ]; then
  if ! id "$RUN_USER" >/dev/null 2>&1; then
    echo "用户 $RUN_USER 不存在，请先执行 deploy/install.sh" >&2
    exit 1
  fi
  set -a
  if [ -f "$ENV_FILE" ]; then
    # shellcheck disable=SC1090
    . "$ENV_FILE"
  fi
  set +a
  if [ -n "$TOKEN_ARG" ]; then
    export COLA_SYNC_TOKEN="$TOKEN_ARG"
  fi

  # 显式把 COLA_SYNC_* 传给子进程，避免 runuser 清理环境
  ENV_PASS=()
  for name in $(compgen -e); do
    case "$name" in
      COLA_SYNC_*) ENV_PASS+=("$name=${!name}") ;;
    esac
  done
  exec runuser -u "$RUN_USER" -- env "${ENV_PASS[@]}" COLA_SYNC_ENV_LOADED=1 "$SCRIPT" "$@"
fi

if [ "${COLA_SYNC_ENV_LOADED:-0}" != "1" ]; then
  if [ -f "$ENV_FILE" ]; then
    [ -r "$ENV_FILE" ] || { echo "无法读取 ${ENV_FILE}，请用 sudo 运行" >&2; exit 1; }
    set -a
    # shellcheck disable=SC1090
    . "$ENV_FILE"
    set +a
  fi
  if [ -n "$TOKEN_ARG" ]; then
    export COLA_SYNC_TOKEN="$TOKEN_ARG"
  fi
fi

if [ -f "$PIDFILE" ]; then
  OLD="$(cat "$PIDFILE" 2>/dev/null || true)"
  if [ -n "$OLD" ] && kill -0 "$OLD" 2>/dev/null; then
    echo "已在运行: PID ${OLD}，先执行 bash ${DEST}/deploy/stop.sh" >&2
    exit 1
  fi
  rm -f "$PIDFILE"
fi

mkdir -p "$(dirname "$LOG")"

cd "$DEST"
nohup "$DEST/venv/bin/uvicorn" app.main:app \
  --host 0.0.0.0 --port "$PORT" \
  >>"$LOG" 2>&1 &
NEW_PID=$!
echo "$NEW_PID" > "$PIDFILE"

CURL="$(command -v curl || echo /usr/bin/curl)"
for _ in $(seq 1 20); do
  if "$CURL" -fsS "http://127.0.0.1:$PORT/api/v1/health" >/dev/null 2>&1; then
    echo "启动成功: PID $NEW_PID, 端口 $PORT"
    echo "日志: $LOG"
    echo "停止: sudo bash $DEST/deploy/stop.sh"
    exit 0
  fi
  sleep 1
done

echo "健康检查失败，日志末尾：" >&2
tail -n 30 "$LOG" >&2 || true
kill "$NEW_PID" 2>/dev/null || true
rm -f "$PIDFILE"
exit 1
