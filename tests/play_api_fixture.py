"""Isolated fixture for Godot's anonymous session/HTTP client, no real provider."""
import argparse
import time
from server.play_api.http_server import PlayServer
from tests.test_play_api import LocalProvider


class FixtureServer(PlayServer):
    def world(self, sid):
        world = super().world(sid)
        world._schedule_diary = world._schedule_final_fragment = world._schedule_reflection = lambda *args: None
        if not getattr(world, "fixture_delayed", False):
            original_sync = world.sync
            def sync(*args, **kwargs):
                time.sleep(getattr(self, "sync_delay", 0))
                return original_sync(*args, **kwargs)
            world.sync = sync
            world.fixture_delayed = True
        return world


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--storage", required=True)
    p.add_argument("--port", type=int, default=8881)
    p.add_argument("--sync-delay", type=float, default=0)
    args = p.parse_args()
    server = FixtureServer(("127.0.0.1", args.port), args.storage, LocalProvider())
    server.sync_delay = args.sync_delay
    try:
        server.serve_forever()
    finally:
        server.server_close()
