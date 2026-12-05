#!/usr/bin/env python3
"""One-shot, resumable still-image production for the authorized A–D plan.

This is an image API, not video generation. Provider responses stay private.
Each reserved name is submitted at most once, including transport uncertainty.
"""
from pathlib import Path
from datetime import datetime, timezone
import argparse, base64, hashlib, importlib.util, json, subprocess, sys

ROOT = Path(__file__).resolve().parents[1]
PRIVATE = ROOT / ".local/media/resident-images"


def main():
    p = argparse.ArgumentParser()
    p.add_argument("name")
    a = p.parse_args()
    plan = json.loads((ROOT / "data/residents/art-production.json").read_text())
    item = next(x for x in plan["jobs"] if x["name"] == a.name)
    d = PRIVATE / a.name
    d.mkdir(parents=True, exist_ok=True)
    jp = d / "job.json"
    if jp.exists():
        print(
            json.dumps(
                {
                    "name": a.name,
                    "status": json.loads(jp.read_text())["status"],
                    "existing": True,
                }
            )
        )
        return
    sys.path.insert(0, str(ROOT / "scripts"))
    import produce_audio

    prompt = item["prompt"]
    payload = {
        "model": "gpt-image-2.6",
        "prompt": prompt,
        "size": item.get("size", "1024x1024"),
    }
    endpoint = "https://api.openai-next.com/v1/images/generations"
    key = produce_audio.credentials("elevenlabs")
    if item["provider"] == "minimax-edit":
        endpoint = "https://api.minimax.cn/v1/images/edits"
        key = produce_audio.credentials("minimax-tts")
        images = []
        for file in item["references"]:
            source = ROOT / file
            if not source.is_file():
                raise SystemExit("Missing reference: " + file)
            images.append(
                {
                    "image_url": "data:image/"
                    + ("jpeg" if source.suffix.lower() in [".jpg", ".jpeg"] else "png")
                    + ";base64,"
                    + base64.b64encode(source.read_bytes()).decode()
                }
            )
        payload = {
            "model": "MiniMax-H3-Image",
            "prompt": prompt,
            "images": images,
            "size": item["size"],
            "n": 1,
            "output_format": "png",
            "response_format": "url",
        }
    job = {
        "name": a.name,
        "job_id": "geng-abcd-art-" + a.name,
        "status": "unknown",
        "created_at": datetime.now(timezone.utc).isoformat(),
        "prompt": prompt,
        "model": payload["model"],
        "requested_size": payload["size"],
    }

    def record(state):
        job["status"] = state
        jp.write_text(json.dumps(job, ensure_ascii=False, indent=2) + "\n")
        subprocess.run(
            [
                "python3",
                "/root/.codex/skills/project-memory/scripts/memory_ctl.py",
                "--workspace-root",
                "/root",
                "append-job",
                "geng-watch",
                "--job-id",
                job["job_id"],
                "--platform",
                "resident-image",
                "--purpose",
                item["purpose"],
                "--cost-risk",
                "Authorized A-D still image, no video; one POST per identity, no automatic retry",
                "--status-query",
                "Read " + str(jp) + " and retained response; never repeat POST",
                "--status",
                state,
            ],
            check=True,
            capture_output=True,
        )

    (d / "request.private.json").write_text(json.dumps(payload, ensure_ascii=False))
    record("unknown")
    print("image submit", a.name, flush=True)
    r = subprocess.run(
        [
            "curl",
            "--disable",
            "--silent",
            "--show-error",
            "--max-time",
            "620" if item["provider"] == "minimax-edit" else "300",
            "--retry",
            "0",
            "--header",
            "@-",
            "--data-binary",
            "@" + str(d / "request.private.json"),
            "--output",
            str(d / "response.private.json"),
            "--write-out",
            "%{http_code}",
            endpoint,
        ],
        input="Authorization: Bearer " + key + "\nContent-Type: application/json\n",
        text=True,
        capture_output=True,
    )
    job.update(http=r.stdout, transport_exit=r.returncode)
    if r.returncode:
        record("unknown")
        raise SystemExit("Uncertain transport; no retry")
    response = json.loads((d / "response.private.json").read_text())
    if (
        r.stdout != "200"
        or response.get("error")
        or response.get("base_resp", {}).get("status_code", 0) != 0
    ):
        job["error"] = response.get("error", response.get("base_resp", {}))
        record("failed")
        raise SystemExit("Provider rejected request: " + str(job["error"]))
    data = response.get("data", [])
    if not isinstance(data, list) or not data:
        record("unknown")
        raise SystemExit("No image array")
    image = data[0]
    raw = d / "source.png"
    if image.get("b64_json"):
        raw.write_bytes(base64.b64decode(image["b64_json"]))
    elif image.get("url"):
        subprocess.run(
            [
                "curl",
                "--disable",
                "--silent",
                "--show-error",
                "--fail",
                "--location",
                "--proto",
                "=https",
                "--max-time",
                "180",
                "--output",
                str(raw),
                image["url"],
            ],
            check=True,
        )
    else:
        record("unknown")
        raise SystemExit("No image bytes")
    from PIL import Image

    im = Image.open(raw)
    im.load()
    job["size"] = list(im.size)
    job["sha256"] = hashlib.file_digest(raw.open("rb"), "sha256").hexdigest()
    job["request_id"] = response.get("request_id", response.get("id"))
    record("succeeded")
    print("image retained", a.name, im.size, flush=True)
    # Adopt plates immediately; people/prop mattes are a separate review step.
    if item.get("target"):
        target = ROOT / item["target"]
        target.parent.mkdir(parents=True, exist_ok=True)
        from PIL import ImageOps

        im = ImageOps.fit(
            im.convert("RGB"),
            tuple(map(int, item["size"].split("x"))),
            method=Image.Resampling.LANCZOS,
        )
        (
            im.save(target, quality=95)
            if target.suffix.lower() == ".jpg"
            else im.save(target)
        )


if __name__ == "__main__":
    main()
