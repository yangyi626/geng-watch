import json
import tempfile
import unittest
from pathlib import Path
from server.residents.service import World, REACTIONS, PEOPLE, OFFLINE, DIARIES
from test_resident_service import FakeGateway, game, report


class AutonomousReactions(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.world = World(self.tmp.name, FakeGateway())
        self.world._schedule_diary = lambda *a: None
        self.world._schedule_reflection = lambda *a: None
        self.world._schedule_final_fragment = lambda *a: None

    def tearDown(self):
        self.world.pool.shutdown(wait=True, cancel_futures=True)
        self.world.fast_pool.shutdown(wait=True, cancel_futures=True)
        self.tmp.cleanup()

    def test_same_audible_alarm_creates_independent_physical_responses_without_interact(self):
        g = game(2, [report(1, alarm=True)])
        snapshot = self.world.sync("autonomous_test", g)
        people = snapshot["people"]
        self.assertEqual(people["qiu"]["window"], "half")
        self.assertEqual(people["yue"]["window"], "closed")
        self.assertEqual(people["a-qing"]["window"], "closed")
        self.assertEqual(people["granny"]["demeanor"], "attentive_warm")
        self.assertEqual(people["lin"]["demeanor"], "anxious_watchful")
        self.assertGreater(people["fu"]["labor_rate"], 1)
        self.assertGreater(people["fu"]["labor_gain"], 0)
        self.assertEqual(snapshot, self.world.sync("autonomous_test", g))

    def test_local_grief_overrides_temper_and_no_remote_death_is_injected(self):
        g = game(5, [report(4, alarm=True, lost=[{"id":"fu"}])])
        # The supported game boundary has consistent life flags.
        for p in g["residents"]:
            if p["id"] == "fu": p.update(alive=False, lostOn=4)
        snapshot = self.world.sync("grief_test", g)
        self.assertFalse(snapshot["people"]["fu"]["alive"])
        self.assertEqual(snapshot["people"]["granny"]["demeanor"], "grieving_silent")
        self.assertEqual(snapshot["people"]["granny"]["labor_gain"], 0)
        self.assertNotEqual(snapshot["people"]["yuan"]["demeanor"], "grieving_silent")

    def test_next_morning_can_reopen_authored_shutters_without_reapplying_same_morning(self):
        first = report(1, alarm=True)
        self.world.sync("reopen_test", game(2, [first]))
        quiet = self.world.sync("reopen_test", game(3, [first, report(2)]))
        self.assertEqual(quiet["people"]["qiu"]["window"], "open")
        self.assertEqual(quiet["people"]["yue"]["window"], "open")

    def test_every_resident_has_distinct_adequate_authored_fallback_and_prior_diary(self):
        self.assertEqual(set(REACTIONS), set(PEOPLE))
        self.assertEqual(set(DIARIES), set(PEOPLE))
        self.assertEqual(len(set(DIARIES.values())), 20)
        for id, pool in OFFLINE.items():
            for kind in ("quiet", "alarm", "grief"):
                self.assertGreaterEqual(len(set(pool[kind])), 2, (id, kind))
                self.assertTrue(all(2 <= len(line) <= 60 for line in pool[kind]), (id,kind))
