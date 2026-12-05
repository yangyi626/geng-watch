#!/usr/bin/env python3
"""Adopt only completed jobs, normalize with measured loudness, retain QC."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import json, subprocess, re, hashlib, sys, os

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / ".local/review/abcd-r2-20261206/audio"
OUT.mkdir(parents=True, exist_ok=True)


def measure(path, target=-21):
    r = subprocess.run(
        [
            "ffmpeg",
            "-hide_banner",
            "-nostats",
            "-i",
            str(path),
            "-af",
            f"loudnorm=I={target}:TP=-1.5:LRA=9:print_format=json",
            "-f",
            "null",
            "-",
        ],
        capture_output=True,
        text=True,
        check=True,
    )
    match = re.findall(r'\{\s*"input_i".*?\}', r.stderr, re.S)
    if not match:
        raise RuntimeError("No loudness report")
    return json.loads(match[-1])


def adopt(pair):
    script, j = pair
    name = j["name"]
    folder = "audio-jobs" if script == "audio" else "jobs"
    state = json.loads((ROOT / ".local/media" / folder / (name + ".json")).read_text())
    if state["status"] != "succeeded":
        raise RuntimeError(name + " incomplete: " + state["status"])
    source_info = next(
        x
        for x in state.get("files", [])
        if x.get("kind", x.get("media_type")) in ["audio", "sound"]
        or Path(x.get("path", "")).suffix in [".wav", ".mp3", ".m4a", ".ogg"]
    )
    source = ROOT / source_info["path"]
    records = []
    for entry in j["outputs"]:
        target = ROOT / entry["file"]
        target.parent.mkdir(parents=True, exist_ok=True)
        length = entry.get("duration")
        voice = j["provider"] == "minimax-tts"
        lufs = -21
        initial = []
        if length:
            initial = [
                f"atrim=duration={length}",
                "asetpts=PTS-STARTPTS",
                f"apad=whole_dur={length}",
                f"atrim=duration={length}",
            ]
        tmp = OUT / (name + "-trim.wav")
        subprocess.run(
            [
                "ffmpeg",
                "-v",
                "error",
                "-y",
                "-i",
                str(source),
                "-af",
                ",".join(initial) if initial else "anull",
                "-ar",
                "44100",
                "-ac",
                "1" if script == "audio" else "2",
                str(tmp),
            ],
            check=True,
        )
        stats = measure(tmp, lufs)
        normal = f'loudnorm=I={lufs}:TP=-1.5:LRA=9:measured_I={stats["input_i"]}:measured_TP={stats["input_tp"]}:measured_LRA={stats["input_lra"]}:measured_thresh={stats["input_thresh"]}:offset={stats["target_offset"]}:linear=true'
        duration = float(
            subprocess.check_output(
                [
                    "ffprobe",
                    "-v",
                    "error",
                    "-show_entries",
                    "format=duration",
                    "-of",
                    "default=nw=1:nk=1",
                    str(tmp),
                ],
                text=True,
            ).strip()
        )
        fades = f',afade=t=in:d={3 if script=="music" else .008},afade=t=out:st={max(0,duration-(3 if script=="music" else .06))}:d={3 if script=="music" else .06}'
        codec = (
            ["-c:a", "pcm_s16le"]
            if target.suffix == ".wav"
            else ["-c:a", "libvorbis", "-q:a", "5"]
        )
        subprocess.run(
            [
                "ffmpeg",
                "-v",
                "error",
                "-y",
                "-i",
                str(tmp),
                "-af",
                normal + fades,
                "-ar",
                "32000" if voice else "44100",
                "-ac",
                "1" if script == "audio" else "2",
                *codec,
                str(target),
            ],
            check=True,
        )
        actual = measure(target, lufs)
        # Transient Foley can exceed the true-peak ceiling before reaching its
        # integrated target. Reduce crest factor instead of making it inaudible.
        if target.suffix == ".wav":
            for attempt in range(14):
                integrated = float(actual["input_i"])
                peak = float(actual["input_tp"])
                if abs(integrated + 21) <= 0.35 and peak <= -1.5:
                    break
                gain = max(-4, min(8, -21 - integrated))
                limited = OUT / (name + "-limited.wav")
                subprocess.run(
                    [
                        "ffmpeg",
                        "-v",
                        "error",
                        "-y",
                        "-i",
                        str(target),
                        "-af",
                        f"volume={gain}dB,alimiter=limit=0.60:attack=2:release=40:level=false",
                        "-ar",
                        "44100",
                        "-ac",
                        "1",
                        "-c:a",
                        "pcm_s16le",
                        str(limited),
                    ],
                    check=True,
                )
                os.replace(limited, target)
                actual = measure(target, lufs)
            if (
                abs(float(actual["input_i"]) + 21) > 0.4
                or float(actual["input_tp"]) > -1.5
            ):
                raise RuntimeError("Foley loudness/peak target not met: " + name)
        records.append(
            {
                "name": entry["name"],
                "file": entry["file"],
                "duration": duration,
                "channels": 1 if script == "audio" else 2,
                "loop": False,
                "sha256": hashlib.file_digest(target.open("rb"), "sha256").hexdigest(),
                "license": "CC-BY-4.0",
                "attribution": "望秦社 / Geng contributors",
                "loudness": actual,
                "voice": voice,
                "transcript": j.get("transcript", ""),
            }
        )
    tmp.unlink(missing_ok=True)
    return records


if __name__ == "__main__":
    pairs = [
        ("audio", j)
        for j in json.loads((ROOT / "data/media/audio_production.json").read_text())[
            "jobs"
        ]
        if j["name"].startswith("resident-v1-")
    ] + [
        ("music", j)
        for j in json.loads((ROOT / "data/media/production.json").read_text())["jobs"]
        if j["name"].startswith("resident-v1-")
    ]
    with ThreadPoolExecutor(max_workers=2) as pool:
        records = [r for batch in pool.map(adopt, pairs) for r in batch]
    media = json.loads((ROOT / "data/director_v7_media.json").read_text())
    by = {x["name"]: x for x in media["assets"]}
    spec = json.loads((ROOT / "data/director_v7.json").read_text())
    for r in records:
        by[r["name"]] = {
            k: r[k]
            for k in [
                "name",
                "file",
                "duration",
                "channels",
                "loop",
                "sha256",
                "license",
                "attribution",
            ]
        }
        if r["voice"]:
            spec["voices"][r["name"]] = r["transcript"]
    media["assets"] = list(by.values())
    (ROOT / "data/director_v7_media.json").write_text(
        json.dumps(media, ensure_ascii=False, indent=2) + "\n"
    )
    (ROOT / "data/director_v7.json").write_text(
        json.dumps(spec, ensure_ascii=False, indent=2) + "\n"
    )
    (OUT / "loudness-report.json").write_text(
        json.dumps(records, ensure_ascii=False, indent=2) + "\n"
    )
    print("adopted", len(records), "audio assets")
