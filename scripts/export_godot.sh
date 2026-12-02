#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
geng_godot="${GENG_GODOT:-godot}"
mkdir -p builds/linux builds/windows builds/web
"$geng_godot" --headless --editor --import --path .
for geng_preset in Linux Windows Web; do
  "$geng_godot" --headless --path . --export-release "$geng_preset"
done
cp scripts/web/start-web.sh scripts/web/start-web.bat builds/web/
chmod +x builds/web/start-web.sh
