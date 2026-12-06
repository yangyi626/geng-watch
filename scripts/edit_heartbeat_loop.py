#!/usr/bin/env python3
"""Build a complete heartbeat double-beat loop from the existing licensed take.

Production edit only: no playback, provider requests or game/test execution.
The source must be the pre-edit Ogg (recoverable from the recipe's git baseline).
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE_SHA = "b57d4653c27c8b44ae906d702c70944c29ac419a6d6141b1d119e0f1ec601b9d"
TARGET = "assets/audio/ui/heartbeat.ogg"


def build(source):
    if hashlib.sha256(source.read_bytes()).hexdigest() != SOURCE_SHA:
        raise ValueError("Use the original pre-edit heartbeat, not the finished loop")
    target = ROOT / TARGET
    subprocess.run([
        "ffmpeg", "-nostdin", "-y", "-v", "error", "-i", str(source),
        "-vn", "-af", "atrim=start=3:end=4.2,asetpts=PTS-STARTPTS,"
        "afade=t=in:d=0.005,afade=t=out:st=1.195:d=0.005",
        "-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", str(target)
    ], check=True)
    digest = hashlib.sha256(target.read_bytes()).hexdigest()
    for name in ["asset_licenses.json", "opening_v3_media.json", "opening_v5_media.json", "director_v7_media.json"]:
        path = ROOT / "data" / name
        data = json.loads(path.read_text())
        for entry in data["assets"]:
            if entry["file"] == TARGET:
                entry["sha256"] = digest
                if "duration" in entry:
                    entry.update(duration=1.2, loop=True)
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    recipe_path = ROOT / "data/media/audio_edits.json"
    data = json.loads(recipe_path.read_text()) if recipe_path.exists() else {"version": 1, "edits": {}}
    data["edits"]["heartbeat_complete_cycle"] = {
        "file": TARGET, "sha256": digest, "duration": 1.2, "loop": True,
        "source_file": TARGET, "source_git_commit": "e0b188a40595304c67bab338b80569e536993c01", "source_sha256": SOURCE_SHA,
        "original_generation": "opening-v3-heartbeat",
        "original_source_sha256": "a1019f4c0b251459d5fafbdbb5b431e903a498a18f426d4f35e7d6b0fa1013fa",
        "license": "CC-BY-4.0", "attribution": "望秦社 / Geng contributors",
        "edit": "Extract original 3.0–4.2 seconds (stable double beat), 5 ms boundary fades; preserve level; Vorbis q5 mono 44100 Hz",
        "purpose": "Remove irregular pickup and padded tail that skipped a beat on wrap; existing double-beat recording only"
    }
    recipe_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"file": TARGET, "duration": 1.2, "sha256": digest}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    build(parser.parse_args().source)
