#!/usr/bin/env python3
"""Audit real server rendering speed separately from output cadence and A/V clocks."""
from pathlib import Path
import array
import hashlib
import json
import math
import os
import statistics
import subprocess

ROOT = Path(os.environ['GENG_RENDER_ROOT']).resolve()
PUBLIC = Path(os.environ['GENG_PREVIEW_ROOT']).resolve()


def run(args):
    return subprocess.run(args, check=True, capture_output=True, text=True)


def percentile(values, fraction):
    values = sorted(values)
    return values[min(len(values)-1, int((len(values)-1)*fraction))]


def timing_summary(meta, frames):
    intervals = [x['wall_frame_ms'] for x in frames[2:]]
    heavy = [x['wall_frame_ms'] for x in frames if x['step'] == 'handover']
    return dict(**meta['timing'], p50_frame_ms=statistics.median(intervals),
                p95_frame_ms=percentile(intervals,.95), p99_frame_ms=percentile(intervals,.99),
                percent_frames_over_41ms=100*sum(x > 1000/24 for x in intervals)/len(intervals),
                handover_p95_frame_ms=percentile(heavy,.95))


def transition_summary(frames, stage):
    samples = [x for x in frames if x['step'] == 'handover' and x['stage'] == stage and x['stage_age'] <= 1.25]
    progress = [x['picture_alpha'] for x in samples]
    partial = [x for x in samples if 0 < x['picture_alpha'] < 1]
    assert len(partial) >= 24, (stage,'too few rendered intermediate images',len(partial))
    assert all(b >= a for a,b in zip(progress,progress[1:])), (stage,'non-monotonic fade')
    assert max(b-a for a,b in zip(progress,progress[1:])) < .08, (stage,'picture cut')
    assert all(not x['speech'] for x in samples if x['stage_age'] < 1.2-.001), (stage,'voice interrupts image transition')
    half = min(samples,key=lambda x: abs(x['stage_age']-.6))
    outgoing = 'sea_db' if stage == 2 else 'harbor_db'
    incoming = 'harbor_db' if stage == 2 else 'sea_db'
    # The new harbor has -10dB and tower has -14dB; equal-power midpoint is-3dB.
    target = -10 if stage == 2 else -14
    assert abs(half[incoming]-(target-3.0103)) < .5, (stage,'sound does not follow picture',half)
    return {'stage':stage,'intermediate_frames':len(partial),
            'fade_sample_first_seconds':partial[0]['simulation_seconds'],
            'fade_sample_last_seconds':partial[-1]['simulation_seconds'],
            'halfway_picture_alpha':half['picture_alpha'],'halfway_old_db':half[outgoing],
            'halfway_new_db':half[incoming],
            'samples':[{k:x[k] for k in ['simulation_seconds','stage_age','picture_alpha','sea_db','harbor_db','oar_db','speech']} for x in samples]}


def main():
    status = json.loads((ROOT/'status.json').read_text())
    assert status['status'] == 'succeeded', status.get('error',status['status'])
    movie = PUBLIC/'transition.mp4'
    meta = json.loads((PUBLIC/'transition.json').read_text())
    frames = json.loads((ROOT/'transition.json.frames.json').read_text())
    live_meta = json.loads((ROOT/'realtime.json').read_text())
    live_frames = json.loads((ROOT/'realtime.json.frames.json').read_text())
    assert meta['passed'] and live_meta['passed']
    assert hashlib.file_digest(movie.open('rb'),'sha256').hexdigest() == meta['sha256']
    assert status['binary_sha256'] == (ROOT/'binary.sha256').read_text().strip()
    probe = json.loads(run(['ffprobe','-v','error','-count_frames','-show_streams','-show_format','-of','json',str(movie)]).stdout)
    video = next(s for s in probe['streams'] if s['codec_type']=='video')
    audio = next(s for s in probe['streams'] if s['codec_type']=='audio')
    assert (video['width'],video['height'],video['r_frame_rate'],video['avg_frame_rate']) == (1280,720,'24/1','24/1')
    timestamps = json.loads(run(['ffprobe','-v','error','-select_streams','v:0','-show_entries','frame=best_effort_timestamp_time','-of','json',str(movie)]).stdout)['frames']
    pts = [float(x['best_effort_timestamp_time']) for x in timestamps]
    deltas = [b-a for a,b in zip(pts,pts[1:])]
    assert all(abs(x-1/24) < .000003 for x in deltas), 'irregular presentation timestamps'
    assert len(pts) == int(video['nb_read_frames'])
    checksums = run(['ffmpeg','-v','error','-i',str(movie),'-map','0:v:0','-vf','scale=320:180','-f','framemd5','-']).stdout
    hashes = [x.split(',')[-1].strip() for x in checksums.splitlines() if x and not x.startswith('#')]
    transitions = [transition_summary(frames,stage) for stage in [2,3]]
    markers = {x['step']:x['seconds'] for x in meta['markers']}
    snapshots = ROOT/'review-stills'
    snapshots.mkdir(exist_ok=True)
    unique = []
    for stage in [2,3]:
        begin = markers['handover-'+str(stage)]
        segment = hashes[round(begin*24):round((begin+1.2)*24)]
        count = len(set(segment))
        assert count >= len(segment)-1, (stage,'repeated images during fade')
        unique.append(dict(stage=stage,frames=len(segment),unique_frames=count))
        for elapsed in [0,.25,.5,.75,1,1.25]:
            target = snapshots/('stage%d-%04d.jpg'%(stage,elapsed*1000))
            run(['ffmpeg','-y','-v','error','-ss',str(max(0,begin+elapsed)),'-i',str(movie),'-frames:v','1','-vf','scale=640:360','-q:v','3',str(target)])
        clip = ROOT/('stage%d.mp4'%stage)
        run(['ffmpeg','-y','-v','error','-ss',str(begin-.5),'-i',str(movie),'-t','3.5','-c:v','libx264','-preset','fast','-crf','18','-c:a','aac','-b:a','160k','-movflags','+faststart',str(clip)])
    # Measure original stereo channels; ffmpeg's default stereo-to-mono matrix
    # adds3dB to a centered signal and is not the video's stored peak level.
    pcm = subprocess.check_output(['ffmpeg','-v','error','-i',str(movie),'-map','0:a:0','-ar','8000','-f','f32le','-'])
    values = array.array('f'); values.frombytes(pcm)
    rms_db = 20*math.log10(max(1e-9,math.sqrt(sum(x*x for x in values)/len(values))))
    peak_db = 20*math.log10(max(1e-9,max(abs(x) for x in values)))
    assert rms_db > -60 and peak_db < 0
    # Packetized AAC may extend the file tail by a codec frame; compare clocks
    # independently of the wall time spent rendering the movie.
    a_duration = float(audio['duration'])
    v_duration = float(video['duration'])
    assert abs(a_duration-v_duration) < .12
    offsets = [x['simulation_seconds']-x['audio_clock'] for x in frames if x['step']=='handover']
    assert max(offsets)-min(offsets) < .05, 'game and sound clocks drift'
    result = dict(job_id=ROOT.name,host='49.0.203.127',binary_sha256=status['binary_sha256'],
        recorded=timing_summary(meta,frames),realtime=timing_summary(live_meta,live_frames),
        output=dict(codec=video['codec_name'],audio_codec=audio['codec_name'],width=1280,height=720,
            fps=24,decoded_frames=len(pts),seconds=v_duration,audio_seconds=a_duration,
            av_end_delta_seconds=a_duration-v_duration,max_frame_pts_error_seconds=max(abs(x-1/24) for x in deltas),
            audio_rms_dbfs=rms_db,audio_peak_dbfs=peak_db,sha256=meta['sha256']),
        transitions=transitions,decoded_transition_frames=unique,
        sound_clock_offset_range_seconds=[min(offsets),max(offsets)],passed=True)
    data=json.dumps(result,ensure_ascii=False,indent=2)+'\n'
    (ROOT/'timing-validation.json').write_text(data)
    (PUBLIC/'timing-validation.json').write_text(data)
    print(json.dumps({k:v for k,v in result.items() if k!='transitions'},ensure_ascii=False,indent=2))


if __name__ == '__main__':
    main()
