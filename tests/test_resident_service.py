import copy, json, tempfile, unittest, time, threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from server.residents.service import (
    World,
    Gateway,
    Invalid,
    PEOPLE,
    PROFILES,
    parse_model,
    DIARIES,
)


class FakeGateway:
    key = "test"
    fast = "test-fast"
    slow = "test-slow"

    def __init__(self, response=None):
        self.calls = []
        self.response = response

    def complete(self, messages, slow=False, timeout=2.15):
        self.calls.append({"messages": messages, "slow": slow})
        if slow:
            return "我把手里的活收好，纸放回原处。街上的声音还在，明早要继续做。" * 3, {
                "model": "test-slow"
            }
        return json.dumps(
            self.response
            or {
                "speech": "手里的活还没收好，你先坐一会儿。",
                "demeanor": "attentive_warm",
                "action": "none",
            },
            ensure_ascii=False,
        ), {"model": "test-fast"}


def game(night=1, reports=None):
    return {
        "seed": "test-residents-seed",
        "night": night,
        "trust": 70,
        "history": reports or [],
        "residents": [
            {"id": id, "name": p["name"], "alive": True, "lostOn": 0}
            for id, p in PEOPLE.items()
        ],
    }


def report(n, alarm=False, threat=0, lost=None, rescue=False):
    return {
        "night": n,
        "alarm": alarm,
        "threat": threat,
        "lost": lost or [],
        "rescue": rescue,
    }


class ResidentTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.gate = FakeGateway()
        self.w = World(self.tmp.name, self.gate)
        self.run = "test_run_1234"
        # These tests isolate deterministic world transactions; independent
        # tests exercise asynchronous stale-result handling.
        self.w._schedule_diary = lambda *a: None
        self.w._schedule_reflection = lambda *a: None
        self.w._schedule_final_fragment = lambda *a: None
        self.w.prepare_social = lambda run_id, street="jing": self.w.public(
            self.w.store.load(run_id)
        )

    def tearDown(self):
        self.w.pool.shutdown(wait=True, cancel_futures=True)
        self.w.fast_pool.shutdown(wait=True, cancel_futures=True)
        self.tmp.cleanup()

    def sync(self, g=None):
        return self.w.sync(self.run, g or game())

    def talk(self, p="granny", event="talk-1", rev=None):
        state = self.w.store.load(self.run)
        return self.w.interact(
            {
                "run_id": self.run,
                "resident_id": p,
                "event_id": event,
                "state_rev": state["state_rev"] if rev is None else rev,
            }
        )

    def test_all_twenty_identities_and_diaries(self):
        self.assertEqual(len(PEOPLE), 20)
        self.assertEqual(set(DIARIES), set(PEOPLE))
        self.assertEqual(len(PROFILES["edges"]), 25)

    def test_sync_is_idempotent_on_same_checkpoint(self):
        a = self.sync()
        b = self.sync()
        self.assertEqual(a, b)

    def test_hidden_player_operations_never_enter_prompts(self):
        g = game()
        g["last_watch_trace"] = {
            "focused_seconds": {"sea": 50},
            "hesitated_count": 3,
            "moon_used_on": ["town"],
        }
        self.sync(g)
        self.talk()
        serialized = json.dumps(self.gate.calls, ensure_ascii=False)
        for key in [
            "focused_seconds",
            "hesitated_count",
            "moon_used_on",
            "last_watch_trace",
        ]:
            self.assertNotIn(key, serialized)

    def test_neighbor_message_is_not_same_round_omniscience(self):
        g = game(7, [report(6, lost=[{"id": "granny"}])])
        g["residents"][2]["alive"] = False
        self.sync(g)
        w = self.w.store.load(self.run)
        self.assertTrue(
            any(
                e["kind"] == "loss_known"
                for e in self.w.local(w, "qiu")["local_evidence"]
            )
        )
        self.assertFalse(
            any(
                e["subject"] == "granny"
                for e in self.w.local(w, "yuan")["local_evidence"]
            )
        )

    def test_new_event_receipt_does_not_repeat_model_or_action(self):
        self.sync()
        a = self.talk()
        n = len(self.gate.calls)
        b = self.talk()
        self.assertEqual(a, b)
        self.assertEqual(len(self.gate.calls), n)

    def test_dead_speaker_rejected_before_model(self):
        g = game()
        g["residents"][2]["alive"] = False
        self.sync(g)
        with self.assertRaises(Invalid):
            self.talk("granny")
        self.assertEqual(self.gate.calls, [])

    def test_stale_revision_is_rejected(self):
        self.sync()
        with self.assertRaises(Invalid):
            self.talk(rev=0)

    def test_unknown_demeanor_is_normalized_without_executing_unknown_actions(self):
        self.gate.response = {
            "speech": "水放在井台上，温的。",
            "demeanor": "grieving",
            "action": "none",
        }
        self.sync()
        r = self.talk()
        self.assertEqual(r["mode"], "live")
        self.assertEqual(r["demeanor"], "working_calm")

    def test_unapproved_action_does_not_change_world(self):
        self.gate.response = {
            "speech": "我替你把窗看着。",
            "demeanor": "attentive_warm",
            "action": "close_window",
        }
        self.sync()
        r = self.talk("granny")
        self.assertFalse(r["action_receipt"]["accepted"])
        self.assertEqual(r["world"]["people"]["granny"]["window"], "open")

    def test_window_action_changes_real_state_and_persists(self):
        self.gate.response = {
            "speech": "风进来了，窗先合上些。",
            "demeanor": "guarded_cold",
            "action": "close_window",
        }
        self.sync()
        r = self.talk("qiu")
        self.assertTrue(r["action_receipt"]["accepted"])
        self.assertEqual(
            self.w.store.load(self.run)["people"]["qiu"]["window"], "closed"
        )

    def test_same_packet_moves_without_two_placements(self):
        g = game(7, [report(6, rescue=True)])
        self.sync(g)
        w = self.w.store.load(self.run)
        t = list(w["transfers"].values())[0]
        tid = t["transfer_id"]
        self.assertEqual(t["holder"], "a-qing")
        self.w.visit(self.run, "bridge")
        a = self.w.visit(self.run, "jing")
        t = next(t for t in a["transfers"] if t["transfer_id"] == tid)
        self.assertEqual(t["holder"], "granny")
        self.assertEqual(t["stage"], "placed")
        b = self.w.visit(self.run, "jing")
        self.assertEqual(sum(x["transfer_id"] == tid for x in b["transfers"]), 1)

    def test_medicine_not_created_if_carrier_dead(self):
        g = game(7, [report(6, rescue=True)])
        next(p for p in g["residents"] if p["id"] == "fu")["alive"] = False
        r = self.sync(g)
        self.assertFalse(any(x["prop"] == "medicine_package" for x in r["transfers"]))

    def test_failed_network_opens_circuit_after_three_requests(self):
        def fail(*a, **k):
            raise TimeoutError()

        self.gate.complete = fail
        self.sync()
        for n in range(3):
            self.talk(event=f"failed-{n}")
        self.assertTrue(self.w.store.load(self.run)["offline_mode"])

    def test_prior_fragment_is_not_presented_as_new_dated_diary(self):
        r = self.sync()
        entry = r["diaries"]["granny"][0]
        self.assertIsNone(entry["night"])
        self.assertEqual(entry["mode"], "offline-prior-fragment")

    def test_restore_does_not_keep_future_transfers(self):
        self.sync(game(7, [report(6, rescue=True)]))
        r = self.sync(game())
        self.assertFalse(any(x["prop"] == "medicine_package" for x in r["transfers"]))

    def test_bad_new_run_cannot_reuse_old_identity(self):
        self.sync()
        g = game()
        g["seed"] = "other"
        with self.assertRaises(Invalid):
            self.sync(g)

    def test_plain_text_model_response_is_rejected(self):
        with self.assertRaises(Invalid):
            parse_model("水还温着。")
        self.assertEqual(
            parse_model('```json\n{"speech":"你好"}\n```')["speech"], "你好"
        )

    def test_bystander_stays_at_same_anchor(self):
        self.sync()
        r = self.talk("granny")
        self.assertEqual(r["bystander_reaction"]["resident_id"], "fu")
        self.assertEqual(r["bystander_reaction"]["mode"], "authored")

    def test_import_alternate_history_discards_same_length_future(self):
        self.sync(game(3, [report(2, alarm=False)]))
        self.w.visit(self.run, "jing")
        alternate = self.sync(game(3, [report(2, alarm=True)]))
        self.assertFalse(any(t["prop"] == "fresh_fish" for t in alternate["transfers"]))

    def test_final_snapshot_does_not_include_own_death_or_future_events(self):
        g = game(7, [report(2), report(6, lost=[{"id": "granny"}], rescue=False)])
        next(p for p in g["residents"] if p["id"] == "granny")["alive"] = False
        self.sync(g)
        w = self.w.store.load(self.run)
        snapshot = w["people"]["granny"]["last_alive_snapshot"]
        self.assertIsNotNone(snapshot)
        self.assertFalse(any(e["night"] == 6 for e in snapshot["local_evidence"]))
        self.assertFalse(
            any(
                e["subject"] == "granny" and e["kind"] == "loss_known"
                for e in snapshot["local_evidence"]
            )
        )
        self.assertEqual(snapshot["night"], 2)

    def test_diary_scheduling_never_dispatches_a_dead_character(self):
        g = game(7, [report(6, lost=[{"id": "granny"}])])
        next(p for p in g["residents"] if p["id"] == "granny")["alive"] = False
        self.sync(g)
        World._schedule_diary(self.w, self.run, "granny")
        self.assertEqual(self.gate.calls, [])

    def test_letter_created_when_carrier_dies_without_loop_mutation(self):
        self.sync(game(7, [report(6, rescue=True)]))
        self.w.visit(self.run, "east")
        g = game(8, [report(6, rescue=True), report(7, lost=[{"id": "fu"}])])
        next(p for p in g["residents"] if p["id"] == "fu")["alive"] = False
        r = self.sync(g)
        self.assertTrue(
            any(
                t["prop"] == "folded_note" and t["holder"] == "well"
                for t in r["transfers"]
            )
        )
        self.assertEqual(
            next(t for t in r["transfers"] if t["prop"] == "medicine_package")["stage"],
            "interrupted",
        )

    def test_packet_is_visible_at_origin_before_departure(self):
        self.sync(game(7, [report(6, rescue=True)]))
        r = self.w.visit(self.run, "bridge")
        t = next(t for t in r["transfers"] if t["prop"] == "medicine_package")
        self.assertEqual((t["stage"], t["holder"]), ("created", "a-qing"))

    def test_same_event_id_cannot_replay_another_residents_receipt(self):
        self.sync()
        self.talk("granny", "shared-id")
        with self.assertRaises(Invalid):
            self.talk("qiu", "shared-id")

    def test_concurrent_retries_bill_one_primary_model_call(self):
        self.sync()
        original = self.gate.complete
        started = threading.Event()
        release = threading.Event()

        def blocked(messages, **kw):
            started.set()
            release.wait(1)
            return original(messages, **kw)

        self.gate.complete = blocked
        rev = self.w.store.load(self.run)["state_rev"]
        with ThreadPoolExecutor(max_workers=2) as pool:
            first = pool.submit(self.talk, "chen", "same-transaction", rev)
            self.assertTrue(started.wait(1))
            second = pool.submit(self.talk, "chen", "same-transaction", rev)
            release.set()
            self.assertEqual(first.result(), second.result())
        self.assertEqual(len(self.gate.calls), 1)

    def test_rewind_epoch_rejects_late_reply_even_if_revision_collides(self):
        self.sync(game(3, [report(2)]))
        original = self.gate.complete

        def rewind(messages, **kw):
            revision = self.w.store.load(self.run)["state_rev"]
            self.sync(game())
            state = self.w.store.load(self.run)
            state["state_rev"] = revision
            self.w.store.save(state)
            return original(messages, **kw)

        self.gate.complete = rewind
        with self.assertRaises(Invalid):
            self.talk("chen")
        self.assertEqual(self.w.store.load(self.run)["people"]["chen"]["last_line"], "")

    def test_unknown_model_fields_are_rejected_as_a_whole(self):
        self.gate.response = {
            "speech": "水还温着。",
            "demeanor": "working_calm",
            "action": "none",
            "set_alive": False,
        }
        self.sync()
        r = self.talk("chen")
        self.assertEqual(r["mode"], "offline")

    def test_pharmacy_window_belongs_to_both_living_residents(self):
        self.sync()
        w = self.w.store.load(self.run)
        self.w.action(w, "a-qing", "close_window", "window")
        self.assertEqual(w["people"]["yue"]["window"], "closed")

    def test_counter_soy_does_not_create_a_fake_fish(self):
        self.sync()
        w = self.w.store.load(self.run)
        w["people"]["lin"]["trust"] = 8
        self.w.action(w, "lin", "serve_soy", "bowl")
        self.assertEqual(w["people"]["lin"]["props"], ["warm_bowl"])

    def test_local_view_uses_neighbor_source_not_the_dead_speaker(self):
        g = game(8, [report(6, lost=[{"id": "granny"}]), report(7)])
        next(p for p in g["residents"] if p["id"] == "granny")["alive"] = False
        self.sync(g)
        w = self.w.store.load(self.run)
        evidence = self.w.local(w, "a-qing")["local_evidence"]
        rumors = [e for e in evidence if e["kind"] == "street_gossip"]
        self.assertTrue(rumors)
        self.assertEqual(rumors[0]["heard_from"], "fu")

    def test_live_peer_prompt_is_projected_independently(self):
        self.sync(game(3, [report(2, alarm=True)]))
        self.talk("granny")
        peers = [
            c
            for c in self.gate.calls
            if json.loads(c["messages"][1]["content"])["resident_id"] == "fu"
        ]
        self.assertEqual(len(peers), 1)
        self.assertNotIn("bystanders_at_anchor", peers[0]["messages"][1]["content"])

    def test_world_envelope_contains_exact_checkpoint_and_twenty_life_flags(self):
        g = game(3, [report(2)])
        r = self.sync(g)
        self.assertEqual(r["history"], g["history"])
        self.assertEqual(set(r["people"]), set(PEOPLE))

    def test_diary_bad_length_is_reported_and_pending_is_cleared(self):
        self.sync(game(3, [report(2)]))
        self.gate.complete = lambda *a, **kw: ("太短。", {})
        World._schedule_diary(self.w, self.run, "chen")
        self.w.pool.shutdown(wait=True)
        w = self.w.store.load(self.run)
        self.assertNotIn("diary:2:chen", w["pending"])
        self.assertEqual(w["people"]["chen"]["diaries"], [])

    def test_succession_rejects_other_mornings_and_a_dead_child(self):
        self.sync(game(4, [report(3)]))
        with self.assertRaises(Invalid):
            self.w.stone(self.run)

    def test_no_new_dated_diary_is_forged_during_offline_play(self):
        r = self.sync(game(5, [report(4)]))
        self.assertTrue(all(v[0]["night"] is None for v in r["diaries"].values()))

    def test_last_fragment_prompt_uses_only_saved_living_snapshot(self):
        g = game(7, [report(2), report(6, lost=[{"id": "granny"}])])
        next(p for p in g["residents"] if p["id"] == "granny")["alive"] = False
        self.sync(g)
        self.gate.complete = lambda messages, **kw: (
            self.gate.calls.append(messages)
            or (
                "网眼有一处松了，我拆开重新补好。井台的水已经放稳，碗口仍盖着叶子。针搁在旧布上，不会扎到手。天色暗些便停下，明日再沿着线头接着补，凳子还放在原处。",
                {},
            )
        )
        World._schedule_final_fragment(self.w, self.run, "granny")
        self.w.pool.shutdown(wait=True)
        prompts = json.dumps(self.gate.calls, ensure_ascii=False)
        self.assertNotIn("第6夜", prompts)
        self.assertNotIn("这是最后", prompts)
        self.assertNotIn("最后一篇", prompts)
        self.assertEqual(
            len(self.w.store.load(self.run)["people"]["granny"]["diaries"]), 1
        )

    def test_import_restores_public_actions_even_at_same_watch_checkpoint(self):
        g = game(3, [report(2)])
        cached = self.sync(g)
        cached["people"]["qiu"]["window"] = "half"
        cached["people"]["qiu"]["demeanor"] = "guarded_cold"
        self.talk("qiu")
        restored = self.w.sync(self.run, g, cached)
        self.assertEqual(restored["people"]["qiu"]["window"], "half")
        self.assertEqual(restored["people"]["qiu"]["demeanor"], "guarded_cold")
        self.assertEqual(restored["people"]["qiu"]["last_line"], "")

    def test_imported_future_world_is_rejected_without_mutating_current(self):
        g = game()
        current = self.sync(g)
        cached = copy.deepcopy(current)
        cached["history"] = [report(2)]
        with self.assertRaises(Invalid):
            self.w.sync(self.run, g, cached)
        self.assertEqual(self.w.public(self.w.store.load(self.run)), current)

    def test_offline_line_does_not_call_an_old_alarm_last_night(self):
        self.sync(game(4, [report(2, alarm=True), report(3)]))
        w = self.w.store.load(self.run)
        line = self.w._fallback(self.w.local(w, "qiu"))["speech"]
        self.assertNotIn("鼓", line)

    def test_biography_before_nine_watches_cannot_freeze_a_premature_life_story(self):
        self.sync(game(3, [report(2)]))
        self.assertEqual(self.w.biography(self.run, "chen")["mode"], "offline")
        self.assertEqual(self.gate.calls, [])


class SocialSchedulingTests(unittest.TestCase):
    """Exercise the real social lane separately from transaction-only calls."""

    def setUp(self):
        ResidentTests.setUp(self)
        del self.w.prepare_social

    tearDown = ResidentTests.tearDown
    sync = ResidentTests.sync

    def wait_for_social(self):
        # Observe the actual submitted work, rather than racing a sleep or
        # assuming a background thread ran before the next assertion.
        with self.w.store.lock:
            futures = list(self.w.social_futures.values())
        for future in futures:
            future.result(timeout=5)

    def test_sync_schedules_one_attributed_exchange_per_dawn(self):
        checkpoint = game(3, [report(2, alarm=True)])
        self.sync(checkpoint)
        self.wait_for_social()
        saved = self.w.store.load(self.run)
        scene = saved["social_scenes"]["social:2:jing"]
        self.assertEqual(scene["status"], "ready")
        self.assertEqual(scene["mode"], "live")
        calls = [json.loads(c["messages"][1]["content"]) for c in self.gate.calls]
        self.assertEqual([c["resident_id"] for c in calls], ["granny", "fu"])
        self.assertEqual(calls[0]["neighbor_exchange"]["heard_words"], "")
        self.assertEqual(
            calls[1]["neighbor_exchange"]["heard_words"], scene["lines"][0]["speech"]
        )
        self.sync(checkpoint)
        self.wait_for_social()
        self.assertEqual(len(self.gate.calls), 2)
        saved = self.w.store.load(self.run)
        self.assertEqual(
            len([e for e in saved["events"] if e["id"] == "social:2:jing"]), 1
        )

    def test_early_biography_adds_no_calls_after_a_social_exchange(self):
        self.sync(game(3, [report(2)]))
        self.wait_for_social()
        self.assertEqual(len(self.gate.calls), 2)
        before = copy.deepcopy(self.gate.calls)
        self.assertEqual(self.w.biography(self.run, "chen")["mode"], "offline")
        self.assertEqual(self.gate.calls, before)


if __name__ == "__main__":
    unittest.main()
