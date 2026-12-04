#!/usr/bin/env python3
"""Verify server-side actual-game recordings; never transfers movie files."""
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
    assert status['status'] == 'succeeded', status['status']
    assert status['binary_sha256'] == (ROOT / 'binary.sha256').read_text().strip()
    result = {'job_id': ROOT.name, 'binary_sha256': status['binary_sha256'], 'checks': status['checks'], 'variants': {}, 'passed': True}
    snapshots = ROOT / 'review-stills'
    snapshots.mkdir(exist_ok=True)
    for variant, trust in [('quiet', 72), ('alarm', 67), ('refuse', 70)]:
        file = PUBLIC / (variant + '.mp4')
        meta = json.loads((PUBLIC / (variant + '.json')).read_text())
        assert meta['passed'] and meta['first_night_trust'] == trust
        assert hashlib.file_digest(file.open('rb'), 'sha256').hexdigest() == meta['sha256']
        probe = json.loads(command(['ffprobe', '-v', 'error', '-show_streams', '-show_format', '-of', 'json', str(file)]).stdout)
        video = next(s for s in probe['streams'] if s['codec_type'] == 'video')
        audio = next(s for s in probe['streams'] if s['codec_type'] == 'audio')
        assert (video['codec_name'], video['width'], video['height'], video['r_frame_rate']) == ('h264', 1280, 720, '24/1')
        assert audio['codec_name'] == 'aac'
        seconds = float(probe['format']['duration'])
        assert abs(seconds - meta['seconds']) < .6
        stats = command(['ffmpeg', '-hide_banner', '-i', str(file), '-vn', '-af', 'volumedetect', '-f', 'null', '-']).stderr
        peak = float(re.search(r'max_volume: ([-\d.]+) dB', stats)[1])
        mean = float(re.search(r'mean_volume: ([-\d.]+) dB', stats)[1])
        assert peak < 0 and mean > -60, (variant, peak, mean)
        pcm_hash = command(['ffmpeg', '-v', 'error', '-i', str(file), '-map', '0:a:0', '-f', 'hash', '-hash', 'sha256', '-']).stdout.strip().split('=')[-1]
        markers = {x['step']: x['seconds'] for x in meta['markers']}
        required = ['handover-3', 'choice', 'refuse'] if variant == 'refuse' else ['handover-3','choice','listen-1','listen-2','listen-3','listen-4','report','stone','gate2']
        assert all(step in markers for step in required), variant
        if variant == 'quiet':
            assert all(step in markers for step in ['history-0','history-1','history-2','history-3','handover-0','handover-1','handover-2','dawnrise'])
        elif variant == 'alarm':
            assert 'long' in markers
        shots = [('refuse', 11)] if variant == 'refuse' else ([('title',1),('handover-2',5),('handover-3',4),('choice',10),('listen-4',2),('report',2)] if variant == 'quiet' else [('long',4),('report',2)])
        for step, offset in shots:
            target = snapshots / f'{variant}-{step}.jpg'
            command(['ffmpeg', '-y', '-v', 'error', '-ss', str(markers[step] + offset), '-i', str(file), '-frames:v', '1', '-vf', 'scale=640:-2', '-q:v', '3', str(target)])
        result['variants'][variant] = {'seconds': seconds, 'bytes': file.stat().st_size, 'sha256': meta['sha256'], 'audio_pcm_sha256': pcm_hash, 'peak_db': peak, 'mean_db': mean, 'first_night_trust': trust, 'codec': 'H264/AAC', 'width': 1280, 'height': 720, 'fps': 24, 'chapters': len(meta['markers']), 'passed': True}
    output = json.dumps(result, ensure_ascii=False, indent=2) + '\n'
    (ROOT / 'validation.json').write_text(output)
    (PUBLIC / 'validation.json').write_text(output)
    print(output)


if __name__ == '__main__':
    main()
