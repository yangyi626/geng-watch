"""Offline regression checks for paid-task identity and media recovery."""
import contextlib
import importlib.util
import io
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch


REPO = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("produce_media", REPO / "scripts/produce_media.py")
media = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(media)
RECORD = media.record


class MediaProductionTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name) / "geng-watch"
        self.root.mkdir()
        self.private = self.root / ".local/media"
        self.plan = self.root / "production.json"
        self.plan.write_bytes((REPO / "data/media/production.json").read_bytes())
        for name, value in {"ROOT": self.root, "PRIVATE": self.private, "PLAN": self.plan}.items():
            current = patch.object(media, name, value)
            current.start()
            self.addCleanup(current.stop)
        self.record = patch.object(media, "record").start()
        self.tools = patch.object(media, "require_tools").start()
        self.credential = patch.object(media, "credential", side_effect=AssertionError("Unexpected credential prompt")).start()
        self.addCleanup(patch.stopall)
        self.authorize()

    def authorize(self, identity="fixture-two-videos"):
        grant = {"id": identity, "project": "geng-watch", "max_jobs": 2,
                 "max_duration_seconds": 15, "user_instruction": "Fixture: two videos <=15s",
                 "allowed_jobs": {name: media.payload_digest(media.definitions()[name]["payload"])
                                  for name in ("dawn-quiet-v1", "dawn-breach-v1")}}
        media.write_json(self.private / "video-authorization.json", grant)
        return grant

    def job(self, name="dawn-quiet-v1", **changes):
        value = {**media.definitions()[name], "project": "geng-watch",
                 "reference": "geng-media-test-reference", "status": "submitted", "task_id": "task/123"}
        value.update(changes)
        media.write_json(media.job_path(name), value)
        return value

    def fake_download(self, url, destination, kind):
        destination = destination.with_suffix(".mp4" if kind == "video" else ".mp3")
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(url.encode())
        return {"path": str(destination.relative_to(self.root)), "sha256": media.digest(destination),
                "bytes": destination.stat().st_size, "duration": 12}

    def test_timeout_reserves_original_identity_and_blocks_second_post(self):
        with patch.object(media, "request", side_effect=media.ProductionError("Transport failed")) as request:
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1", "fixture-token")
            original = json.loads(media.job_path("dawn-quiet-v1").read_text())
            self.assertEqual(original["status"], "unknown")
            self.assertNotIn("task_id", original)
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1")
            self.assertEqual(request.call_count, 1)
            self.assertEqual(original, json.loads(media.job_path("dawn-quiet-v1").read_text()))
        self.credential.assert_not_called()

    def test_successful_submit_cannot_be_repeated(self):
        with patch.object(media, "request", return_value={"task": {"id": 123}}) as request:
            job = media.submit("dawn-quiet-v1", "fixture-token")
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1", "fixture-token")
        self.assertEqual(job["task_id"], "123")
        self.assertEqual(request.call_count, 1)
        self.assertEqual([call.args[1] for call in self.record.call_args_list], ["unknown", "submitted"])
        self.assertEqual(len({call.args[0]["reference"] for call in self.record.call_args_list}), 1)

    def test_missing_task_id_remains_unknown(self):
        for index, response in enumerate(({"task": None}, {"task_id": True}, {"data": {"task_id": "wrong-shape"}})):
            with self.subTest(response=response):
                self.authorize("fixture-" + str(index))
                media.job_path("dawn-quiet-v1").unlink(missing_ok=True)
                with patch.object(media, "request", return_value=response):
                    with self.assertRaises(media.ProductionError):
                        media.submit("dawn-quiet-v1", "fixture-token")
                self.assertEqual(json.loads(media.job_path("dawn-quiet-v1").read_text())["status"], "unknown")

    def test_video_without_authorization_cannot_post_but_music_can(self):
        (self.private / "video-authorization.json").unlink()
        with patch.object(media, "request", return_value={"data": "music-123"}) as request:
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1", "fixture-token")
            request.assert_not_called()
            media.submit("dawn-theme-v1", "fixture-token")
            self.assertEqual(request.call_count, 1)

    def test_video_grant_blocks_extra_and_changed_payloads(self):
        with patch.object(media, "request") as request:
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-defended-v1", "fixture-token")
            plan = json.loads(self.plan.read_text())
            plan["jobs"][1]["payload"]["resolution"] = "2K"
            media.write_json(self.plan, plan)
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1", "fixture-token")
            request.assert_not_called()

    def test_consumed_grant_survives_missing_job_and_unknown_submission(self):
        with patch.object(media, "request", side_effect=media.ProductionError("Timeout")) as request:
            for name in ("dawn-quiet-v1", "dawn-breach-v1"):
                with self.assertRaises(media.ProductionError):
                    media.submit(name, "fixture-token")
                media.job_path(name).unlink()
                with self.assertRaises(media.ProductionError):
                    media.submit(name, "fixture-token")
            self.assertEqual(request.call_count, 2)

    def test_video_grant_checks_count_and_duration_even_with_matching_digest(self):
        grant = self.authorize()
        grant["max_jobs"] = 1
        media.write_json(self.private / "video-authorization.json", grant)
        with patch.object(media, "request") as request:
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1", "fixture-token")
            grant = self.authorize()
            grant["max_duration_seconds"] = 11
            media.write_json(self.private / "video-authorization.json", grant)
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1", "fixture-token")
            request.assert_not_called()

    def test_missing_tools_fail_before_credentials_reservation_or_post(self):
        self.tools.side_effect = media.ProductionError("ffmpeg unavailable")
        with patch.object(media, "request") as request:
            with self.assertRaises(media.ProductionError):
                media.submit("dawn-quiet-v1")
            request.assert_not_called()
        self.credential.assert_not_called()
        self.assertFalse(media.job_path("dawn-quiet-v1").exists())

    def test_fetch_unknown_or_foreign_job_never_posts_or_prompts(self):
        for changes in ({"task_id": None}, {"project": "qin-exe"}):
            with self.subTest(changes=changes), patch.object(media, "request") as request:
                self.job(**changes)
                with self.assertRaises(media.ProductionError):
                    media.fetch("dawn-quiet-v1")
                request.assert_not_called()
        self.credential.assert_not_called()

    def test_minimax_fetch_uses_successful_query_path(self):
        original = self.job()
        with patch.object(media, "request", return_value={"task": {
            "status": "succeeded", "content": {"url": "https://fixture.invalid/film.mp4"}}}) as request:
            with patch.object(media, "download", side_effect=self.fake_download) as download:
                result = media.fetch("dawn-quiet-v1", "fixture-token")
        request.assert_called_once_with("minimax", "GET", "/v2/query/video_generation/task%2F123", "fixture-token")
        self.assertEqual(download.call_args.args[2], "video")
        self.assertEqual(result["reference"], original["reference"])
        self.assertEqual(result["status"], "succeeded")
        provenance = (self.private / "sources/dawn-quiet-v1/provenance.json").read_text()
        self.assertNotIn("fixture.invalid", provenance)
        self.assertNotIn("fixture-token", provenance)

    def test_suno_fetch_downloads_all_candidates_and_recovers_partial_download(self):
        self.job("dawn-theme-v1")
        urls = ["https://fixture.invalid/first.mp3", "https://fixture.invalid/second.mp3"]
        response = {"data": {"status": "SUCCESS", "data": {"clips": [{"audio_url": url} for url in urls]}}}
        attempts = []

        def interrupted_download(url, destination, kind):
            attempts.append(url)
            if url == urls[1]:
                raise media.ProductionError("CDN connection lost")
            return self.fake_download(url, destination, kind)

        with patch.object(media, "request", return_value=response) as request:
            with patch.object(media, "download", side_effect=interrupted_download):
                with self.assertRaises(media.ProductionError):
                    media.fetch("dawn-theme-v1", "fixture-token")
            self.assertEqual(len(json.loads(media.job_path("dawn-theme-v1").read_text())["files"]), 1)
            self.assertEqual(self.record.call_args.args[1], "succeeded")
            with patch.object(media, "download", side_effect=self.fake_download) as download:
                result = media.fetch("dawn-theme-v1", "fixture-token")
            self.assertEqual(download.call_count, 1)
            self.assertEqual(download.call_args.args[0], urls[1])
        self.assertEqual(attempts, urls)
        self.assertEqual(len(result["files"]), 2)
        self.assertTrue(all(call.args[1:3] == ("GET", "/fetch/task%2F123") for call in request.call_args_list))

    def test_verified_local_result_needs_no_credential_or_network(self):
        item = self.fake_download("local fixture", self.private / "sources/dawn-quiet-v1/clip_01", "video")
        self.job(status="succeeded", files=[item])
        with patch.object(media, "request") as request:
            result = media.fetch("dawn-quiet-v1")
            request.assert_not_called()
        self.assertEqual(result["status"], "succeeded")
        self.credential.assert_not_called()

    def test_provider_failure_never_creates_replacement(self):
        self.job()
        with patch.object(media, "request", return_value={"task": {"status": "failed"}}) as request:
            with self.assertRaises(media.ProductionError):
                media.fetch("dawn-quiet-v1", "fixture-token")
        self.assertEqual(json.loads(media.job_path("dawn-quiet-v1").read_text())["status"], "failed")
        self.assertTrue(all(call.args[1] == "GET" for call in request.call_args_list))

    def test_unknown_provider_status_is_preserved_as_unknown(self):
        self.job()
        with patch.object(media, "request", return_value={"task": {"status": "unexpected-state"}}):
            with contextlib.redirect_stdout(io.StringIO()):
                result = media.fetch("dawn-quiet-v1", "fixture-token")
        self.assertEqual(result["status"], "unknown")
        self.assertEqual(result["provider_status"], "unexpected-state")
        self.assertEqual(self.record.call_args.args[1], "unknown")

    def test_all_dry_runs_have_no_side_effects(self):
        (self.private / "video-authorization.json").unlink()
        self.private.rmdir()
        with patch.object(media, "request") as request:
            for name in media.definitions():
                with patch.object(sys, "argv", ["produce_media.py", "submit", name, "--dry-run"]):
                    with contextlib.redirect_stdout(io.StringIO()) as output:
                        media.main()
                    self.assertEqual(json.loads(output.getvalue())["name"], name)
            request.assert_not_called()
        self.assertFalse(self.private.exists())
        self.credential.assert_not_called()

    def test_transport_keeps_credentials_out_of_argv_and_rejects_bad_responses(self):
        for body in ({"task_id": "123"}, [], {"base_resp": None}, {"base_resp": {"status_code": 1004}}):
            def transport(command, **kwargs):
                self.assertNotIn("fixture-token", " ".join(command))
                self.assertIn("Authorization: Bearer fixture-token", kwargs["input"])
                self.assertNotIn("--retry", command)
                Path(command[command.index("--output") + 1]).write_text(json.dumps(body))
                return subprocess.CompletedProcess(command, 0, "200", "")
            with self.subTest(body=body), patch.object(media.subprocess, "run", side_effect=transport):
                if isinstance(body, dict) and "task_id" in body:
                    self.assertEqual(media.request("minimax", "POST", "/v2/video_generation", "fixture-token", {})["task_id"], "123")
                else:
                    with self.assertRaises(media.ProductionError):
                        media.request("minimax", "POST", "/v2/video_generation", "fixture-token", {})

    def test_invalid_video_schema_is_blocked_before_authorization_or_post(self):
        for field, value in (("ratio", None), ("ratio", "adaptive"), ("duration", 16), ("duration", True)):
            with self.subTest(field=field, value=value):
                plan = json.loads(self.plan.read_text())
                payload = next(j["payload"] for j in plan["jobs"] if j["name"] == "dawn-quiet-v1")
                payload[field] = value
                media.write_json(self.plan, plan)
                self.authorize()
                with patch.object(media, "request") as request:
                    with self.assertRaises(media.ProductionError):
                        media.submit("dawn-quiet-v1", "fixture-token")
                    request.assert_not_called()
                self.assertFalse((self.private / "video-reservations").exists())
        for definition in media.definitions().values():
            if definition["provider"] == "minimax":
                payload = dict(definition["payload"], ratio="16:9")
                payload["duration"] = 12
                media.validate_video_payload(payload)
                payload["aspect_ratio"] = payload.pop("ratio")
                with self.assertRaises(media.ProductionError):
                    media.validate_video_payload(payload)

    def test_http_rejection_is_diagnosed_without_retry_or_sensitive_urls(self):
        def transport(command, **kwargs):
            body = {"error": {"type": "bad_request_error", "code": "2013",
                              "message": "invalid ratio fixture-token https://example.test/?signature=private"}}
            Path(command[command.index("--output") + 1]).write_text(json.dumps(body))
            return subprocess.CompletedProcess(command, 0, "400", "")
        with patch.object(media.subprocess, "run", side_effect=transport) as run:
            with self.assertRaisesRegex(media.ProductionError, "HTTP 400"):
                media.request("minimax", "POST", "/v2/video_generation", "fixture-token", {})
            self.assertEqual(run.call_count, 1)
        diagnostic = json.loads(next((self.private / "diagnostics").glob("*.json")).read_text())
        self.assertEqual(diagnostic["http_status"], "400")
        self.assertEqual(diagnostic["code"], "2013")
        self.assertNotIn("fixture-token", json.dumps(diagnostic))
        self.assertNotIn("signature", json.dumps(diagnostic))

    def test_ledger_uses_geng_identity_and_stable_reference(self):
        cli = self.root.parent / "memory_ctl.py"
        cli.touch()
        memory = self.root.parent / ".agent-memory/projects/geng-watch/MEMORY.md"
        memory.parent.mkdir(parents=True)
        memory.touch()
        job = self.job()
        with patch.object(media, "MEMORY_CLI", cli), patch.object(media.subprocess, "run") as run:
            run.return_value = subprocess.CompletedProcess([], 0)
            for state in ("unknown", "submitted", "succeeded"):
                RECORD(job, state)
        for call in run.call_args_list:
            command = call.args[0]
            self.assertEqual(command[command.index("append-job") + 1], "geng-watch")
            self.assertEqual(command[command.index("--job-id") + 1], job["reference"])
            self.assertNotIn("qin-exe", " ".join(command))

    def test_decode_failure_preserves_previous_source_and_removes_partial_file(self):
        destination = self.private / "sources/check/clip.mp4"
        destination.parent.mkdir(parents=True)
        destination.write_bytes(b"previous source")

        def transport(command, **kwargs):
            if command[0] == "curl":
                Path(command[command.index("--output") + 1]).write_bytes(b"broken media")
                return subprocess.CompletedProcess(command, 0)
            if command[0] == "ffprobe":
                return subprocess.CompletedProcess(command, 0, json.dumps({
                    "format": {"duration": "12"}, "streams": [{"codec_type": "video"}]}))
            return subprocess.CompletedProcess(command, 1)

        with patch.object(media.subprocess, "run", side_effect=transport):
            with self.assertRaisesRegex(media.ProductionError, "full decode"):
                media.download("https://fixture.invalid/clip.mp4", destination, "video")
        self.assertEqual(destination.read_bytes(), b"previous source")
        self.assertEqual(list(destination.parent.iterdir()), [destination])

    @unittest.skipUnless(shutil.which("ffmpeg") and shutil.which("ffprobe"), "Media tools unavailable")
    def test_download_validates_real_audio_and_video_without_network(self):
        original_run = subprocess.run
        for kind, extension, source in (("audio", ".wav", "sine=frequency=330:duration=0.1"),
                                        ("video", ".mp4", "color=c=black:s=64x64:d=0.1")):
            fixture = self.root / ("fixture" + extension)
            original_run(["ffmpeg", "-nostdin", "-v", "error", "-f", "lavfi", "-i", source,
                          str(fixture)], check=True, capture_output=True)

            def transport(command, **kwargs):
                if command[0] == "curl":
                    shutil.copyfile(fixture, command[command.index("--output") + 1])
                    return subprocess.CompletedProcess(command, 0, "", "")
                return original_run(command, **kwargs)

            with self.subTest(kind=kind), patch.object(media.subprocess, "run", side_effect=transport):
                result = media.download("https://fixture.invalid/asset" + extension,
                                        self.private / "sources/check" / kind, kind)
            self.assertGreater(result["duration"], 0)
            self.assertTrue(media.valid_file(result))
            self.assertFalse(list((self.private / "sources/check").glob("*.part")))


if __name__ == "__main__":
    unittest.main()
