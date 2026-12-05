#!/usr/bin/env python3
"""Pin distributable builds to clean, reproducible source and Godot versions."""
from datetime import datetime, timezone
from pathlib import Path
import json
import subprocess
import sys
import hashlib

ROOT = Path(__file__).resolve().parents[1]
if len(sys.argv) != 2 or not sys.argv[1].startswith("4.7.stable."):
    raise SystemExit("Supply the actual Godot 4.7 stable version string")
if (ROOT / ".git").exists():
    changes = subprocess.check_output(["git", "status", "--porcelain", "--untracked-files=normal"],
                                      cwd=ROOT, text=True).strip()
    if changes:
        raise SystemExit("Commit release changes before export so corresponding source is exact")
    commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
else:
    version_file = ROOT / "SOURCE_VERSION.json"
    files_file = ROOT / "SOURCE_FILES.json"
    if not version_file.is_file() or not files_file.is_file():
        raise SystemExit("Use a Git checkout or the complete corresponding-source ZIP")
    commit = json.loads(version_file.read_text())["commit"]
    for name, expected in json.loads(files_file.read_text()).items():
        source = (ROOT / name).resolve()
        if not source.is_relative_to(ROOT) or not source.is_file():
            raise SystemExit("Missing source file: " + name)
        if hashlib.sha256(source.read_bytes()).hexdigest() != expected:
            raise SystemExit("Source ZIP was modified; commit your changes in Git before a new release: " + name)
info = {"commit": commit, "godot": sys.argv[1], "code_license": "AGPL-3.0-only",
        "team_asset_license": "CC-BY-4.0", "built_at": datetime.now(timezone.utc).isoformat(),
        "source_url": "https://github.com/yangyi626/geng-watch/tree/" + commit}
(ROOT / "data/build_info.json").write_text(json.dumps(info, indent=2) + "\n")
print(json.dumps(info))
