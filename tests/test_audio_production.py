import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('audio_production', Path(__file__).resolve().parents[1] / 'scripts/produce_audio.py')
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class AudioTaskRecovery(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        self.private = self.root / '.local/media'
        self.plan = self.root / 'plan.json'
        self.plan.write_text(json.dumps({'project':'geng-watch', 'jobs':[{'name':'effect-test', 'provider':'elevenlabs', 'purpose':'test recovery', 'payload':{'model_id':'eleven_text_to_sound_v3', 'text':'wooden oar', 'duration_seconds':6, 'prompt_influence':.65, 'loop':False}}]}))
        self.calls = []
        self.post_response = {'data':{'task_id':'task_fixture'}}
        self.query_response = {'data':{'status':'failed', 'error':{'message':'fixture failure'}}}
        self.real_run = subprocess.run
        self.patches = [patch.object(MODULE,'ROOT',self.root), patch.object(MODULE,'PRIVATE',self.private), patch.object(MODULE,'PLAN',self.plan), patch.object(MODULE,'credentials',return_value='test-key'), patch.object(MODULE,'record'), patch.object(MODULE.subprocess,'run',side_effect=self.transport)]
        for item in self.patches: item.start()

    def tearDown(self):
        for item in reversed(self.patches): item.stop()
        self.temporary.cleanup()

    def transport(self, command, **kwargs):
        if command[0] != 'curl': return self.real_run(command, **kwargs)
        self.calls.append(command)
        destination = Path(command[command.index('--output')+1])
        destination.write_text(json.dumps(self.post_response if '--request' in command else self.query_response))
        return subprocess.CompletedProcess(command, 0, stdout='200', stderr='')

    def test_created_task_has_durable_id_and_no_second_post(self):
        created = MODULE.submit('effect-test','')
        self.assertEqual(created['task_id'],'task_fixture')
        with self.assertRaises(MODULE.AudioProductionError): MODULE.submit('effect-test','')
        self.assertEqual(len(self.calls),1)
        stored = json.loads((self.private/'audio-jobs/effect-test.json').read_text())
        self.assertEqual(stored['status'],'submitted')

    def test_missing_id_preserves_unknown_identity(self):
        self.post_response = {'data':{}}
        with self.assertRaises(MODULE.AudioProductionError): MODULE.submit('effect-test','')
        with self.assertRaises(MODULE.AudioProductionError): MODULE.submit('effect-test','')
        self.assertEqual(len(self.calls),1)
        self.assertEqual(json.loads((self.private/'audio-jobs/effect-test.json').read_text())['status'],'unknown')

    def test_terminal_failure_is_queried_without_new_generation(self):
        MODULE.submit('effect-test','')
        with self.assertRaises(MODULE.AudioProductionError): MODULE.fetch('effect-test','')
        self.assertEqual(len(self.calls),2)
        self.assertEqual(sum('--request' in command for command in self.calls),1)
        self.assertEqual(json.loads((self.private/'audio-jobs/effect-test.json').read_text())['status'],'failed')

    def test_unrecognized_query_does_not_create_replacement(self):
        MODULE.submit('effect-test','')
        self.query_response = {'data':{}}
        with self.assertRaises(MODULE.AudioProductionError): MODULE.fetch('effect-test','')
        self.assertEqual(sum('--request' in command for command in self.calls),1)


if __name__ == '__main__': unittest.main()
