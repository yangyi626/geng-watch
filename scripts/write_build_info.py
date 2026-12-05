#!/usr/bin/env python3
"""Pin distributable builds to clean, reproducible source and Godot versions."""
from datetime import datetime, timezone
from pathlib import Path
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
if len(sys.argv) != 2 or not sys.argv[1].startswith("4.7.stable."):
    raise SystemExit("Supply the actual Godot 4.7 stable version string")
changes = subprocess.check_output(["git", "status", "--porcelain", "--untracked-files=normal"],
                                  cwd=ROOT, text=True).strip()
if changes:
    raise SystemExit("Commit release changes before export so corresponding source is exact")
commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
info = {"commit": commit, "godot": sys.argv[1], "code_license": "AGPL-3.0-only",
        "team_asset_license": "CC-BY-4.0", "built_at": datetime.now(timezone.utc).isoformat(),
        "source_url": "https://github.com/yangyi626/geng-watch/tree/" + commit}
(ROOT / "data/build_info.json").write_text(json.dumps(info, indent=2) + "\n")
print(json.dumps(info))
