"""Persisted admission and spend reservations, including uncertain provider calls."""

from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path
from threading import RLock
import hashlib
import secrets
import sqlite3
import time


class Rejected(Exception):
    def __init__(self, status, code, retry=60):
        self.status, self.code, self.retry = status, code, retry
        super().__init__(code)


@dataclass(frozen=True)
class Quotas:
    seats: int = 10
    idle_seconds: int = 1800
    text_rpm: int = 12
    decision_rpm: int = 18
    text_daily: int = 1000
    decision_daily: int = 2000
    text_input_daily: int = 600_000
    text_output_daily: int = 250_000
    decision_input_daily: int = 1_000_000
    parallel: int = 10
    per_player_parallel: int = 2
    background_parallel: int = 4
    background_player_rpm: int = 4
    joins_daily: int = 60

    def public(self):
        return {
            "seats": self.seats, "idle_seconds": self.idle_seconds,
            "text": {"per_player_rpm": self.text_rpm, "global_rpm": self.text_rpm * self.seats,
                     "per_player_daily": self.text_daily, "global_daily": self.text_daily * self.seats,
                     "global_input_tokens_daily": self.text_input_daily * self.seats,
                     "global_output_tokens_daily": self.text_output_daily * self.seats},
            "decision": {"per_player_rpm": self.decision_rpm, "global_rpm": self.decision_rpm * self.seats,
                         "per_player_daily": self.decision_daily, "global_daily": self.decision_daily * self.seats,
                         "global_input_tokens_daily": self.decision_input_daily * self.seats},
            "foreground_model_parallel": self.parallel, "per_player_per_model_parallel": self.per_player_parallel,
            "background_model_parallel": self.background_parallel, "background_per_player_rpm": self.background_player_rpm,
        }


class Limits:
    def __init__(self, path, quotas=None, clock=time.time):
        self.quotas = quotas or Quotas()
        self.clock = clock
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        self.db = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self.db.execute("PRAGMA journal_mode=WAL")
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS sessions(id TEXT PRIMARY KEY, ip TEXT, seen REAL);
            CREATE TABLE IF NOT EXISTS attempts(scope TEXT, kind TEXT, at REAL);
            CREATE INDEX IF NOT EXISTS attempts_lookup ON attempts(scope,kind,at);
            CREATE TABLE IF NOT EXISTS usage(scope TEXT,day INTEGER,kind TEXT,calls INTEGER,
                input INTEGER,output INTEGER,PRIMARY KEY(scope,day,kind));
            CREATE TABLE IF NOT EXISTS runs(id TEXT PRIMARY KEY,session TEXT,day INTEGER);
        """)
        self.lock = RLock()
        self.active = {}
        self.peak = {"text": 0, "decision": 0}

    @contextmanager
    def transaction(self):
        with self.lock:
            self.db.execute("BEGIN IMMEDIATE")
            try:
                yield
            except BaseException:
                self.db.execute("ROLLBACK")
                raise
            else:
                self.db.execute("COMMIT")

    def _live(self, sid, now):
        row = self.db.execute("SELECT seen FROM sessions WHERE id=?", (sid,)).fetchone()
        return row is not None and row[0] > now - self.quotas.idle_seconds

    def session(self, ip, supplied="", fresh=False):
        now, q = self.clock(), self.quotas
        ip = hashlib.sha256(ip.encode()).hexdigest()
        with self.transaction():
            self.db.execute("DELETE FROM attempts WHERE at<?", (now - 86400,))
            self.db.execute("DELETE FROM usage WHERE day<?", (int(now // 86400) - 7,))
            if supplied:
                row = self.db.execute("SELECT seen FROM sessions WHERE id=?", (supplied,)).fetchone()
                if row is None:
                    raise Rejected(401, "unknown_play_session", 0)
                sid = supplied
                if self._live(sid, now):
                    self.db.execute("UPDATE sessions SET seen=? WHERE id=?", (now, sid))
                    return sid
            elif not fresh:
                row = self.db.execute("SELECT id FROM sessions WHERE ip=? AND seen>? ORDER BY seen DESC LIMIT 1",
                                      (ip, now - q.idle_seconds)).fetchone()
                if row:
                    self.db.execute("UPDATE sessions SET seen=? WHERE id=?", (now, row[0]))
                    return row[0]
                sid = secrets.token_urlsafe(24)
            else:
                sid = secrets.token_urlsafe(24)
            occupied = self.db.execute("SELECT count(*) FROM sessions WHERE seen>?", (now - q.idle_seconds,)).fetchone()[0]
            if occupied >= q.seats:
                raise Rejected(429, "all_play_seats_busy", 60)
            # Resuming an expired session retains its daily allowance.
            if supplied:
                self.db.execute("UPDATE sessions SET seen=?,ip=? WHERE id=?", (now, ip, sid))
                return sid
            joins = self.db.execute("SELECT count(*) FROM attempts WHERE scope='global' AND kind='join' AND at>?",
                                    (int((now + 28800) // 86400) * 86400 - 28800,)).fetchone()[0]
            recent = self.db.execute("SELECT count(*) FROM attempts WHERE scope=? AND kind='join' AND at>?",
                                     (ip, now - 60)).fetchone()[0]
            if joins >= q.joins_daily or recent >= q.seats:
                raise Rejected(429, "play_registration_limit", 60)
            self.db.execute("INSERT INTO sessions VALUES(?,?,?)", (sid, ip, now))
            self.db.executemany("INSERT INTO attempts VALUES(?,'join',?)", [("global", now), (ip, now)])
            return sid

    def run(self, sid, run_id, create=False):
        if not isinstance(run_id, str) or not 1 <= len(run_id) <= 128:
            raise Rejected(400, "invalid_run_id", 0)
        with self.transaction():
            row = self.db.execute("SELECT session FROM runs WHERE id=?", (run_id,)).fetchone()
            if row and row[0] != sid:
                raise Rejected(403, "run_belongs_to_another_player", 0)
            if row:
                return
            if not create:
                raise Rejected(404, "unknown_run", 0)
            day = int((self.clock() + 28800) // 86400)
            count = self.db.execute("SELECT count(*) FROM runs WHERE session=? AND day=?", (sid, day)).fetchone()[0]
            if count >= 3:
                raise Rejected(429, "daily_new_game_limit", 3600)
            self.db.execute("INSERT INTO runs VALUES(?,?,?)", (run_id, sid, day))

    def leave(self, sid):
        with self.transaction():
            row = self.db.execute("SELECT id FROM sessions WHERE id=?", (sid,)).fetchone()
            if row is None:
                raise Rejected(401, "unknown_play_session", 0)
            # Release the seat, retaining the session's spend and owned runs.
            self.db.execute("UPDATE sessions SET seen=0 WHERE id=?", (sid,))

    @contextmanager
    def call(self, sid, kind, input_tokens, output_tokens=0, background=False):
        q, now = self.quotas, self.clock()
        rpm = q.text_rpm if kind == "text" else q.decision_rpm
        daily = q.text_daily if kind == "text" else q.decision_daily
        inputs = q.text_input_daily if kind == "text" else q.decision_input_daily
        outputs = q.text_output_daily if kind == "text" else 0
        day = int((now + 28800) // 86400)
        lane = kind + (":background" if background else ":foreground")
        with self.transaction():
            if not self._live(sid, now):
                raise Rejected(401, "expired_play_session", 0)
            if self.active.get((lane, "global"), 0) >= (q.background_parallel if background else q.parallel) or self.active.get((lane, sid), 0) >= (1 if background else q.per_player_parallel):
                raise Rejected(429, "model_concurrency_limit", 2)
            if background:
                recent = self.db.execute("SELECT count(*) FROM attempts WHERE scope=? AND kind=? AND at>?", (sid, lane, now - 60)).fetchone()[0]
                total = self.db.execute("SELECT count(*) FROM attempts WHERE scope='global' AND kind=? AND at>?", (kind, now - 60)).fetchone()[0]
                if recent >= q.background_player_rpm or total >= rpm * q.seats // 2:
                    raise Rejected(429, "background_minute_limit", 2)
            for scope, factor in [(sid, 1), ("global", q.seats)]:
                count = self.db.execute("SELECT count(*) FROM attempts WHERE scope=? AND kind=? AND at>?",
                                        (scope, kind, now - 60)).fetchone()[0]
                row = self.db.execute("SELECT calls,input,output FROM usage WHERE scope=? AND day=? AND kind=?",
                                      (scope, day, kind)).fetchone() or (0, 0, 0)
                if count >= rpm * factor:
                    raise Rejected(429, "model_minute_limit", 60)
                if row[0] >= daily * factor or row[1] + input_tokens > inputs * factor or row[2] + output_tokens > outputs * factor:
                    raise Rejected(429, "model_daily_budget", 3600)
            for scope in [sid, "global"]:
                self.db.execute("INSERT INTO attempts VALUES(?,?,?)", (scope, kind, now))
                self.db.execute("INSERT INTO usage VALUES(?,?,?,?,?,?) ON CONFLICT(scope,day,kind) DO UPDATE SET "
                                "calls=calls+1,input=input+excluded.input,output=output+excluded.output",
                                (scope, day, kind, 1, input_tokens, output_tokens))
                self.active[(kind, scope)] = self.active.get((kind, scope), 0) + 1
                self.active[(lane, scope)] = self.active.get((lane, scope), 0) + 1
                if background:
                    self.db.execute("INSERT INTO attempts VALUES(?,?,?)", (scope, lane, now))
            self.peak[kind] = max(self.peak[kind], self.active[(kind, "global")])
        result = {"input": input_tokens, "output": output_tokens}
        try:
            yield result
        finally:
            # Failed/time-out calls keep the full reservation. No automatic retries.
            with self.transaction():
                for scope in [sid, "global"]:
                    self.active[(kind, scope)] -= 1
                    self.active[(lane, scope)] -= 1
                    self.db.execute("UPDATE usage SET input=input+?,output=output+? WHERE scope=? AND day=? AND kind=?",
                                    (result["input"] - input_tokens, result["output"] - output_tokens, scope, day, kind))

    def close(self):
        self.db.close()
