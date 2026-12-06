import copy
import json
import tempfile
import unittest
from server.residents.service import World
from test_resident_service import FakeGateway, game, report


class SocialTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory()
        self.gate=FakeGateway()
        self.world=World(self.tmp.name,self.gate)
        self.world.social_enabled=True
        self.world.eager_diaries=False

    def tearDown(self):
        self.world.fast_pool.shutdown(wait=True,cancel_futures=True)
        self.world.pool.shutdown(wait=True,cancel_futures=True)
        self.tmp.cleanup()

    def settle(self):
        for future in list(self.world.social_futures.values()):future.result(timeout=5)

    def test_unprompted_exchange_has_independent_inputs_and_attributed_memory(self):
        self.world.sync('social_test',game(2,[report(1)]));self.settle()
        saved=self.world.store.load('social_test')
        self.assertEqual(len(saved['social_scenes']),4)
        self.assertTrue(all(s['status']=='ready' for s in saved['social_scenes'].values()))
        calls=[c for c in self.gate.calls if not c['slow']]
        self.assertEqual(len(calls),8)
        first=json.loads(calls[0]['messages'][1]['content'])
        second=json.loads(calls[1]['messages'][1]['content'])
        self.assertEqual(first['resident_id'],'granny')
        self.assertEqual(second['resident_id'],'fu')
        self.assertNotEqual(first['private_memory'],second['private_memory'])
        self.assertEqual(second['neighbor_exchange']['heard_words'],'手里的活还没收好，你先坐一会儿。')
        self.assertNotIn(first['private_memory'],second['neighbor_exchange']['heard_words'])
        self.assertIn('fu',saved['people']['granny']['memory'][-1])
        self.assertEqual(set(next(e for e in saved['events'] if e['id']=='social:1:jing')['known']),{'granny','fu'})
        self.assertTrue(all(not p['diaries'] for p in saved['people'].values()))

    def test_same_checkpoint_does_not_repeat_paid_requests_or_memory(self):
        g=game(2,[report(1)]);self.world.sync('social_test',g);self.settle()
        before=copy.deepcopy(self.world.store.load('social_test'))
        self.world.sync('social_test',g);self.settle()
        self.assertEqual(len(self.gate.calls),8)
        self.assertEqual(before,self.world.store.load('social_test'))

    def test_dead_participant_does_not_speak_and_old_scene_not_public_next_morning(self):
        self.world.sync('social_test',game(2,[report(1)]));self.settle()
        g=game(3,[report(1),report(2,lost=[{'id':'fu'}])])
        for p in g['residents']:
            if p['id']=='fu':p.update(alive=False,lostOn=2)
        self.world.sync('social_test',g);self.settle()
        public=self.world.public(self.world.store.load('social_test'))
        self.assertEqual(len(public['social_scenes']),3)
        self.assertTrue(all(s['night']==2 and 'fu' not in s['speakers'] for s in public['social_scenes']))

    def test_next_day_transmission_keeps_actual_source_and_one_hop(self):
        self.world.sync('social_test',game(2,[report(1)]));self.settle()
        self.world.sync('social_test',game(3,[report(1),report(2)]));self.settle()
        w=self.world.store.load('social_test');event=next(e for e in w['events'] if e['id']=='social:1:jing')
        self.assertIn('a-qing',event['known']) # heard through fu
        self.assertEqual(event['known']['a-qing']['via'],'fu')
        self.assertNotIn('yue',event['known']) # two edges cannot pass in one morning
        self.assertEqual(event['known']['a-qing']['hop'],1)
