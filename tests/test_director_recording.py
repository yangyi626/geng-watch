import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT=Path(__file__).resolve().parents[1]/'scripts/render_director_v7.py'


class RecordingRetention(unittest.TestCase):
    def test_release_template_without_script_support_fails_before_capture(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)/'version';root.mkdir()
            binary=root/'Geng-Watch.x86_64'
            binary.write_text('#!/bin/sh\nprintf "%s\\n" "Godot release template"\n')
            binary.chmod(0o755)
            public=Path(directory)/'public'
            subprocess.run([sys.executable,str(SCRIPT),'--root',str(root),'--public',str(public),
                            '--routes','refused'],capture_output=True,text=True,timeout=10)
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
            result=subprocess.run([sys.executable,str(SCRIPT),'--root',str(root),'--public',str(public),'--routes','legacy'],capture_output=True,text=True)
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
            subprocess.run([sys.executable,str(SCRIPT),'--root',str(root),'--public',str(public),'--routes','legacy','--resume'],check=True,capture_output=True,text=True)
            state=json.loads((root/'status.json').read_text())
            self.assertEqual(state['routes']['legacy']['status'],'failed')
            self.assertIn('Existing movie retained',state['routes']['legacy']['error'])
            self.assertEqual(movie.read_bytes(),b'original complete movie')


if __name__=='__main__':unittest.main()
