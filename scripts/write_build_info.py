#!/usr/bin/env python3
"""Pin distributable builds to exact source and recorded Godot sidecar metadata."""
from datetime import datetime, timezone
from pathlib import Path
import argparse
import json
from source_snapshot import inspect_source

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("godot")
parser.add_argument("--capture-import-metadata", action="store_true")
args = parser.parse_args()
if not args.godot.startswith("4.7.stable."):
    raise SystemExit("Supply the actual Godot 4.7 stable version string")
try:
    commit, generated = inspect_source(ROOT)
except (RuntimeError, ValueError, OSError) as exc:
    raise SystemExit(str(exc)) from exc
info_path = ROOT / "data/build_info.json"
if args.capture_import_metadata:
    info = json.loads(info_path.read_text())
    if info["commit"] != commit or info["godot"] != args.godot:
        raise SystemExit("Source or engine changed while importing")
else:
    info = {"commit": commit, "godot": args.godot, "code_license": "AGPL-3.0-only",
            "team_asset_license": "CC-BY-4.0", "built_at": datetime.now(timezone.utc).isoformat(),
            "source_url": "https://github.com/yangyi626/geng-watch/tree/" + commit}
info["generated_import_files"] = generated
info_path.write_text(json.dumps(info, indent=2) + "\n")
print(json.dumps(info))
