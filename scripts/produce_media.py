#!/usr/bin/env python3
"""Offline MiniMax/Suno production, adapted from QIN.EXE's successful clients.

No service call is made by check, plan, or submit --dry-run. Each submit reserves
one local identity before POST; fetch only queries that identity. This tool never
loads QIN.EXE jobs, credentials, budgets, or assets.
"""
import argparse
import datetime as dt
import getpass
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
from urllib.parse import quote, urlsplit
import uuid

ROOT = Path(__file__).resolve().parents[1]
PLAN = ROOT / "data/media/production.json"
PRIVATE = ROOT / ".local/media"
PROJECT = "geng-watch"
MEMORY_CLI = Path("/root/.codex/skills/project-memory/scripts/memory_ctl.py")
PROVIDERS = {
    "minimax": ("https://api.minimax.cn", "MINIMAX_API_KEY"),
    "suno": ("https://api.openai-next.com/suno-music", "OPENAI_NEXT_API_KEY"),
}


class ProductionError(RuntimeError):
    pass


def stamp():
    return dt.datetime.now(dt.timezone.utc).isoformat()


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix=".media-")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(value, stream, ensure_ascii=False, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def job_path(name):
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,79}", name):
        raise ProductionError("Invalid job name.")
    return PRIVATE / "jobs" / (name + ".json")


def definitions():
    plan = json.loads(PLAN.read_text(encoding="utf-8"))
    if plan["project"] != PROJECT:
        raise ProductionError("Production plan belongs to a different project.")
    result = {}
    for item in plan["jobs"]:
        name = item["name"]
        job_path(name)
        if name in result or item["provider"] not in PROVIDERS:
            raise ProductionError("Invalid or duplicate production definition.")
        result[name] = item
    return result


def credential(provider):
    variable = PROVIDERS[provider][1]
    key = os.environ.get(variable, "").strip()
    if not key and sys.stdin.isatty():
        key = getpass.getpass(variable + " (hidden, not saved): ").strip()
    if not key or any(c in key for c in "\r\n"):
        raise ProductionError(variable + " is unavailable. Inject it into the private terminal environment or use the hidden terminal prompt.")
    return key


def require_tools():
    missing = [tool for tool in ("curl", "ffprobe", "ffmpeg") if not shutil.which(tool)]
    if missing:
        raise ProductionError("Install required tools before generation: " + ", ".join(missing))


def payload_digest(payload):
    return hashlib.sha256(json.dumps(payload, sort_keys=True, ensure_ascii=False,
                                     separators=(",", ":")).encode()).hexdigest()


def validate_video_payload(payload):
    """Check the official H3 text-to-video schema before reserving paid work."""
    duration = payload.get("duration")
    if (payload.get("model") != "MiniMax-H3"
            or type(duration) is not int or not 4 <= duration <= 15
            or payload.get("resolution") not in ("768P", "2K")
            or payload.get("ratio") not in ("21:9", "16:9", "4:3", "1:1", "3:4", "9:16")
            or "aspect_ratio" in payload):
        raise ProductionError("Invalid H3 text-to-video payload: use ratio, duration 4–15, and 768P/2K. No request sent.")


def reserve_video_authorization(job):
    """A private grant names exact payloads; even unknown submissions consume it."""
    if job["provider"] != "minimax":
        return
    validate_video_payload(job["payload"])
    try:
        grant = json.loads((PRIVATE / "video-authorization.json").read_text())
        names = grant["allowed_jobs"]
        limit = grant["max_jobs"]
        duration = job["payload"]["duration"]
        maximum = grant["max_duration_seconds"]
        identity = grant["id"]
        valid = (grant["project"] == PROJECT and bool(grant["user_instruction"])
                 and isinstance(names, dict) and type(limit) is int and limit > 0
                 and 0 < len(names) <= limit and job["name"] in names
                 and type(duration) is int and type(maximum) is int
                 and 0 < duration <= maximum
                 and names[job["name"]] == payload_digest(job["payload"])
                 and isinstance(identity, str)
                 and re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,79}", identity))
        if not valid:
            raise ValueError("Grant does not cover this exact video")
    except (OSError, ValueError, KeyError, TypeError) as exc:
        raise ProductionError("Video requires a recorded, explicit user authorization for this exact job and duration.") from exc
    receipt = PRIVATE / "video-reservations" / identity / (job["name"] + ".json")
    receipt.parent.mkdir(parents=True, exist_ok=True)
    try:
        descriptor = os.open(receipt, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    except FileExistsError as exc:
        raise ProductionError("Video authorization already consumed, including unknown/failed submissions. Reconcile; do not retry POST.") from exc
    with os.fdopen(descriptor, "w") as stream:
        json.dump({"project": PROJECT, "grant": identity, "name": job["name"],
                   "reference": job["reference"], "reserved_at": stamp(),
                   "payload_sha256": payload_digest(job["payload"])}, stream)
        stream.flush()
        os.fsync(stream.fileno())
    job["authorization_id"] = identity


def record(job, status):
    """Optional workspace ledger; the portable source also runs outside /root."""
    if not MEMORY_CLI.is_file() or not (ROOT.parent / ".agent-memory/projects/geng-watch/MEMORY.md").is_file():
        return
    query = "Read " + str(job_path(job["name"]))
    if job.get("task_id"):
        route = "/v2/query/video_generation/" if job["provider"] == "minimax" else "/fetch/"
        query += "; GET " + PROVIDERS[job["provider"]][0] + route + quote(job["task_id"], safe="")
    else:
        query += "; reconcile original submission; never repeat POST"
    result = subprocess.run([
        sys.executable, str(MEMORY_CLI), "--workspace-root", str(ROOT.parent),
        "append-job", PROJECT, "--job-id", job["reference"],
        "--platform", job["provider"], "--purpose", job["purpose"],
        "--cost-risk", "Paid generation; billing not verified; no automatic POST retry",
        "--status", status, "--status-query", query,
    ], capture_output=True, text=True)
    if result.returncode:
        raise ProductionError("Local checkpoint saved; workspace ledger failed. Reconcile before continuing.")


def request(provider, method, route, key, payload=None):
    """curl matches the successful QIN transport; key only travels on stdin."""
    with tempfile.TemporaryDirectory(prefix="geng-provider-") as directory:
        output = Path(directory) / "response.json"
        command = ["curl", "--disable", "--silent", "--show-error", "--proto", "=https",
                   "--max-time", "90", "--request", method, "--header", "@-",
                   "--output", str(output), "--write-out", "%{http_code}",
                   PROVIDERS[provider][0] + route]
        if payload is not None:
            body = Path(directory) / "request.json"
            write_json(body, payload)
            command += ["--data-binary", "@" + str(body)]
        response = subprocess.run(command, input="Authorization: Bearer " + key +
                                  "\nContent-Type: application/json\n", capture_output=True, text=True)
        if response.returncode or not response.stdout.isdigit() or not 200 <= int(response.stdout) < 300:
            diagnostic = {"provider": provider, "method": method,
                          "http_status": response.stdout if response.stdout.isdigit() else None,
                          "curl_exit": response.returncode, "checked_at": stamp()}
            try:
                body = json.loads(output.read_text())
                error = body.get("error") or body.get("base_resp") or {}
                if isinstance(error, dict):
                    for field in ("type", "code", "status_code", "message", "status_msg"):
                        if isinstance(error.get(field), (str, int)):
                            message = str(error[field]).replace(key, "[REDACTED]")
                            diagnostic[field] = re.sub(r"https?://\S+", "[URL REDACTED]", message)[:500]
            except (OSError, ValueError, AttributeError):
                pass
            write_json(PRIVATE / "diagnostics" / (uuid.uuid4().hex + ".json"), diagnostic)
            raise ProductionError("Provider transport/HTTP failure (HTTP " + str(diagnostic["http_status"]) +
                                  "). Private diagnostic saved. Reconcile the existing job; no POST retry was made.")
        try:
            data = json.loads(output.read_text())
        except (OSError, ValueError) as exc:
            raise ProductionError("Provider returned invalid JSON. Reconcile the existing job.") from exc
        if not isinstance(data, dict):
            raise ProductionError("Provider returned an invalid JSON object. Existing job retained.")
        base = data.get("base_resp", {})
        if not isinstance(base, dict) or data.get("error") or base.get("status_code", 0) not in (0, "0"):
            raise ProductionError("Provider rejected the request. Existing job retained; billing remains unverified.")
        return data


def submit(name, key=None):
    definition = definitions()[name]
    path = job_path(name)
    if path.exists():
        raise ProductionError("Job already exists. Use fetch; do not submit under a new name to retry.")
    require_tools()
    if key is None:
        key = credential(definition["provider"])
    job = {**definition, "project": PROJECT, "reference": "geng-media-" + uuid.uuid4().hex,
           "created_at": stamp(), "status": "unknown"}
    reserve_video_authorization(job)
    path.parent.mkdir(parents=True, exist_ok=True)
    try:
        # Exclusive creation also prevents two workers submitting the same job.
        descriptor = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(descriptor, "w", encoding="utf-8") as stream:
            json.dump(job, stream, ensure_ascii=False, indent=2)
            stream.flush()
            os.fsync(stream.fileno())
    except FileExistsError as exc:
        raise ProductionError("Job already exists. Use fetch; do not submit under a new name to retry.") from exc
    record(job, "unknown")
    route = "/v2/video_generation" if job["provider"] == "minimax" else "/submit/music"
    response = request(job["provider"], "POST", route, key, job["payload"])
    if job["provider"] == "minimax":
        task = response.get("task", {})
        if not isinstance(task, dict):
            task = {}
        task_id = response.get("task_id") or task.get("task_id") or task.get("id") or response.get("id")
    else:
        task_id = response.get("data")
    if isinstance(task_id, bool) or not isinstance(task_id, (str, int)) or not str(task_id).strip():
        raise ProductionError("No task ID returned. Reconcile original submission in the provider console.")
    job.update(task_id=str(task_id).strip(), status="submitted", submitted_at=stamp())
    write_json(path, job)
    record(job, "submitted")
    return job


def download(url, destination, kind):
    if not isinstance(url, str) or urlsplit(url).scheme != "https" or any(c in url for c in "\r\n"):
        raise ProductionError("No valid HTTPS media URL. Fetch this job again.")
    suffix = Path(urlsplit(url).path).suffix.lower()
    allowed = {".mp4", ".webm", ".mov"} if kind == "video" else {".mp3", ".m4a", ".wav", ".ogg", ".aac", ".flac", ".webm"}
    destination = destination.with_suffix(suffix if suffix in allowed else ".mp4" if kind == "video" else ".m4a")
    destination.parent.mkdir(parents=True, exist_ok=True)
    descriptor, filename = tempfile.mkstemp(dir=destination.parent, prefix=".download-", suffix=".part")
    os.close(descriptor)
    temporary = Path(filename)
    config = 'url = "' + url.replace("\\", "\\\\").replace('"', '\\"') + '"\n'
    try:
        response = subprocess.run([
            "curl", "--disable", "--silent", "--show-error", "--fail", "--location",
            "--proto", "=https", "--proto-redir", "=https", "--max-redirs", "5",
            "--max-time", "600", "--max-filesize", str(500 * 1024 * 1024),
            "--config", "-", "--output", str(temporary),
        ], input=config, capture_output=True, text=True)
        if response.returncode or not temporary.is_file() or not temporary.stat().st_size:
            raise ProductionError("Media download failed. Fetch the same job again.")
        probe = subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-show_format",
                                "-of", "json", str(temporary)], capture_output=True, text=True)
        try:
            metadata = json.loads(probe.stdout)
            duration = float(metadata["format"]["duration"])
        except (ValueError, KeyError, TypeError) as exc:
            raise ProductionError("Downloaded media is not decodable.") from exc
        streams = metadata.get("streams")
        if probe.returncode or not math.isfinite(duration) or duration <= 0 or not isinstance(streams, list) or not any(
            isinstance(stream, dict) and stream.get("codec_type") == kind for stream in streams
        ):
            raise ProductionError("Downloaded media has no expected audio/video stream.")
        decoded = subprocess.run([
            "ffmpeg", "-nostdin", "-v", "error", "-xerror", "-threads", "2", "-i", str(temporary),
            "-map", "0:v:0" if kind == "video" else "0:a:0", "-f", "null", "-",
        ], capture_output=True, timeout=600)
        if decoded.returncode:
            raise ProductionError("Downloaded media failed full decode. Fetch the same job again.")
        os.replace(temporary, destination)
        return {"path": str(destination.relative_to(ROOT)), "sha256": digest(destination),
                "bytes": destination.stat().st_size, "duration": duration}
    finally:
        temporary.unlink(missing_ok=True)


def valid_file(item):
    if not isinstance(item, dict) or not isinstance(item.get("path"), str):
        return False
    path = (ROOT / item["path"]).resolve()
    return path.is_relative_to(PRIVATE.resolve()) and path.is_file() and digest(path) == item.get("sha256")


def fetch(name, key=None, wait=False, timeout=900):
    path = job_path(name)
    job = json.loads(path.read_text())
    if not isinstance(job, dict) or job.get("project") != PROJECT or job.get("name") != name or job.get("provider") not in PROVIDERS:
        raise ProductionError("Job identity does not belong to this project.")
    if job["status"] == "succeeded" and job.get("files") and all(
        valid_file(item) for item in job["files"]
    ):
        record(job, "succeeded")
        return job
    if not job.get("task_id"):
        raise ProductionError("Submission result is unknown. Reconcile original POST; fetch cannot create a replacement.")
    require_tools()
    if key is None:
        key = credential(job["provider"])
    deadline = time.monotonic() + timeout
    provider = job["provider"]
    route = ("/v2/query/video_generation/" if provider == "minimax" else "/fetch/") + quote(job["task_id"], safe="")
    while True:
        response = request(provider, "GET", route, key)
        task = response.get("task", response) if provider == "minimax" else response.get("data")
        if not isinstance(task, dict) or not isinstance(task.get("status"), str):
            raise ProductionError("Provider query returned no task status.")
        status = task["status"].strip().lower()
        job.update(provider_status=status, checked_at=stamp())
        if status in {"fail", "failed", "failure", "error", "cancelled", "canceled"}:
            job["status"] = "cancelled" if status in {"cancelled", "canceled"} else "failed"
            write_json(path, job)
            record(job, job["status"])
            raise ProductionError("Provider task failed. No new task submitted; billing not verified.")
        job["status"] = {
            "queued": "queued", "pending": "queued", "submitted": "queued",
            "running": "running", "processing": "running", "in_progress": "running",
            "succeeded": "downloading", "success": "downloading",
        }.get(status, "unknown")
        write_json(path, job)
        if status in {"succeeded", "success"}:
            # Generation is terminal even if its CDN or a local decode fails.
            # The private job tracks download progress separately from the ledger.
            record(job, "succeeded")
            if provider == "minimax":
                content = task.get("content")
                urls = [content.get("url") if isinstance(content, dict) else None]
                kind = "video"
            else:
                details = task.get("data")
                clips = details.get("clips") if isinstance(details, dict) else None
                if not isinstance(clips, list) or not clips or any(not isinstance(c, dict) for c in clips):
                    raise ProductionError("Successful music task has no clips. Fetch the same task again.")
                urls = [clip.get("audio_url") for clip in clips]
                kind = "audio"
            previous = job.get("files", [])
            files = []
            for index, url in enumerate(urls):
                item = previous[index] if index < len(previous) else None
                files.append(item if valid_file(item) else download(
                    url, PRIVATE / "sources" / name / ("clip_%02d" % (index + 1)), kind))
                job["files"] = files
                write_json(path, job)
            job.update(files=files, status="succeeded", downloaded_at=stamp())
            write_json(path, job)
            write_json(PRIVATE / "sources" / name / "provenance.json", job)
            record(job, "succeeded")
            return job
        record(job, job["status"])
        print(json.dumps({"name": name, "status": status}), flush=True)
        if not wait or time.monotonic() + 10 > deadline:
            return job
        time.sleep(10)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check", help="Report configuration availability without revealing values")
    commands.add_parser("plan", help="Show prepared jobs without making requests")
    create = commands.add_parser("submit", help="Submit one named job once")
    create.add_argument("name")
    create.add_argument("--dry-run", action="store_true")
    poll = commands.add_parser("fetch", help="Query the existing task and download all outputs")
    poll.add_argument("name")
    poll.add_argument("--wait", action="store_true")
    poll.add_argument("--timeout", type=int, default=900)
    args = parser.parse_args()
    try:
        if args.command == "check":
            result = {"project": PROJECT, "credentials": {env: bool(os.environ.get(env, "").strip()) for _, env in PROVIDERS.values()},
                      "tools": {tool: bool(shutil.which(tool)) for tool in ("curl", "ffprobe", "ffmpeg")}}
        elif args.command == "plan":
            result = list(definitions().values())
        elif args.command == "submit":
            definition = definitions()[args.name]
            if args.dry_run:
                result = definition
            else:
                result = submit(args.name)
        else:
            if args.timeout < 10:
                raise ProductionError("Polling timeout must be at least 10 seconds.")
            result = fetch(args.name, wait=args.wait, timeout=args.timeout)
        print(json.dumps(result, ensure_ascii=False, indent=2))
    except subprocess.TimeoutExpired:
        parser.exit(1, "Media production: media decode timed out; existing task retained.\n")
    except (ProductionError, OSError, ValueError, KeyError) as exc:
        # Transport errors contain no response bodies, credentials or media URLs.
        parser.exit(1, "Media production: " + str(exc) + "\n")


if __name__ == "__main__":
    main()
