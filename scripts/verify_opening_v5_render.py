#!/usr/bin/env python3
"""Server-only verification of v5 actual-game captures, stopping at consent."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(os.environ['GENG_RENDER_ROOT']).resolve()
PUBLIC = Path(os.environ['GENG_PREVIEW_ROOT']).resolve()


def command(args):
    return subprocess.run(args, capture_output=True, text=True, check=True)


def main():
    status = json.loads((ROOT / 'status.json').read_text())
    assert status['status'] == 'succeeded'
    assert status['binary_sha256'] == (ROOT / 'binary.sha256').read_text().strip()
    result = {'job_id': ROOT.name, 'binary_sha256': status['binary_sha256'], 'checks': status['checks'], 'variants': {}, 'passed': True}
    snapshots = ROOT / 'review-stills'
    snapshots.mkdir(exist_ok=True)
    for variant in ['full', 'skip']:
        movie = PUBLIC / (variant + '.mp4')
        meta = json.loads((PUBLIC / (variant + '.json')).read_text())
        assert meta['passed'] and meta['state_empty'] and meta['stop'] == 'consent options visible; no selection'
        assert hashlib.file_digest(movie.open('rb'), 'sha256').hexdigest() == meta['sha256']
        probe = json.loads(command(['ffprobe', '-v', 'error', '-show_streams', '-show_format', '-of', 'json', str(movie)]).stdout)
        video = next(s for s in probe['streams'] if s['codec_type'] == 'video')
        audio = next(s for s in probe['streams'] if s['codec_type'] == 'audio')
        assert (video['codec_name'], video['width'], video['height'], video['r_frame_rate']) == ('h264', 1280, 720, '24/1')
        assert audio['codec_name'] == 'aac'
        seconds = float(probe['format']['duration'])
        assert abs(seconds - meta['seconds']) < .6
        stats = command(['ffmpeg', '-hide_banner', '-i', str(movie), '-vn', '-af', 'volumedetect', '-f', 'null', '-']).stderr
        peak = float(re.search(r'max_volume: ([-\d.]+) dB', stats)[1])
        mean = float(re.search(r'mean_volume: ([-\d.]+) dB', stats)[1])
        assert peak < 0 and mean > -60
        pcm_hash = command(['ffmpeg', '-v', 'error', '-i', str(movie), '-map', '0:a:0', '-f', 'hash', '-hash', 'sha256', '-']).stdout.strip().split('=')[-1]
        markers = {x['step']: x['seconds'] for x in meta['markers']}
        assert all(s in markers for s in ['invitation','history_touch','handover-3','choice','choices-visible'])
        if variant == 'full':
            assert all(s in markers for s in ['history-0','history-1','history-2','history-3','handover-0','handover-1','handover-2','handover-4'])
            assert abs(markers['invitation']-markers['history-0']-24) < .1
            assert abs(markers['handover-0']-markers['history_touch']-2) < .1
            start = next(e['at'] for e in meta['audio_events'] if e['id'] == 'guqin_open')
            for id, when in [('guqin_tension',5),('drum_far',14),('drum_mid',19.5),('drum_near',22),('drum_hit',24)]:
                event = next(e for e in meta['audio_events'] if e['id'] == id)
                assert abs(event['at']-start-when) < .06, (id,event['at']-start)
            targets = [('history-0',2),('history-1',2),('history-2',1),('history-3',1.5),('invitation',2),('history_touch',1),('handover-2',4),('handover-3',4),('choices-visible',1)]
        else:
            targets = [('invitation',1),('handover-3',3),('choices-visible',1)]
        for step, offset in targets:
            command(['ffmpeg', '-y', '-v', 'error', '-ss', str(markers[step]+offset), '-i', str(movie), '-frames:v', '1', '-vf', 'scale=640:-2', '-q:v', '3', str(snapshots/(variant+'-'+step+'.jpg'))])
        # Inspect decoded video pixels before touch; no scene/background may leak.
        black_samples = []
        for step in (['history-0','history-1','history-2','history-3','invitation'] if variant == 'full' else ['invitation']):
            raw = subprocess.check_output(['ffmpeg','-v','error','-ss',str(markers[step]+1.5),'-i',str(movie),'-frames:v','1','-vf','scale=640:360','-pix_fmt','rgb24','-f','rawvideo','-'])
            samples = [max(raw[(int(y*360)*640+int(x*640))*3:(int(y*360)*640+int(x*640))*3+3]) for y in [.05,.25,.5,.75] for x in [.03,.14,.86,.97]]
            assert max(samples) <= 5, (step,max(samples))
            black_samples.append({'step':step,'maximum_margin_pixel':max(samples)})
        result['variants'][variant] = dict(seconds=seconds,bytes=movie.stat().st_size,sha256=meta['sha256'],audio_pcm_sha256=pcm_hash,peak_db=peak,mean_db=mean,codec='H264/AAC',width=1280,height=720,fps=24,stop=meta['stop'],black_frames=black_samples,passed=True)
    data = json.dumps(result,ensure_ascii=False,indent=2)+'\n'
    (ROOT/'validation.json').write_text(data)
    (PUBLIC/'validation.json').write_text(data)
    print(data)


if __name__ == '__main__':
    main()
