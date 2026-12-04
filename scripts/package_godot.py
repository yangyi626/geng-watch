#!/usr/bin/env python3
"""Package an already exported game, with independently accessible credits/assets."""
from pathlib import Path
import hashlib
import json
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "deliverables"
ADAPTED = ["sea_bed", "surf", "dog", "steps"]


def archive(name, entries):
    path = OUT / f"geng-watch-godot-{name}.zip"
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as package:
        for source, relative in sorted(entries, key=lambda pair: pair[1]):
            package.write(source, f"geng-watch-godot-{name}/{relative}")
    with zipfile.ZipFile(path) as package:
        bad = package.testzip()
        if bad:
            raise RuntimeError(f"Corrupt entry: {bad}")
    return {"file": path.name, "bytes": path.stat().st_size,
            "sha256": hashlib.file_digest(path.open("rb"), "sha256").hexdigest()}


def main():
    OUT.mkdir(exist_ok=True)
    common = [ROOT / name for name in [
        "README.md", "LICENSE", "AUDIO_CREDITS.md", "MEDIA_CREDITS.md", "assets/fonts/OFL.txt",
        "data/field_sources.json", "data/audio_manifest.json", "data/media_manifest.json", "data/night_curve.json",
        "vendor/THREE-LICENSE.txt",
    ]]
    tracked_docs = subprocess.check_output(["git","ls-files","-z","docs"],cwd=ROOT).decode().split("\0")
    common += [ROOT / name for name in tracked_docs if name.endswith(".md") and (ROOT / name).is_file()]
    common += sorted((ROOT / "LICENSES").glob("*.txt"))
    common += [ROOT / "data/opening_v3.json", ROOT / "data/opening_v3_media.json", ROOT / "data/opening_v5.json", ROOT / "data/opening_v5_media.json", ROOT / "data/media/drum_ui.json"]
    common += [ROOT / f"assets/audio/{name}.ogg" for name in ADAPTED]
    results = []
    for platform in ["linux", "windows", "web"]:
        build = ROOT / "builds" / platform
        required = {"linux": "Geng-Watch.x86_64", "windows": "Geng-Watch.exe", "web": "index.html"}[platform]
        if not (build / required).is_file():
            raise FileNotFoundError(f"Export {platform} before packaging")
        entries = [(p, p.relative_to(build).as_posix()) for p in build.rglob("*") if p.is_file()]
        entries += [(p, p.relative_to(ROOT).as_posix()) for p in common]
        results.append(archive(platform, entries))
    # Preserve both the native project and the original reference. Use Git's
    # ignore rules to omit engine caches, local tooling and generated builds.
    files = subprocess.check_output(
        ["git", "ls-files", "--cached", "-z"], cwd=ROOT
    ).decode().split("\0")
    entries = [(ROOT / name, name) for name in files if name and (ROOT / name).is_file()]
    results.append(archive("source", entries))
    (OUT / "SHA256SUMS.txt").write_text("".join(f"{r['sha256']}  {r['file']}\n" for r in results))
    (OUT / "packages.json").write_text(json.dumps(results, indent=2) + "\n")
    print(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
