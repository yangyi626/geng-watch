import copy
import json
import tempfile
import threading
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from dataclasses import replace
from pathlib import Path
from urllib import request, error

from server.play_api.limits import Limits, Quotas, Rejected
from server.play_api.http_server import PlayServer, ResidentGateway
from tests.test_resident_service import game, report


TEXT = {"model": "MiniMax-M3.1-Flash", "messages": [{"role": "user", "content": "你好"}], "max_tokens": 100}
DECISION = {"model": "intern-decision-4b", "state": "无紧急事件", "questions": {
    "urgent": {"type": "noul", "instructions": "是否紧急？", "criteria": {"true": "有紧急事件", "false": "没有紧急事件"}}}}


class LocalProvider:
    text_model = TEXT["model"]
    decision_model = DECISION["model"]
    text_key = decision_key = "local-fixture"

    def __init__(self):
        self.calls = []
        self.barrier = None
        self.fail = False

    def send(self, kind, payload, timeout):
        self.calls.append((kind, payload))
        if self.barrier:
            self.barrier.wait(timeout=5)
        if self.fail:
            raise Rejected(502, "provider_unavailable")
        if kind == "text":
            return {"choices": [{"message": {"content": json.dumps({"speech": "先坐一会儿。", "demeanor": "working_calm", "action": "none"}, ensure_ascii=False)}}], "usage": {"prompt_tokens": 12, "completion_tokens": 10}}
        answers = {}
        for name, q in payload["questions"].items():
            typ = q["type"]
            if typ == "noul":
                answers[name] = {"type": typ, "noul": .1}
            else:
                keys = list(q["criteria"]) if typ == "choice" else [str(n) for n in range(len(q["criteria"]))]
                probs = {k: 1.0 if i == 0 else 0.0 for i, k in enumerate(keys)}
                answers[name] = {"type": typ, "probabilities": probs, "confidence": 1.0}
                answers[name]["choice" if typ == "choice" else "score"] = keys[0] if typ == "choice" else 0
        return {"answers": answers, "usage": {"input_tokens": 14, "output_tokens": 3}, "model": self.decision_model}


class PlayAPITest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.provider = LocalProvider()
        self.server = PlayServer(("127.0.0.1", 0), self.tmp.name, self.provider)
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        self.base = f"http://127.0.0.1:{self.server.server_port}"

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()
        self.tmp.cleanup()

    def post(self, path, body, sid=""):
        headers = {"Content-Type": "application/json"}
        if sid:
            headers["X-Geng-Play-Session"] = sid
        req = request.Request(self.base + path, data=json.dumps(body, ensure_ascii=False).encode(), headers=headers)
        try:
            with request.urlopen(req, timeout=8) as response:
                return response.status, json.load(response), response.headers
        except error.HTTPError as e:
            return e.code, json.load(e), e.headers

    def join(self):
        status, result, _ = self.post("/session", {})
        self.assertEqual(status, 200)
        return result["session_id"]

    def test_omitted_output_limit_is_enforced_at_the_provider(self):
        payload = {k: v for k, v in TEXT.items() if k != "max_tokens"}
        status, _, _ = self.post("/v1/chat/completions", payload, self.join())
        self.assertEqual(status, 200)
        self.assertEqual(self.provider.calls[-1][1]["max_tokens"], 500)

    def test_keyless_raw_routes_and_ten_same_network_players(self):
        ids = [self.join() for _ in range(10)]
        self.assertEqual(len(set(ids)), 10)
        self.assertEqual(self.post("/session", {})[0], 429)
        # All ten clients are on the same NAT. No provider/API key header.
        self.provider.barrier = threading.Barrier(10)
        for endpoint, payload in [("/v1/chat/completions", TEXT), ("/v1/systemone", DECISION)]:
            with ThreadPoolExecutor(max_workers=10) as pool:
                results = list(pool.map(lambda sid: self.post(endpoint, payload, sid), ids))
            self.assertEqual([r[0] for r in results], [200] * 10)
        self.provider.barrier = None
        status, response, headers = self.post("/v1/systemone", DECISION)
        self.assertEqual(status, 200)
        self.assertIn("X-Geng-Play-Session", headers)
        self.assertNotIn("local-fixture", json.dumps(response))

    def test_rejects_unknown_models_streaming_images_and_excess_questions(self):
        sid = self.join()
        cases = [
            ("/v1/chat/completions", dict(TEXT, model="arbitrary-model"), 400),
            ("/v1/chat/completions", dict(TEXT, stream=True), 422),
            ("/v1/chat/completions", dict(TEXT, max_tokens=99999), 400),
            ("/v1/chat/completions", dict(TEXT, messages=[{"role": "user", "content": [{"type": "image_url"}]}]), 400),
            ("/v1/systemone", dict(DECISION, stream=False), 422),
            ("/v1/systemone", dict(DECISION, questions={}), 400),
            ("/v1/systemone", dict(DECISION, state="x" * 8000), 413),
            ("/v1/systemone", dict(DECISION, questions={str(n): DECISION["questions"]["urgent"] for n in range(17)}), 400),
            ("/v1/embeddings", TEXT, 404),
        ]
        for endpoint, body, status in cases:
            with self.subTest(endpoint=endpoint, body=list(body)):
                self.assertEqual(self.post(endpoint, body, sid)[0], status)
        self.assertEqual(self.provider.calls, [])

    def test_all_three_decision_types_and_resident_use_the_actual_gateway(self):
        sid = self.join()
        payload = copy.deepcopy(DECISION)
        payload["questions"].update({
            "mood": {"type": "choice", "instructions": "心情？", "criteria": {"calm": "平静", "anxious": "焦虑"}},
            "severity": {"type": "score", "instructions": "程度？", "criteria": ["低", "中", "高"]}})
        self.assertEqual(self.post("/v1/systemone", payload, sid)[0], 200)
        gateway = ResidentGateway(self.server, sid)
        prose, meta = gateway.complete([{"role": "system", "content": "只返回居民JSON"}, {"role": "user", "content": '{"resident":"granny"}'}])
        self.assertEqual(json.loads(prose)["action"], "none")
        self.assertEqual(meta["decision_mode"], "live")
        self.assertEqual([kind for kind, _ in self.provider.calls[-2:]], ["decision", "text"])

    def test_game_worlds_do_not_cross_anonymous_players(self):
        a, b = self.join(), self.join()
        w = self.server.world(a)
        w._schedule_diary = w._schedule_reflection = w._schedule_final_fragment = lambda *args: None
        run = "owned_run_1234"
        self.assertEqual(self.post("/residents/sync", {"run_id": run, "game": game(2, [report(1)])}, a)[0], 200)
        self.assertEqual(self.post("/residents/state", {"run_id": run}, a)[0], 200)
        self.assertEqual(self.post("/residents/state", {"run_id": run}, b)[0], 403)
        self.assertEqual(self.post("/residents/sync", {"run_id": run, "game": game()}, b)[0], 403)

    def test_provider_failure_is_not_retried_and_keeps_spend_reservation(self):
        sid = self.join()
        self.provider.fail = True
        self.assertEqual(self.post("/v1/chat/completions", TEXT, sid)[0], 502)
        self.assertEqual(len(self.provider.calls), 1)
        row = self.server.limits.db.execute("SELECT calls,input,output FROM usage WHERE scope=? AND kind='text'", (sid,)).fetchone()
        self.assertEqual(row[0], 1)
        self.assertGreater(row[1], 12)
        self.assertEqual(row[2], 100)

    def test_background_provider_failure_is_not_a_quota_wait_retry(self):
        sid = self.join()
        self.provider.fail = True
        with self.assertRaises(Rejected):
            self.server.execute(sid, "text", TEXT, background=True)
        self.assertEqual(len(self.provider.calls), 1)


class LimitTest(unittest.TestCase):
    def test_background_work_keeps_foreground_slots_available(self):
        with tempfile.TemporaryDirectory() as root:
            limits = Limits(Path(root) / "limits.db", replace(Quotas(), parallel=1, background_parallel=1, per_player_parallel=1))
            sid = limits.session("test", fresh=True)
            with limits.call(sid, "text", 10, 1, background=True):
                with limits.call(sid, "text", 10, 1):
                    self.assertEqual(limits.active[("text", "global")], 2)
                with self.assertRaises(Rejected):
                    with limits.call(sid, "text", 10, 1, background=True):
                        pass
            limits.close()

    def test_release_frees_seat_without_restoring_budget(self):
        with tempfile.TemporaryDirectory() as root:
            limits = Limits(Path(root) / "limits.db", replace(Quotas(), seats=1, text_daily=1))
            sid = limits.session("test", fresh=True)
            with limits.call(sid, "text", 10, 1):
                pass
            limits.leave(sid)
            self.assertFalse(limits._live(sid, limits.clock()))
            self.assertEqual(limits.session("test", sid), sid)
            with self.assertRaises(Rejected):
                with limits.call(sid, "text", 10, 1):
                    pass
            limits.close()

    def test_restart_preserves_daily_budgets_and_active_seats(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "limits.db"
            q = replace(Quotas(), seats=1, text_daily=1)
            limits = Limits(path, q)
            sid = limits.session("127.0.0.1", fresh=True)
            with limits.call(sid, "text", 100, 10):
                pass
            limits.close()
            limits = Limits(path, q)
            self.assertEqual(limits.session("127.0.0.1", sid), sid)
            with self.assertRaises(Rejected) as e:
                limits.session("another-ip", fresh=True)
            self.assertEqual(e.exception.code, "all_play_seats_busy")
            with self.assertRaises(Rejected) as e:
                with limits.call(sid, "text", 100, 10):
                    pass
            self.assertEqual(e.exception.code, "model_daily_budget")
            limits.close()

    def test_model_minutes_concurrency_and_day_reset_are_independent(self):
        with tempfile.TemporaryDirectory() as root:
            now = [time.time()]
            limits = Limits(Path(root) / "limits.db", replace(Quotas(), text_rpm=1, per_player_parallel=1), lambda: now[0])
            sid = limits.session("test", fresh=True)
            with limits.call(sid, "text", 100, 20):
                with self.assertRaises(Rejected) as e:
                    with limits.call(sid, "text", 1, 1):
                        pass
                self.assertEqual(e.exception.code, "model_concurrency_limit")
                with limits.call(sid, "decision", 10):
                    pass
            with self.assertRaises(Rejected) as e:
                with limits.call(sid, "text", 10, 1):
                    pass
            self.assertEqual(e.exception.code, "model_minute_limit")
            now[0] += 61
            with limits.call(sid, "text", 10, 1) as actual:
                actual.update(input=5, output=1)
            limits.close()


if __name__ == "__main__":
    unittest.main()
