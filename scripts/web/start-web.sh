#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
echo "更 · The Night Watch — http://127.0.0.1:8060"
echo "请用桌面浏览器打开上面的地址；按 Ctrl+C 停止服务。"
exec python3 -m http.server 8060 --bind 127.0.0.1
