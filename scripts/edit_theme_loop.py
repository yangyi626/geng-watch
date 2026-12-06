#!/usr/bin/env python3
"""Trim and wrap-crossfade the existing title theme without generating music."""
import argparse
from array import array
import math
import tempfile
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE_SHA = "12ca5eab672feb82aced6dfccf6c6ad55a2bd628daa28f1c743ee5d7d17fcc6e"
TARGET = "assets/audio/v7/main_theme.ogg"


def build(source):
    if hashlib.sha256(source.read_bytes()).hexdigest() != SOURCE_SHA:
        raise ValueError("Use the original 90-second theme, not an already edited loop")
    target = ROOT / TARGET
    # Work in exact stereo sample counts: a complete 1.2-second end/head
    # overlap followed by its original continuation at the file wrap.
    with tempfile.TemporaryDirectory(prefix="geng-theme-loop-") as folder:
        decoded = Path(folder) / "source.f32"
        edited = Path(folder) / "loop.f32"
        subprocess.run([
            "ffmpeg", "-nostdin", "-y", "-v", "error", "-i", str(source),
            "-vn", "-ar", "44100", "-ac", "2", "-f", "f32le", str(decoded)
        ], check=True)
        original = array("f")
        original.frombytes(decoded.read_bytes())
        channels, sample_rate = 2, 44100
        begin, end = round(0.15 * sample_rate), round(85.2 * sample_rate)
        overlap = round(1.2 * sample_rate)
        clip = original[begin * channels:end * channels]
        frames = len(clip) // channels
        result = clip[overlap * channels:(frames - overlap) * channels]
        seam = array("f")
        for frame in range(overlap):
            angle = frame / (overlap - 1) * math.pi / 2
            out_gain, in_gain = math.cos(angle), math.sin(angle)
            for channel in range(channels):
                tail = clip[(frames - overlap + frame) * channels + channel]
                head = clip[frame * channels + channel]
                seam.append(tail * out_gain + head * in_gain)
        result.extend(seam)
        edited.write_bytes(result.tobytes())
        subprocess.run([
            "ffmpeg", "-nostdin", "-y", "-v", "error", "-f", "f32le",
            "-ar", "44100", "-ac", "2", "-i", str(edited), "-c:a", "libvorbis",
            "-q:a", "5", str(target)
        ], check=True)
    metadata = subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries", "format=duration",
        "-of", "default=noprint_wrappers=1:nokey=1", str(target)
    ], text=True)
    if abs(float(metadata.strip()) - 83.85) > 1 / 44100:
        raise ValueError("Encoded production output does not match the edit length")
    digest = hashlib.sha256(target.read_bytes()).hexdigest()
    for name in ["asset_licenses.json", "director_v7_media.json"]:
        path = ROOT / "data" / name
        data = json.loads(path.read_text())
        for entry in data["assets"]:
            if entry["file"] == TARGET:
                entry["sha256"] = digest
                if "duration" in entry:
                    entry.update(duration=83.85, loop=True)
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    recipe = {
        "version": 1, "file": TARGET, "sha256": digest, "duration": 83.85, "loop": True,
        "source_file": TARGET, "source_git_commit": "be2ff26", "source_sha256": SOURCE_SHA,
        "original_generation": "director-v7-main-theme", "source_task_id": "task_CsA8RgqgrJP663Uqr01qtADLeXDS6rnm",
        "license": "CC-BY-4.0", "attribution": "望秦社 / Geng contributors",
        "edit": "Source 0.15–85.2 sec, 1.2 sec equal-power wrap crossfade, rotate joint to tail; retain amplitude, stereo44100 Vorbisq5",
        "purpose": "Remove title/preface loop head silence and fading/padded tail without new composition"
    }
    (ROOT / "data/media/theme_loop_edit.json").write_text(json.dumps(recipe, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({"file": TARGET, "duration": 83.85, "sha256": digest}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    build(parser.parse_args().source)
