"""Run with python -m server.residents.http_server; no third-party packages."""

from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import argparse, json, os, time, threading
from .service import World, Invalid


class ResidentHTTP(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, address, world):
        super().__init__(address, Handler)
        self.world = world
        self.calls = {}
        self.lock = threading.Lock()


class Handler(BaseHTTPRequestHandler):
    server_version = "NightWatchResidents/1"

    def log_message(self, *_):
        pass

    def reply(self, status, value):
        data = json.dumps(value, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/health":
            return self.reply(
                200,
                {
                    "service": "geng-residents",
                    "version": 1,
                    "fast_model": self.server.world.gateway.fast,
                    "slow_model": self.server.world.gateway.slow,
                    "configured": bool(self.server.world.gateway.key),
                },
            )
        return self.reply(404, {"error": "not found"})

    def do_POST(self):
        token = os.environ.get("GENG_RESIDENT_TOKEN", "")
        if token and self.headers.get("Authorization") != "Bearer " + token:
            return self.reply(401, {"error": "unauthorized"})
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            return self.reply(400, {"error": "invalid request length"})
        if length < 2 or length > 256 * 1024:
            return self.reply(413, {"error": "request too large"})
        now = time.monotonic()
        ip = self.client_address[0]
        with self.server.lock:
            recent = [x for x in self.server.calls.get(ip, []) if now - x < 60]
            if len(recent) > 90:
                return self.reply(429, {"error": "slow down"})
            self.server.calls[ip] = recent + [now]
        try:
            body = json.loads(self.rfile.read(length))
            w = self.server.world
            if not isinstance(body, dict):
                raise Invalid("expected object")
            if self.path == "/sync":
                result = w.sync(
                    body.get("run_id", ""), body.get("game"), body.get("resident_world")
                )
            elif self.path == "/interact":
                result = w.interact(body)
            elif self.path == "/visit":
                result = w.visit(body.get("run_id", ""), body.get("street", ""))
            elif self.path == "/social":
                result = w.prepare_social(body.get("run_id", ""), body.get("street", "jing"))
            elif self.path == "/diary":
                result = w.diary(body.get("run_id", ""), body.get("resident_id", ""))
            elif self.path == "/biography":
                result = w.biography(
                    body.get("run_id", ""), body.get("resident_id", "")
                )
            elif self.path == "/stone":
                result = w.stone(body.get("run_id", ""))
            elif self.path == "/state":
                with w.store.lock:
                    state = w.store.load(body.get("run_id", ""))
                    if not state:
                        raise Invalid("unknown run")
                    result = w.public(state)
            else:
                return self.reply(404, {"error": "not found"})
            self.reply(200, result)
        except (Invalid, ValueError, KeyError, TypeError):
            self.reply(409, {"error": "request state or response did not validate"})
        except Exception:
            self.reply(500, {"error": "resident service unavailable"})


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=8769)
    p.add_argument(
        "--storage",
        default=os.environ.get(
            "GENG_RESIDENT_STORAGE", str(Path.home() / ".local/share/geng-residents")
        ),
    )
    a = p.parse_args()
    world = World(a.storage)
    server = ResidentHTTP((a.host, a.port), world)
    try:
        server.serve_forever()
    finally:
        server.server_close()
        world.pool.shutdown(wait=False, cancel_futures=True)
        world.fast_pool.shutdown(wait=False, cancel_futures=True)


if __name__ == "__main__":
    main()
