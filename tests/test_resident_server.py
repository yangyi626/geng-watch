import concurrent.futures
import copy
import importlib.util
import json
from pathlib import Path
import threading
import time
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location('resident_server',ROOT/'scripts/resident_server.py')
resident = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(resident)


class ResidentProtocolTests(unittest.TestCase):
    def setUp(self):
        self.policy = resident.ResidentPolicy()
        self.request = {'request_id':'test-resident-1','actor_id':'granny','street':'well_lane','night':1,
                        'residents':[dict(person,alive=True) for person in self.policy.roster.values()],
                        'last_night_trace':{'alarm':False,'rescue':False,'hesitated':True,'lost':[]},
                        'blackboard':{'active_items':{},'observations':[]}}

    def test_all_authored_fallbacks_fit_the_character_contract(self):
        for actor in self.policy.actors.values():
            for trace in [{'lost':[]},{'lost':['井边婆婆']},{'lost':[],'hesitated':True},
                          {'lost':[],'alarm':True},{'lost':[],'dead_ids':['lin-cheng']}]:
                with self.subTest(actor=actor['id'],trace=trace):
                    reply = self.policy.fallback({'actor':actor,'request_id':'fixture',
                                                  'last_night_trace':trace})
                    self.assertTrue(resident.valid_text(reply['text'],actor['name']))

    def test_old_losses_remain_known_after_last_night_was_quiet(self):
        self.request.update(actor_id='lin',street='east_wharf',night=7)
        self.request['last_night_trace'] = {'lost':[],'alarm':False,'hesitated':False}
        next(person for person in self.request['residents'] if person['id']=='lin-cheng')['alive'] = False
        context = self.policy.context(self.request)
        self.assertIn('lin-cheng',context['last_night_trace']['dead_ids'])
        self.assertFalse(next(person for person in context['households'] if person['id']=='lin-cheng')['alive'])
        text = self.policy.fallback(context)['text']
        self.assertIn('再也等不来林成',text)
        self.assertNotIn('船还没露头',text)

    def test_dead_linked_resident_prevents_primary_and_ambient_speakers(self):
        for actor in ['granny','quiet_child']:
            request = copy.deepcopy(self.request)
            request['actor_id'] = actor
            next(person for person in request['residents'] if person['id']=='granny')['alive'] = False
            with self.assertRaises(resident.ProtocolError): self.policy.context(request)

    def test_bystanders_require_current_day_same_street_affinity_and_life(self):
        self.request['blackboard']['observations'] = [
            {'actor_id':'a-qing','street':'well_lane','night':1,'action':'把药包放在井圈上'},
            {'actor_id':'a-qing','street':'east_wharf','night':1,'action':'走过码头'},
            {'actor_id':'a-qing','street':'well_lane','night':0,'action':'昨日路过'},
            {'actor_id':'lin','street':'well_lane','night':1,'action':'路过井边'}]
        context = self.policy.context(self.request)
        self.assertEqual(context['bystanders'],[{'name':'阿青','action':'把药包放在井圈上'}])
        next(person for person in self.request['residents'] if person['id']=='a-qing')['alive'] = False
        self.assertEqual(self.policy.context(self.request)['bystanders'],[])

    def test_authored_reply_uses_a_real_bystander_observation(self):
        self.request['blackboard']['observations'] = [
            {'actor_id':'a-qing','street':'well_lane','night':1,'action':'把药包放在井圈上'}]
        text = self.policy.fallback(self.policy.context(self.request))['text']
        self.assertIn('方才见过阿青',text)
        self.assertTrue(resident.valid_text(text,'井边婆婆'))

    def test_corrupt_rosters_and_trace_types_are_rejected(self):
        for key, value in [('residents',[]),('night',True),('last_night_trace',{'alarm':'false'})]:
            request = dict(self.request)
            request[key] = value
            with self.subTest(key=key), self.assertRaises(resident.ProtocolError): self.policy.context(request)
        request = copy.deepcopy(self.request)
        request['residents'][0]['alive'] = 'true'
        with self.assertRaises(resident.ProtocolError): self.policy.context(request)

    def test_unknown_actor_or_other_street_cannot_request_a_model(self):
        for patch_value in [{'actor_id':'unknown'},{'actor_id':{}},{'street':'east_wharf'}]:
            with self.assertRaises(resident.ProtocolError): self.policy.context(dict(self.request,**patch_value))

    def test_valid_model_reply_only_returns_text_and_fixed_identity(self):
        service = resident.ResidentService(self.policy,api_key='fixture-key')
        text = self.policy.actors['granny']['offline_text']
        with patch.object(service,'generate',return_value=text): reply = service.reply(self.request)
        self.assertEqual(reply['source'],'llm')
        self.assertEqual(reply['actor_id'],'granny')
        self.assertEqual(set(reply),{'request_id','actor_id','text','source'})

    def test_rejected_model_words_name_prefix_and_timeout_fall_back(self):
        text = self.policy.actors['granny']['offline_text']
        for bad in ['安全'+text,'井边婆婆：'+text,'AI '+text,'短句']:
            service = resident.ResidentService(self.policy,api_key='fixture-key')
            with patch.object(service,'generate',return_value=bad): reply = service.reply(self.request)
            self.assertEqual(reply['source'],'authored')
        service = resident.ResidentService(self.policy,api_key='fixture-key')
        with patch.object(service,'generate',side_effect=TimeoutError):
            self.assertEqual(service.reply(self.request)['source'],'authored')

    def test_empty_key_is_explicitly_offline_even_with_a_configured_environment(self):
        with patch.dict('os.environ',{'OPENAI_NEXT_API_KEY':'must-not-be-used'}):
            service = resident.ResidentService(self.policy,api_key='')
            with patch.object(service,'generate') as generate:
                self.assertEqual(service.reply(self.request)['source'],'authored')
                generate.assert_not_called()

    def test_duplicate_and_concurrent_identity_never_repeat_the_upstream_call(self):
        service = resident.ResidentService(self.policy,api_key='fixture-key')
        text = self.policy.actors['granny']['offline_text']
        def generate(_context):
            time.sleep(.08)
            return text
        with patch.object(service,'generate',side_effect=generate) as model:
            with concurrent.futures.ThreadPoolExecutor(max_workers=8) as workers:
                replies = list(workers.map(lambda _:service.reply(self.request),range(8)))
            self.assertEqual(model.call_count,1)
            self.assertTrue(all(reply==replies[0] for reply in replies))
            service.reply(self.request)
            self.assertEqual(model.call_count,1)

    def test_same_identity_cannot_be_reused_for_different_story_state(self):
        service = resident.ResidentService(self.policy,api_key='')
        service.reply(self.request)
        changed = copy.deepcopy(self.request)
        changed['last_night_trace']['alarm'] = True
        with self.assertRaises(resident.ProtocolError): service.reply(changed)

    def test_http_origin_and_body_limits_block_requests_before_the_model(self):
        from http.server import ThreadingHTTPServer
        import urllib.request
        import urllib.error
        service = resident.ResidentService(self.policy,api_key='')
        server = ThreadingHTTPServer(('127.0.0.1',0),resident.make_handler(service,{'http://127.0.0.1:8060'}))
        thread = threading.Thread(target=server.serve_forever,daemon=True)
        thread.start()
        try:
            url = 'http://127.0.0.1:'+str(server.server_port)+'/interact'
            body = json.dumps(self.request).encode()
            request = urllib.request.Request(url,body,{'Content-Type':'application/json','Origin':'https://foreign.invalid'})
            with self.assertRaises(urllib.error.HTTPError) as rejection: urllib.request.urlopen(request,timeout=3)
            self.assertEqual(rejection.exception.code,403)
            request = urllib.request.Request(url,b'x'*65537,{'Content-Type':'application/json'})
            with self.assertRaises(urllib.error.HTTPError) as rejection: urllib.request.urlopen(request,timeout=3)
            self.assertEqual(rejection.exception.code,400)
            request = urllib.request.Request(url,body,{'Content-Type':'application/json','Origin':'http://127.0.0.1:8060'})
            with urllib.request.urlopen(request,timeout=3) as response:
                self.assertEqual(response.headers['Access-Control-Allow-Origin'],'http://127.0.0.1:8060')
                self.assertEqual(json.loads(response.read())['source'],'authored')
        finally:
            server.shutdown()
            server.server_close()
            thread.join(timeout=3)


if __name__=='__main__': unittest.main()
