#!/usr/bin/env python3
"""Adopt only the newly produced opening-v1 jobs; retain source hashes."""
from pathlib import Path
import hashlib
import importlib.util
import json
import subprocess

ROOT=Path(__file__).resolve().parents[1]

def main():
    spec=importlib.util.spec_from_file_location('adopt',ROOT/'scripts/adopt_media.py')
    adopt=importlib.util.module_from_spec(spec);spec.loader.exec_module(adopt)
    plan=json.loads((ROOT/'data/media/audio_production.json').read_text())
    entries=[]
    for definition in plan['jobs']:
        if not definition['name'].startswith('opening-v1-'):continue
        job=json.loads((ROOT/'.local/media/audio-jobs'/(definition['name']+'.json')).read_text())
        source,item=adopt.verified_source(job)
        output=definition['outputs'][0]
        target=ROOT/output['file'];target.parent.mkdir(parents=True,exist_ok=True)
        duration={'ui_alert':.2,'wind_window':.3,'drum_hit':1,'drum_reverb':2,'bell':3}.get(output['name'])
        # Short Foley needs its attack intact; a music-length entrance fade can
        # silence a 0.2-second chime or soften the teaching drum beyond recognition.
        length = duration or item['duration']
        attack = .001 if output['name'] in ['drum_hit','bell','ui_alert'] else .008
        tail = min(.04,length*.10)
        filters = f"highpass=f=40,loudnorm=I={output['lufs']}:TP=-3:LRA=10,afade=t=in:d={attack},afade=t=out:st={max(0,length-tail)}:d={tail}"
        cmd=['ffmpeg','-y','-v','error','-i',str(source)]
        if duration:cmd += ['-t',str(duration)]
        cmd += ['-vn','-af',filters,'-ac',str(output['channels']),'-ar','44100','-c:a','libvorbis','-q:a','5',str(target)]
        subprocess.run(cmd,check=True)
        entry={'name':output['name'],'file':output['file'],'provider':job['provider'],'job':job['name'],
               'source_reference':job['reference'],'source_sha256':item['sha256'],'sha256':adopt.digest(target),
               'duration':adopt.probe(target,'audio'),'loop':output.get('loop',False)}
        if job.get('transcript'):entry['transcript']=job['transcript']
        entries.append(entry)
    job=json.loads((ROOT/'.local/media/jobs/opening-v1-morning-music.json').read_text())
    source,item=adopt.verified_source(job)
    target=ROOT/'assets/audio/opening/music_morning_peace.ogg'
    adopt.audio(source,target,-22,2,start=0,duration=24)
    entries.append({'name':'music_morning_peace','file':str(target.relative_to(ROOT)),'provider':'suno','job':job['name'],
                    'source_sha256':item['sha256'],'sha256':adopt.digest(target),'duration':adopt.probe(target,'audio')})
    job=json.loads((ROOT/'.local/media/jobs/opening-v1-morning-peace.json').read_text())
    source,item=adopt.verified_source(job)
    target=ROOT/'assets/video/opening/morning_peace.ogv';target.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run(['ffmpeg','-y','-v','error','-i',str(source),'-an','-t','5','-vf','scale=1280:720,fps=24',
                    '-c:v','libtheora','-q:v','7',str(target)],check=True)
    entries.append({'name':'morning_peace','file':str(target.relative_to(ROOT)),'provider':'minimax','job':job['name'],
                    'source_sha256':item['sha256'],'sha256':adopt.digest(target),'duration':adopt.probe(target,'video')})
    (ROOT/'data/opening_media.json').write_text(json.dumps({'version':1,'assets':entries},ensure_ascii=False,indent=2)+'\n')
    print(json.dumps({'adopted':len(entries),'voices':sum('transcript' in x for x in entries)},ensure_ascii=False))

if __name__=='__main__':main()
