#!/usr/bin/env bash
# 停止后台运行的 cola-sync
# 用法: sudo bash deploy/stop.sh
set -euo pipefail

PIDFILE="${COLA_SYNC_PIDFILE:-/var/lib/cola-sync/cola-sync.pid}"

if [ ! -f "$PIDFILE" ]; then
  echo "未在运行（没有 ${PIDFILE}）"
  exit 0
fi

PID="$(cat "$PIDFILE" 2>/dev/null || true)"
if [ -z "$PID" ] || ! kill -0 "$PID" 2>/dev/null; then
  echo "进程不存在，清理 PID 文件"
  rm -f "$PIDFILE"
  exit 0
fi

kill "$PID"
for _ in $(seq 1 20); do
  if ! kill -0 "$PID" 2>/dev/null; then
    rm -f "$PIDFILE"
    echo "已停止 PID $PID"
    exit 0
  fi
  sleep 0.5
done

echo "10 秒未退出，强制结束" >&2
kill -9 "$PID" 2>/dev/null || true
rm -f "$PIDFILE"
echo "已强制停止 PID $PID"
