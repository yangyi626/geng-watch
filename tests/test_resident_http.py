"""Exercise HTTP envelopes against a running server with an isolated world."""

from http.server import ThreadingHTTPServer
from urllib import request, error
from pathlib import Path
import json, tempfile, threading, unittest
from server.residents.http_server import ResidentHTTP
from server.residents.service import World
from tests.test_resident_service import FakeGateway, game, report


class ResidentHTTPTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.w = World(self.tmp.name, FakeGateway())
        self.w._schedule_diary = lambda *a: None
        self.w._schedule_final_fragment = lambda *a: None
        self.w._schedule_reflection = lambda *a: None
        self.s = ResidentHTTP(("127.0.0.1", 0), self.w)
        self.thread = threading.Thread(target=self.s.serve_forever, daemon=True)
        self.thread.start()
        self.url = "http://127.0.0.1:" + str(self.s.server_port)

    def tearDown(self):
        self.s.shutdown()
        self.s.server_close()
        self.thread.join()
        self.w.pool.shutdown(wait=True)
        self.w.fast_pool.shutdown(wait=True)
        self.tmp.cleanup()

    def post(self, path, body):
        req = request.Request(
            self.url + path,
            data=json.dumps(body).encode(),
            headers={"Content-Type": "application/json"},
        )
        with request.urlopen(req, timeout=3) as r:
            return json.load(r)

    def test_sync_interact_refresh_and_import_over_http(self):
        state = self.post(
            "/sync",
            {"run_id": "http_run_1234", "game": game(7, [report(6, rescue=True)])},
        )
        reply = self.post(
            "/interact",
            {
                "run_id": state["run_id"],
                "event_id": "one",
                "state_rev": state["state_rev"],
                "resident_id": "qiu",
            },
        )
        self.assertEqual(reply["mode"], "live")
        self.assertEqual(reply["resident_id"], "qiu")
        self.assertGreater(reply["rev"], state["state_rev"])
        state = self.post("/state", {"run_id": state["run_id"]})
        self.assertEqual(state["people"]["qiu"]["last_line"], reply["speech"])
        state = self.post("/sync", {"run_id": state["run_id"], "game": game()})
        self.assertEqual(state["history"], [])
        with self.assertRaises(error.HTTPError) as caught:
            self.post(
                "/interact",
                {
                    "run_id": state["run_id"],
                    "event_id": "late",
                    "state_rev": -1,
                    "resident_id": "qiu",
                },
            )
        self.assertEqual(caught.exception.code, 409)

    def test_health_reports_models_and_no_credentials(self):
        with request.urlopen(self.url + "/health") as r:
            data = json.load(r)
        self.assertEqual(data["fast_model"], "test-fast")
        self.assertNotIn("key", data)

    def test_unknown_street_does_not_advance_state(self):
        state = self.post("/sync", {"run_id": "http_run_1234", "game": game()})
        with self.assertRaises(error.HTTPError):
            self.post("/visit", {"run_id": state["run_id"], "street": "unknown"})
        self.assertEqual(
            self.post("/state", {"run_id": state["run_id"]})["state_rev"],
            state["state_rev"],
        )

    def test_biography_does_not_accept_short_placeholder_as_live(self):
        state = self.post("/sync", {"run_id": "http_run_1234", "game": game()})
        result = self.post(
            "/biography", {"run_id": state["run_id"], "resident_id": "chen"}
        )
        self.assertEqual(result["mode"], "offline")


if __name__ == "__main__":
    unittest.main()
