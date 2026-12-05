#!/usr/bin/env python3
"""Run on the user's 8-core renderer. Full, fixed-step game movies, no cuts."""
from pathlib import Path
import argparse
import concurrent.futures
import datetime
import hashlib
import json
import os
import subprocess
import time
import threading


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--public', type=Path, required=True)
    parser.add_argument('--pilot', action='store_true')
    parser.add_argument('--routes', nargs='*', default=['legacy','hearth','unfinished','mute','empty','abandoned','refused'])
    parser.add_argument('--resume',action='store_true')
    parser.add_argument('--jobs',type=int,default=3)
    parser.add_argument('--godot',type=Path,default=os.environ.get('GENG_GODOT'),
                        help='Godot 4.7 editor for external capture scripts and the exported game pack')
    args = parser.parse_args()
    root, public = args.root.resolve(), args.public.resolve()
    public.mkdir(parents=True, exist_ok=True)
    status_file = root/('pilot-status.json' if args.pilot else 'status.json')
    if status_file.exists() and not args.resume:
        raise RuntimeError('This capture version already exists. Use a new version directory, or --resume to retain verified movies.')
    binary_sha=hashlib.file_digest((root/'Geng-Watch.x86_64').open('rb'),'sha256').hexdigest()
    status = dict(status='running', started_at=datetime.datetime.now(datetime.timezone.utc).isoformat(), pid=os.getpid(), binary_sha256=binary_sha, routes={})
    if args.resume and status_file.exists():
        previous=json.loads(status_file.read_text())
        if previous['binary_sha256']!=binary_sha:raise RuntimeError('Resume requires the same game binary')
        status.update(previous)
        status.update(status='running',pid=os.getpid(),resumed_at=datetime.datetime.now(datetime.timezone.utc).isoformat())
    status_lock = threading.Lock()

    def checkpoint():
        with status_lock:
            temporary = status_file.with_suffix('.tmp')
            temporary.write_text(json.dumps(status, ensure_ascii=False, indent=2)+'\n')
            temporary.replace(status_file)

    def run(command, log, env, timeout=7200):
        with (root/log).open('w') as stream:
            subprocess.run(command, cwd=root, env=env, stdout=stream, stderr=stream, check=True, timeout=timeout)

    def record(route):
        variant = 'pilot' if args.pilot else route
        meta = root/(variant+'.json')
        raw = root/(variant+'.avi')
        movie = public/(variant+'.mp4')
        old=status['routes'].get(variant,{})
        if args.resume and old.get('status')=='recorded' and movie.exists() and meta.exists():
            assert hashlib.file_digest(movie.open('rb'),'sha256').hexdigest()==old['sha256']
            return old
        if movie.exists():
            raise RuntimeError('Existing movie retained: '+str(movie)+'. Choose a new version directory; finished versions must never be overwritten.')
        if args.resume and raw.exists():
            history=root/'interrupted-captures'
            history.mkdir(exist_ok=True)
            label=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d-%H%M%S')
            for evidence in [raw,meta,root/(variant+'-render.log')]:
                if evidence.exists():evidence.replace(history/(label+'-'+evidence.name))
            status.setdefault('interruptions',[]).append(dict(route=variant,observed_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),reason='Prior capture process no longer exists; no successful completion metadata. Keep partial evidence and restart full route.'))
        info = dict(status='rendering', started_at=datetime.datetime.now(datetime.timezone.utc).isoformat())
        status['routes'][variant] = info
        checkpoint()
        env = os.environ.copy()
        env.update(XDG_DATA_HOME=str(root/('geng-godot-test-'+variant)), GENG_DIRECTOR_ROUTE=route, GENG_DIRECTOR_META=str(meta), GENG_DIRECTOR_DRIVER=str(root/'director_driver.gd'), GODOT_SILENCE_ROOT_WARNING='1', LP_NUM_THREADS='4', OMP_NUM_THREADS='2')
        if args.pilot: env['GENG_DIRECTOR_PILOT']='1'
        binary = root/'Geng-Watch.x86_64'
        engine = args.godot or binary
        help_text = subprocess.check_output([str(engine),'--help'],text=True,timeout=15,env=env)
        if '--script' not in help_text:
            raise RuntimeError('This release template cannot run --script. Supply --godot /path/to/Godot4.7-editor; it will load the exported game pack.')
        launch = [str(engine)]
        if args.godot:
            version = subprocess.check_output([str(engine),'--version'],text=True,timeout=15,env=env).strip()
            if not version.startswith('4.7.stable.'):
                raise RuntimeError('Capture requires the Godot 4.7 stable editor')
            launch += ['--main-pack',str(binary)]
            info['capture_engine'] = version
        begun = time.monotonic()
        run(['xvfb-run','-a','-s','-screen 0 1280x720x24',*launch,'--audio-driver','Dummy','--fixed-fps','24','--write-movie',str(raw),'--script',str(root/'director_record.gd')],variant+'-render.log',env)
        data = json.loads(meta.read_text())
        if not data['passed']: raise RuntimeError(variant+' route failed')
        info.update(status='encoding', simulation_seconds=data['seconds'], render_wall_seconds=time.monotonic()-begun)
        checkpoint()
        temporary = public/(variant+'.tmp.mp4')
        run(['ffmpeg','-y','-v','error','-threads','2','-i',str(raw),'-c:v','libx264','-threads','2','-preset','fast','-crf','19','-pix_fmt','yuv420p','-c:a','aac','-b:a','160k','-movflags','+faststart',str(temporary)],variant+'-encode.log',env)
        run(['ffmpeg','-v','error','-threads','2','-i',str(temporary),'-f','null','-'],variant+'-decode.log',env)
        temporary.replace(movie)
        info.update(status='recorded', bytes=movie.stat().st_size, sha256=hashlib.file_digest(movie.open('rb'),'sha256').hexdigest(), ending=data['ending'], completed_at=datetime.datetime.now(datetime.timezone.utc).isoformat())
        # Keep one raw pilot for reproduction; the finished full movies have
        # continuous PTS and retained game telemetry and do not need huge AVIs.
        if not args.pilot: raw.unlink()
        checkpoint()
        return info

    checkpoint()
    try:
        if args.pilot:
            record('legacy')
        else:
            # Three independent captures fit the user's8-core/16GB host. Every
            # output frame is saved even when wall-clock capture slows down.
            with concurrent.futures.ThreadPoolExecutor(max_workers=max(1,min(3,args.jobs))) as pool:
                futures = {pool.submit(record, route):route for route in args.routes}
                for future in concurrent.futures.as_completed(futures):
                    route = futures[future]
                    try: future.result()
                    except Exception as error:
                        status['routes'][route].update(status='failed', error=str(error))
                        checkpoint()
        status['status'] = 'recorded' if all(x['status']=='recorded' for x in status['routes'].values()) else 'failed'
    except Exception as error:
        status.update(status='failed', error=str(error))
        raise
    finally:
        checkpoint()


if __name__ == '__main__':
    main()
