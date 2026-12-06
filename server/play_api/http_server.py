"""python -m server.play_api.http_server --host 127.0.0.1 --port 8787.

Only fixed text/decision providers and existing resident actions are exposed.
The listener must remain on loopback behind Cloudflare Tunnel.
"""

from concurrent.futures import ThreadPoolExecutor
from contextlib import ExitStack, contextmanager
from http.cookies import SimpleCookie
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import BoundedSemaphore, RLock, current_thread
from urllib import request, error
import argparse
import json
import math
import os
import time

from .limits import Limits, Rejected
from server.residents.service import World, Invalid, REPLY_SCHEMA, parse_model


def encoded(value):
    return json.dumps(value, ensure_ascii=False, allow_nan=False, separators=(",", ":")).encode()


def validate(payload, kind, text_model, decision_model):
    if not isinstance(payload, dict):
        raise Rejected(400, "expected_object", 0)
    expected = text_model if kind == "text" else decision_model
    if payload.get("model") != expected:
        raise Rejected(400, "model_not_allowed", 0)
    if kind == "decision":
        if "stream" in payload:
            raise Rejected(422, "decision_stream_not_supported", 0)
        if set(payload) - {"model", "state", "questions"} or "state" not in payload:
            raise Rejected(400, "invalid_decision_fields", 0)
        if not isinstance(payload["state"], (str, dict, list)):
            raise Rejected(400, "invalid_decision_state", 0)
        questions = payload.get("questions")
        if not isinstance(questions, dict) or not 1 <= len(questions) <= 16:
            raise Rejected(400, "invalid_question_count", 0)
        for name, q in questions.items():
            if not isinstance(name, str) or not name or not isinstance(q, dict) or set(q) != {"type", "instructions", "criteria"}:
                raise Rejected(400, "invalid_question", 0)
            if not isinstance(q["instructions"], str) or not q["instructions"]:
                raise Rejected(400, "invalid_instructions", 0)
            c, typ = q["criteria"], q["type"]
            if typ == "noul":
                ok = isinstance(c, dict) and set(c) == {"true", "false"}
            elif typ == "choice":
                ok = isinstance(c, dict) and 1 <= len(c) <= 62 and all(isinstance(k, str) and k for k in c)
            elif typ == "score":
                ok = isinstance(c, list) and 1 <= len(c) <= 62
            else:
                ok = False
            if not ok or not all(isinstance(v, str) and v for v in (c.values() if isinstance(c, dict) else c)):
                raise Rejected(400, "invalid_criteria", 0)
        # UTF-8 bytes conservatively bound tokens, including provider framing.
        if len(encoded(payload)) > 7000:
            raise Rejected(413, "decision_context_too_large", 0)
    else:
        if set(payload) - {"model", "messages", "temperature", "max_tokens", "stream", "response_format", "top_p"}:
            raise Rejected(400, "unsupported_text_fields", 0)
        if payload.get("stream", False) is not False:
            raise Rejected(422, "text_stream_not_supported", 0)
        messages = payload.get("messages")
        if not isinstance(messages, list) or not 1 <= len(messages) <= 24:
            raise Rejected(400, "invalid_messages", 0)
        for m in messages:
            if not isinstance(m, dict) or set(m) != {"role", "content"} or m["role"] not in ["system", "user", "assistant"] or not isinstance(m["content"], str):
                raise Rejected(400, "only_text_messages_supported", 0)
        output = payload.get("max_tokens", 500)
        if type(output) is not int or not 1 <= output <= 1800:
            raise Rejected(400, "invalid_output_limit", 0)
        # Enforce the same ceiling upstream that admission reserves locally.
        payload = dict(payload, max_tokens=output)
        for key, maximum in [("temperature", 2), ("top_p", 1)]:
            v = payload.get(key, 1)
            if type(v) not in [int, float] or not math.isfinite(v) or not 0 <= v <= maximum:
                raise Rejected(400, "invalid_sampling_parameter", 0)
        if len(encoded(payload)) > 32768:
            raise Rejected(413, "text_context_too_large", 0)
    return payload


class Provider:
    def __init__(self):
        self.text_model = os.environ.get("GENG_TEXT_MODEL", "MiniMax-M3.1-Flash")
        self.decision_model = "intern-decision-4b"
        self.text_url = os.environ.get("GENG_TEXT_BASE_URL", "https://api.openai-next.com/v1").rstrip("/") + "/chat/completions"
        self.decision_url = "https://discovery-api.intern-ai.org.cn/v1/systemone"
        self.text_key = os.environ.get("OPENAI_NEXT_API_KEY", "")
        self.decision_key = os.environ.get("TOKENPLAN_API_KEY", "")

    def send(self, kind, payload, timeout):
        key = self.text_key if kind == "text" else self.decision_key
        if not key:
            raise Rejected(503, "provider_not_configured", 5)
        url = self.text_url if kind == "text" else self.decision_url
        if kind == "text":
            # This gateway accepts curl's transport; its edge rejects the
            # Python HTTPS request with 403. Curl matches the existing client.
            import subprocess, tempfile
            with tempfile.TemporaryDirectory(prefix="geng-play-provider-") as folder:
                body, response = Path(folder) / "request.json", Path(folder) / "response.json"
                body.write_bytes(encoded(payload))
                result = subprocess.run(["curl", "--disable", "--silent", "--show-error", "--max-time", str(timeout),
                    "--retry", "0", "--header", "@-", "--data-binary", "@" + str(body), "--output", str(response),
                    "--write-out", "%{http_code}", url], input="Authorization: Bearer " + key + "\nContent-Type: application/json\n",
                    text=True, capture_output=True, timeout=timeout + 2)
                if result.returncode:
                    raise Rejected(502, "provider_unavailable", 5)
                if result.stdout != "200":
                    raise Rejected(502, "provider_http_" + result.stdout, 5)
                if response.stat().st_size > 512 * 1024:
                    raise Rejected(502, "provider_response_too_large", 5)
                try:
                    return json.loads(response.read_bytes(), parse_constant=lambda _: (_ for _ in ()).throw(ValueError()))
                except ValueError:
                    raise Rejected(502, "invalid_provider_response", 5) from None
        req = request.Request(url, data=encoded(payload), headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
        try:
            # One attempt; uncertain calls remain charged to the local allowance.
            class NoRedirect(request.HTTPRedirectHandler):
                def redirect_request(self, *args, **kwargs):
                    return None
            with request.build_opener(NoRedirect).open(req, timeout=timeout) as reply:
                content = reply.read(512 * 1024 + 1)
                if len(content) > 512 * 1024:
                    raise Rejected(502, "provider_response_too_large", 5)
                return json.loads(content, parse_constant=lambda _: (_ for _ in ()).throw(ValueError()))
        except error.HTTPError as e:
            raise Rejected(502, "provider_http_" + str(e.code), 5) from None
        except (error.URLError, OSError, ValueError):
            raise Rejected(502, "provider_unavailable", 5) from None


class ResidentGateway:
    fast_timeout = 10.0 # Foreground decision (2s) plus text (8s).
    interaction_timeout = 12.2 # Include the dependent, short bystander reply.
    def __init__(self, server, sid):
        self.server, self.sid = server, sid
        self.fast = self.slow = server.provider.text_model
        self.key = bool(server.provider.text_key)

    def complete(self, messages, slow=False, timeout=2.15):
        start = time.monotonic()
        deadline = start + (min(timeout, 30.0) if slow else timeout)
        background = current_thread().name.startswith(("play-diary", "play-peer", "resident-background"))
        plan = {"demeanor": "working_calm", "action": "none"}
        decision_mode = "conservative"
        if not slow:
            questions = {
                "demeanor": {"type": "choice", "instructions": "根据这个居民自己的局部证据，选择当下神态。没有可靠证据时选择平静劳作。", "criteria": {
                    "working_calm": "平静劳作", "attentive_warm": "温和留意", "guarded_cold": "防备冷淡",
                    "anxious_watchful": "焦虑警觉", "grieving_silent": "因已知丧失而沉默"}},
                "action": {"type": "choice", "instructions": "只在居民身份、局部证据和当前条件都允许时选择动作；否则选择 none。不可改变已经结算的鼓楼决定。", "criteria": {
                    "none": "无动作", "open_window": "屋内居民开窗", "half_window": "屋内居民半开窗", "close_window": "屋内居民关窗",
                    "deliver_medicine": "药铺居民递药", "leave_charcoal": "煤炭摊居民留炭", "serve_soy": "豆腐摊居民送热豆浆",
                    "place_flower": "花摊居民放花", "tighten_drum": "有修鼓能力的居民紧鼓"}},
            }
            try:
                local = json.loads(messages[-1]["content"])
                if "neighbor_exchange" in local:
                    questions["action"]["criteria"] = {"none": "邻里交谈只说话，不请求玩家动作"}
                decision = self.server.execute(self.sid, "decision", {"model": self.server.provider.decision_model,
                    "state": local, "questions": questions}, timeout=min(2.0, timeout / 4),
                    background=background, deadline=deadline)
                decision_mode = "live"
                for name in plan:
                    answer = decision["answers"][name]
                    if answer["confidence"] >= 0.55:
                        plan[name] = answer["choice"]
            except (Rejected, ValueError, KeyError, TypeError):
                pass  # Conservative fixed decision; speech still has its own budget.
        payload = {"model": self.fast, "messages": list(messages), "max_tokens": 1800 if slow else 500, "stream": False, "temperature": 0.65}
        if not slow:
            payload["messages"].append({"role": "system", "content": "当前已校验的演出选择为" + json.dumps(plan, ensure_ascii=False) + "。只生成与它一致的简短居民回应，返回 speech、demeanor、action JSON。"})
            payload["response_format"] = {"type": "json_schema", "json_schema": {"name": "resident_reply", "strict": True, "schema": REPLY_SCHEMA}}
        result = self.server.execute(self.sid, "text", payload, timeout=25 if slow else 8,
                                     background=background, deadline=deadline)
        content = result["choices"][0]["message"]["content"]
        if not slow:
            obj = parse_model(content)
            obj.update(plan)
            content = json.dumps(obj, ensure_ascii=False)
        return content, {"model": self.fast, "decision_model": self.server.provider.decision_model if not slow else None,
                         "decision_mode": decision_mode if not slow else None,
                         "elapsed_ms": round((time.monotonic() - start) * 1000), "provider_id": result.get("id", "")}


class PlayServer(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, address, storage, provider=None, quotas=None):
        self.storage = Path(storage)
        self.provider = provider or Provider()
        self.limits = Limits(self.storage / "quotas.sqlite3", quotas)
        self.worlds, self.world_lock = {}, RLock()
        self.workers = BoundedSemaphore(40)
        super().__init__(address, Handler)

    def process_request(self, req, address):
        if not self.workers.acquire(blocking=False):
            try:
                req.sendall(b"HTTP/1.1 503 Service Unavailable\r\nContent-Length: 0\r\nConnection: close\r\nRetry-After: 2\r\n\r\n")
            finally:
                self.shutdown_request(req)
            return
        try:
            super().process_request(req, address)
        except BaseException:
            self.workers.release()
            raise

    def process_request_thread(self, req, address):
        try:
            super().process_request_thread(req, address)
        finally:
            self.workers.release()

    @contextmanager
    def admitted(self, sid, kind, inputs, outputs, background, deadline=None):
        admission_deadline = min(time.monotonic() + 120, deadline if deadline is not None else float("inf"))
        with ExitStack() as stack:
            while True:
                if time.monotonic() >= admission_deadline:
                    raise Rejected(504, "resident_deadline_exceeded", 0)
                try:
                    bill = stack.enter_context(self.limits.call(sid, kind, inputs, outputs, background))
                    break
                except Rejected as e:
                    if not background or e.code not in ["background_minute_limit", "model_minute_limit", "model_concurrency_limit"] or time.monotonic() >= admission_deadline:
                        raise
                    time.sleep(min(1, max(0, admission_deadline - time.monotonic())))
            # Only quota admission waits. Once submitted, a provider call is
            # never retried, even when its outcome is unknown.
            yield bill

    def execute(self, sid, kind, payload, timeout=25, background=False, deadline=None):
        payload = validate(payload, kind, self.provider.text_model, self.provider.decision_model)
        input_reserve = len(encoded(payload)) + 512
        output_reserve = payload.get("max_tokens", 500) if kind == "text" else 0
        with self.admitted(sid, kind, input_reserve, output_reserve, background, deadline) as billed:
            if deadline is not None:
                timeout = min(timeout, deadline - time.monotonic())
                if timeout <= 0:
                    raise Rejected(504, "resident_deadline_exceeded", 0)
            value = self.provider.send(kind, payload, timeout)
            if deadline is not None and time.monotonic() > deadline:
                raise Rejected(504, "resident_deadline_exceeded", 0)
            if not isinstance(value, dict):
                raise Rejected(502, "invalid_provider_response", 5)
            if kind == "decision":
                answers = value.get("answers")
                if not isinstance(answers, dict) or set(answers) != set(payload["questions"]):
                    raise Rejected(502, "invalid_decision_answers", 5)
                for name, q in payload["questions"].items():
                    a = answers[name]
                    if not isinstance(a, dict) or a.get("type") != q["type"]:
                        raise Rejected(502, "invalid_decision_answer", 5)
                    if q["type"] == "noul":
                        v = a.get("noul")
                        if type(v) not in [int, float] or not math.isfinite(v) or not 0 <= v <= 1:
                            raise Rejected(502, "invalid_probability", 5)
                    else:
                        keys = set(q["criteria"]) if q["type"] == "choice" else {str(n) for n in range(len(q["criteria"]))}
                        probs = a.get("probabilities")
                        if not isinstance(probs, dict) or set(probs) != keys or not all(type(v) in [int, float] and math.isfinite(v) and 0 <= v <= 1 for v in probs.values()) or abs(sum(probs.values()) - 1) > .02:
                            raise Rejected(502, "invalid_probabilities", 5)
                        confidence = a.get("confidence")
                        if type(confidence) not in [int, float] or not math.isfinite(confidence) or abs(confidence - max(probs.values())) > .02:
                            raise Rejected(502, "invalid_confidence", 5)
                        if q["type"] == "choice" and a.get("choice") not in keys:
                            raise Rejected(502, "invalid_choice", 5)
                        if q["type"] == "choice" and probs[a["choice"]] < max(probs.values()) - .0001:
                            raise Rejected(502, "inconsistent_choice", 5)
                        if q["type"] == "score":
                            score = a.get("score")
                            if type(score) not in [int, float] or not math.isfinite(score) or not 0 <= score <= len(keys) - 1:
                                raise Rejected(502, "invalid_score", 5)
                            if abs(score - sum(int(k) * v for k, v in probs.items())) > .02:
                                raise Rejected(502, "inconsistent_score", 5)
            else:
                try:
                    content = value["choices"][0]["message"]["content"]
                    if not isinstance(content, str):
                        raise ValueError()
                except (KeyError, IndexError, TypeError, ValueError):
                    raise Rejected(502, "invalid_text_response", 5) from None
            usage = value.get("usage", {})
            i = usage.get("input_tokens", usage.get("prompt_tokens"))
            o = usage.get("output_tokens", usage.get("completion_tokens"))
            if type(i) is int and 0 <= i <= input_reserve:
                billed["input"] = i
            if kind == "text" and type(o) is int and 0 <= o <= output_reserve:
                billed["output"] = o
            return value

    def world(self, sid):
        with self.world_lock:
            now = self.limits.clock()
            for old in list(self.worlds):
                if old != sid and not self.limits._live(old, now):
                    w = self.worlds.pop(old)
                    w.pool.shutdown(wait=False, cancel_futures=True)
                    w.fast_pool.shutdown(wait=False, cancel_futures=True)
            if sid not in self.worlds:
                world = World(self.storage / "worlds" / sid, ResidentGateway(self, sid))
                world.fast_pool.shutdown(wait=False)
                world.fast_pool = ThreadPoolExecutor(max_workers=1, thread_name_prefix="play-peer")
                self.worlds[sid] = world
            return self.worlds[sid]

    def server_close(self):
        super().server_close()
        for w in self.worlds.values():
            w.pool.shutdown(wait=True, cancel_futures=True)
            w.fast_pool.shutdown(wait=True, cancel_futures=True)
        self.limits.close()


class Handler(BaseHTTPRequestHandler):
    server_version = "NightWatchPlayAPI/1"

    def setup(self):
        super().setup()
        self.connection.settimeout(5)
        self.sid = ""

    def log_message(self, *_):
        pass  # Neither prompts, keys, cookies nor player addresses enter access logs.

    def reply(self, status, value, retry=0):
        data = encoded(value)
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Expose-Headers", "X-Geng-Play-Session, Retry-After")
        if self.sid:
            self.send_header("X-Geng-Play-Session", self.sid)
            self.send_header("Set-Cookie", "geng_play=" + self.sid + "; Path=/; HttpOnly; Secure; SameSite=Strict")
        if retry:
            self.send_header("Retry-After", str(retry))
        self.end_headers()
        self.wfile.write(data)

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, X-Geng-Play-Session")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        if self.path in ["/", "/health", "/residents/health"]:
            with self.server.limits.lock:
                active = {k: self.server.limits.active.get((k, "global"), 0) for k in ["text", "decision"]}
                peak = dict(self.server.limits.peak)
            return self.reply(200, {"service": "geng-play-api", "text_model": self.server.provider.text_model,
                "decision_model": self.server.provider.decision_model, "text_configured": bool(self.server.provider.text_key),
                "decision_configured": bool(self.server.provider.decision_key), "limits": self.server.limits.quotas.public(),
                "in_flight": active, "peak_in_flight": peak})
        if self.path == "/v1/models":
            return self.reply(200, {"object": "list", "data": [{"id": x, "object": "model"} for x in [self.server.provider.text_model, self.server.provider.decision_model]]})
        self.reply(404, {"error": {"code": "not_found"}})

    def do_POST(self):
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if self.headers.get("Transfer-Encoding") or not 2 <= length <= (256 * 1024 if self.path.startswith("/residents/") else 32768):
                raise Rejected(413, "request_too_large", 0)
            if self.headers.get_content_type() != "application/json":
                raise Rejected(415, "expected_json", 0)
            body = json.loads(self.rfile.read(length), parse_constant=lambda _: (_ for _ in ()).throw(ValueError()))
            if not isinstance(body, dict):
                raise Rejected(400, "expected_object", 0)
            # Only cloudflared can reach this loopback listener from outside;
            # Cloudflare overwrites CF-Connecting-IP at its edge.
            ip = self.headers.get("CF-Connecting-IP", self.client_address[0])
            cookie = SimpleCookie()
            cookie.load(self.headers.get("Cookie", ""))
            supplied = self.headers.get("X-Geng-Play-Session", "") or (cookie["geng_play"].value if "geng_play" in cookie else "")
            if self.path == "/session/end":
                if not supplied:
                    raise Rejected(400, "play_session_required", 0)
                self.server.limits.leave(supplied)
                return self.reply(200, {"released": True})
            if self.path == "/session":
                self.sid = self.server.limits.session(ip, supplied, fresh=not supplied)
                return self.reply(200, {"session_id": self.sid, "idle_seconds": self.server.limits.quotas.idle_seconds})
            if self.path not in ["/v1/chat/completions", "/v1/systemone", "/residents/sync", "/residents/interact", "/residents/visit", "/residents/state", "/residents/biography", "/residents/stone", "/residents/social", "/residents/diary"]:
                raise Rejected(404, "not_found", 0)
            self.sid = self.server.limits.session(ip, supplied)
            if self.path.startswith("/v1/"):
                kind = "text" if self.path.endswith("/chat/completions") else "decision"
                return self.reply(200, self.server.execute(self.sid, kind, body))
            run_id = body.get("run_id")
            self.server.limits.run(self.sid, run_id, create=self.path == "/residents/sync")
            w = self.server.world(self.sid)
            if self.path == "/residents/sync":
                value = w.sync(run_id, body.get("game"), body.get("resident_world"))
            elif self.path == "/residents/interact":
                value = w.interact(body)
            elif self.path == "/residents/visit":
                value = w.visit(run_id, body.get("street", ""))
            elif self.path == "/residents/social":
                value = w.prepare_social(run_id, body.get("street", "jing"))
            elif self.path == "/residents/diary":
                value = w.diary(run_id, body.get("resident_id", ""))
            elif self.path == "/residents/state":
                with w.store.lock:
                    saved = w.store.load(run_id)
                    if not saved:
                        raise Invalid("unknown run")
                    value = w.public(saved)
            elif self.path == "/residents/biography":
                value = w.biography(run_id, body.get("resident_id", ""))
            else:
                value = w.stone(run_id)
            self.reply(200, value)
        except Rejected as e:
            self.reply(e.status, {"error": {"code": e.code}}, e.retry)
        except (ValueError, TypeError, Invalid, KeyError, RecursionError):
            self.reply(400, {"error": {"code": "invalid_request"}})
        except (BrokenPipeError, ConnectionResetError, TimeoutError):
            pass
        except Exception:
            self.reply(500, {"error": {"code": "internal_error"}})


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="127.0.0.1", choices=["127.0.0.1"])
    parser.add_argument("--port", default=8787, type=int)
    parser.add_argument("--storage", default=os.environ.get("GENG_PLAY_STORAGE", "/var/lib/geng-play-api"))
    args = parser.parse_args()
    server = PlayServer((args.host, args.port), args.storage)
    try:
        server.serve_forever()
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
