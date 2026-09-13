#!/usr/bin/env bash
# CubeWorld Wiki 本地预览（gollum）
# 用法: ./preview.sh [start|stop|status] [端口]   端口默认 4567
set -u
WIKI_DIR="$(cd "$(dirname "$0")" && pwd)"
PID_FILE="$WIKI_DIR/.gollum.pid"
LOG_FILE="$WIKI_DIR/.gollum.log"
# 用户级 gem 可执行目录（gollum 装在这里，可能不在系统 PATH；ruby 3.3.x 的 ABI 目录为 3.3.0）
export PATH="$HOME/.local/share/gem/ruby/3.3.0/bin:$PATH"

is_running() {
  [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

case "${1:-start}" in
  start)
    PORT="${2:-4567}"
    if is_running; then
      echo "gollum 已在运行（PID $(cat "$PID_FILE")）：http://127.0.0.1:$PORT"
      exit 0
    fi
    echo "启动 gollum：http://127.0.0.1:$PORT（日志 $LOG_FILE）"
    nohup gollum --port "$PORT" "$WIKI_DIR" >"$LOG_FILE" 2>&1 &
    echo $! > "$PID_FILE"
    sleep 3
    if is_running; then
      echo "已启动（PID $(cat "$PID_FILE")）→ 浏览器打开 http://127.0.0.1:$PORT"
    else
      echo "启动失败，查看日志："; tail -20 "$LOG_FILE"; rm -f "$PID_FILE"; exit 1
    fi
    ;;
  stop)
    if is_running; then
      kill "$(cat "$PID_FILE")" && rm -f "$PID_FILE" && echo "已停止"
    else
      echo "未在运行"; rm -f "$PID_FILE"
    fi
    ;;
  status)
    if is_running; then
      echo "运行中（PID $(cat "$PID_FILE")）：http://127.0.0.1:4567"
    else
      echo "未运行"
    fi
    ;;
  *)
    echo "用法: $0 [start|stop|status] [端口]"; exit 1
    ;;
esac
