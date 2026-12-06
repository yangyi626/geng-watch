#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
geng_godot="${GENG_GODOT:-godot}"
geng_version="$("$geng_godot" --version)"
case "$geng_version" in
  4.7.stable.*) ;;
  *) echo "Godot 4.7 stable is required; found: $geng_version" >&2; exit 1 ;;
esac
python3 scripts/verify_release.py
python3 scripts/write_build_info.py "$geng_version"
mkdir -p builds/linux builds/windows builds/web
"$geng_godot" --headless --editor --import --path .
python3 scripts/write_build_info.py "$geng_version" --capture-import-metadata
for geng_preset in Linux Windows Web; do
  "$geng_godot" --headless --path . --export-release "$geng_preset"
done
cp scripts/web/start-web.sh scripts/web/start-web.bat builds/web/
chmod +x builds/web/start-web.sh
