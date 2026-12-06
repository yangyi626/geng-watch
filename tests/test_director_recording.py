import hashlib
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest


SCRIPT=Path(__file__).resolve().parents[1]/'scripts/render_director_v7.py'
SPEC=importlib.util.spec_from_file_location('director_capture',SCRIPT)
capture=importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(capture)

def fixture_env():
    env=os.environ.copy()
    env.pop('GENG_GODOT',None)
    return env


class RecordingRetention(unittest.TestCase):
    def test_release_template_without_script_support_fails_before_capture(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)/'version';root.mkdir()
            binary=root/'Geng-Watch.x86_64'
            binary.write_text('#!/bin/sh\nprintf "%s\\n" "Godot release template"\n')
            binary.chmod(0o755)
            public=Path(directory)/'public'
            result=subprocess.run([sys.executable,str(SCRIPT),'--root',str(root),'--public',str(public),
                            '--routes','refused'],capture_output=True,text=True,timeout=10,env=fixture_env())
            self.assertNotEqual(result.returncode,0)
            state=json.loads((root/'status.json').read_text())
            self.assertEqual(state['routes']['refused']['status'],'failed')
            self.assertIn('cannot run --script',state['routes']['refused']['error'])
            self.assertFalse((public/'refused.mp4').exists())

    def test_new_run_cannot_replace_existing_version_status(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)/'version';root.mkdir()
            status=root/'status.json';status.write_text('original version evidence')
            public=Path(directory)/'public';public.mkdir()
            movie=public/'legacy.mp4';movie.write_bytes(b'original complete movie')
            result=subprocess.run([sys.executable,str(SCRIPT),'--root',str(root),'--public',str(public),'--routes','legacy'],capture_output=True,text=True,env=fixture_env())
            self.assertNotEqual(result.returncode,0)
            self.assertIn('already exists',result.stderr)
            self.assertEqual(status.read_text(),'original version evidence')
            self.assertEqual(movie.read_bytes(),b'original complete movie')

    def test_resume_retains_movie_without_a_verified_completion(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)/'version';root.mkdir()
            binary=root/'Geng-Watch.x86_64';binary.write_bytes(b'fixture')
            (root/'status.json').write_text(json.dumps({'binary_sha256':hashlib.sha256(binary.read_bytes()).hexdigest(),'routes':{'legacy':{'status':'rendering'}}}))
            public=Path(directory)/'public';public.mkdir()
            movie=public/'legacy.mp4';movie.write_bytes(b'original complete movie')
            result=subprocess.run([sys.executable,str(SCRIPT),'--root',str(root),'--public',str(public),'--routes','legacy','--resume'],capture_output=True,text=True,env=fixture_env())
            self.assertNotEqual(result.returncode,0)
            state=json.loads((root/'status.json').read_text())
            self.assertEqual(state['routes']['legacy']['status'],'failed')
            self.assertIn('Existing movie retained',state['routes']['legacy']['error'])
            self.assertEqual(movie.read_bytes(),b'original complete movie')

    def test_timeout_reclaims_a_renderers_child_process(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            child_file=root/'child.pid'
            fixture=root/'renderer.py'
            fixture.write_text('import pathlib, subprocess, sys, time\n'
                               'child=subprocess.Popen([sys.executable,"-c","import time; time.sleep(30)"])\n'
                               'pathlib.Path(sys.argv[1]).write_text(str(child.pid))\n'
                               'time.sleep(30)\n')
            try:
                with self.assertRaises(subprocess.TimeoutExpired):
                    capture.run_capture([sys.executable,str(fixture),str(child_file)],root,
                                        fixture_env(),root/'capture.log',.4)
                child=int(child_file.read_text())
                deadline=time.monotonic()+2
                while time.monotonic()<deadline:
                    status=Path('/proc')/str(child)/'stat'
                    if not status.exists() or status.read_text().split()[2]=='Z': break
                    time.sleep(.05)
                else: self.fail('Timed-out renderer left its child running')
            finally:
                if child_file.exists():
                    child=int(child_file.read_text())
                    try: os.kill(child,15)
                    except ProcessLookupError: pass


if __name__=='__main__':unittest.main()
