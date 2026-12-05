#!/usr/bin/env python3
"""Check the native release's engine target, asset rights and file integrity."""
from pathlib import Path
import hashlib
import json
import re

ROOT = Path(__file__).resolve().parents[1]


def verify():
    for obsolete in ["src", "vendor", "dist", "preview", "node_modules", "package.json",
                     "package-lock.json", "Play.html", "index.html"]:
        assert not (ROOT / obsolete).exists(), f"Legacy web implementation present: {obsolete}"
    assert not list((ROOT / "scripts").glob("*.mjs")), "Legacy npm build scripts present"
    assert not list((ROOT / "tests").glob("*.test.mjs")), "Legacy JavaScript test suite present"
    project = (ROOT / "project.godot").read_text()
    assert 'PackedStringArray("4.7", "GL Compatibility")' in project, "Godot 4.7 target missing"
    assert 'run/main_scene="res://scenes/main.tscn"' in project
    license_text = (ROOT / "LICENSE").read_text()
    assert "GNU AFFERO GENERAL PUBLIC LICENSE" in license_text and len(license_text) > 30000
    assert "Version 3, 19 November 2007" in license_text
    manifest = json.loads((ROOT / "data/asset_licenses.json").read_text())
    assert manifest["code_license"] == "AGPL-3.0-only"
    assert manifest["team_asset_license"] == "CC-BY-4.0"
    assert {item["component"] for item in manifest["third_party_software"]} == {"Godot Engine"}
    entries = manifest["assets"]
    paths = [entry["file"] for entry in entries]
    assert len(paths) == len(set(paths)), "Duplicate asset license entry"
    on_disk = {
        path.relative_to(ROOT).as_posix()
        for path in (ROOT / "assets").rglob("*")
        if path.is_file() and not path.name.endswith((".import", ".uid"))
    }
    assert set(paths) == on_disk, f"Asset coverage differs: {set(paths) ^ on_disk}"
    allowed = {"CC-BY-4.0", "CC-BY-3.0", "CC-BY-SA-3.0", "CC0-1.0", "OFL-1.1"}
    for entry in entries:
        path = ROOT / entry["file"]
        assert entry["license"] in allowed and entry.get("attribution"), path
        assert hashlib.sha256(path.read_bytes()).hexdigest() == entry["sha256"], path
    for component in manifest["third_party_software"]:
        assert (ROOT / component["notice"]).is_file(), component
        if "copyrights" in component:
            assert (ROOT / component["copyrights"]).is_file(), component
    for name in ["CC-BY-4.0.txt", "CC-BY-3.0.txt", "CC-BY-SA-3.0.txt", "CC0-1.0.txt",
                 "NOTO-OFL.txt", "GODOT.txt", "GODOT-COPYRIGHT.txt", "PROJECT-MIT-LEGACY.txt"]:
        assert (ROOT / "LICENSES" / name).stat().st_size > 500, name
    for scene in (ROOT / "scenes").glob("*.tscn"):
        assert not re.search(r'type="[^"]*3D"', scene.read_text()), scene
    credits = (ROOT / "scripts/godot/main.gd").read_text()
    assert "项目代码：AGPL-3.0-only" in credits and "Godot 4.7" in credits
    assert "程序与原创程序材质：MIT" not in credits
    for notice in ["ASSET_LICENSE.md", "NOTICE.md", "AUDIO_CREDITS.md", "MEDIA_CREDITS.md"]:
        assert (ROOT / notice).is_file(), notice
    return {"suite": "Godot 4.7 release preflight", "passed": True, "assets": len(entries)}


if __name__ == "__main__":
    print(json.dumps(verify(), ensure_ascii=False))
