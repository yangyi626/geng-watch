#!/usr/bin/env python3
"""On the authorized renderer: verify, record actual game, and publish only final movies.

Environment: GENG_RENDER_ROOT points to an isolated uploaded task directory;
GENG_PREVIEW_ROOT points to a prepared public static directory. No credentials.
"""
from pathlib import Path
import datetime
import hashlib
import json
import os
import subprocess
import time
import zipfile

ROOT=Path(os.environ['GENG_RENDER_ROOT']).resolve()
PUBLIC=Path(os.environ['GENG_PREVIEW_ROOT']).resolve()
JOB=ROOT.name
status={'job_id':JOB,'status':'running','started_at':datetime.datetime.now(datetime.timezone.utc).isoformat(),'pid':os.getpid(),'variants':{}}

def checkpoint():
    status['verified_at']=datetime.datetime.now(datetime.timezone.utc).isoformat()
    p=ROOT/'status.json';temporary=p.with_suffix('.tmp')
    temporary.write_text(json.dumps(status,ensure_ascii=False,indent=2));temporary.replace(p)

def run(command,log,env=None,timeout=1200):
    with (ROOT/log).open('w') as handle:
        subprocess.run(command,cwd=ROOT,env=env,stdout=handle,stderr=subprocess.STDOUT,timeout=timeout,check=True)

def result(log):
    return next(json.loads(x) for x in reversed((ROOT/log).read_text().splitlines()) if x.startswith('{"') and 'suite' in x)

checkpoint()
try:
    exe=ROOT/'game/Geng-Watch.x86_64'
    if (ROOT/'binary.sha256').exists():
        expected=(ROOT/'binary.sha256').read_text().strip()
        assert hashlib.file_digest(exe.open('rb'),'sha256').hexdigest()==expected
    else:
        archive=ROOT/'game.zip'
        expected=(ROOT/'game.sha256').read_text().strip()
        assert hashlib.file_digest(archive.open('rb'),'sha256').hexdigest()==expected
        with zipfile.ZipFile(archive) as package:package.extractall(ROOT/'game')
    exe.chmod(0o755)
    status['binary_sha256']=hashlib.file_digest(exe.open('rb'),'sha256').hexdigest()
    env=os.environ.copy();env['GODOT_SILENCE_ROOT_WARNING']='1'
    env['XDG_DATA_HOME']=str(ROOT/'geng-godot-test-checks')
    transitions=(ROOT/'scene_transitions.gd').exists()
    v5=(ROOT/'opening_v5.gd').exists()
    v3=(ROOT/'opening_v3.gd').exists()
    test=ROOT/('scene_transitions.gd' if transitions else ('opening_v5.gd' if v5 else ('opening_v3.gd' if v3 else 'opening_v1.gd')))
    run([str(exe),'--headless','--script',str(test)],'checks.log',env,timeout=120)
    status['checks']=result('checks.log');assert status['checks']['passed'];checkpoint()
    if not v5 and not v3 and (ROOT/'opening_2d.gd').exists():
        run([str(exe),'--headless','--script',str(ROOT/'opening_2d.gd')],'scene-audit.log',env,timeout=120)
        status['scene_audit']=result('scene-audit.log');assert status['scene_audit']['passed'];checkpoint()
    PUBLIC.mkdir(parents=True,exist_ok=True)
    variants=['transition'] if transitions else (['full','skip'] if v5 else (['quiet','alarm','refuse'] if v3 else ['quiet','alarm','refuse','return']))
    for variant in variants:
        info={'status':'rendering'};status['variants'][variant]=info;checkpoint()
        env['XDG_DATA_HOME']=str(ROOT/('geng-godot-test-record-'+variant))
        env['GENG_OPENING_VARIANT']=variant
        env['GENG_OPENING_RECORD_META']=str(ROOT/(variant+'.json'))
        if transitions: env['GENG_FRAME_TELEMETRY']='1'
        raw=ROOT/(variant+'.avi')
        started=time.monotonic()
        run(['xvfb-run','-a','-s','-screen 0 1280x720x24',str(exe),'--audio-driver','Dummy','--fixed-fps','24','--write-movie',str(raw),'--script',str(ROOT/'opening_record.gd')],variant+'-render.log',env,timeout=3600)
        meta=json.loads((ROOT/(variant+'.json')).read_text());assert meta['passed']
        meta['render_wall_seconds']=time.monotonic()-started
        if transitions:
            live_env=env.copy()
            live_env['XDG_DATA_HOME']=str(ROOT/'geng-godot-test-realtime')
            live_env['GENG_OPENING_RECORD_META']=str(ROOT/'realtime.json')
            run(['xvfb-run','-a','-s','-screen 0 1280x720x24',str(exe),'--audio-driver','Dummy','--max-fps','60','--script',str(ROOT/'opening_record.gd')],'realtime.log',live_env,timeout=240)
            live=json.loads((ROOT/'realtime.json').read_text());assert live['passed']
            status['realtime']=live.get('timing',{});checkpoint()
        temporary=PUBLIC/(variant+'.tmp.mp4');target=PUBLIC/(variant+'.mp4')
        run(['ffmpeg','-y','-v','error','-i',str(raw),'-c:v','libx264','-threads','4','-preset','fast','-crf','20','-pix_fmt','yuv420p','-c:a','aac','-b:a','160k','-movflags','+faststart',str(temporary)],variant+'-encode.log')
        run(['ffmpeg','-v','error','-i',str(temporary),'-f','null','-'],variant+'-decode.log')
        temporary.replace(target)
        meta['bytes']=target.stat().st_size
        meta['sha256']=hashlib.file_digest(target.open('rb'),'sha256').hexdigest()
        info.update(status='succeeded',**meta)
        (PUBLIC/(variant+'.json')).write_text(json.dumps(meta,ensure_ascii=False,indent=2))
        checkpoint()
    status['status']='succeeded'
except Exception as error:
    status['status']='failed';status['error']=str(error)
    raise
finally:
    checkpoint()
