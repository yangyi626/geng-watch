#!/usr/bin/env python3
"""Adopt changed 2D-storyboard sources once, retaining exact source provenance."""
from pathlib import Path
import hashlib
import importlib.util
import json
import math
import subprocess
import wave
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.file_digest(p.open('rb'),'sha256').hexdigest()
def duration(p):return float(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',str(p)],text=True))
def main():
    spec=importlib.util.spec_from_file_location('adopt',ROOT/'scripts/adopt_media.py');adopt=importlib.util.module_from_spec(spec);spec.loader.exec_module(adopt)
    manifest_path=ROOT/'data/opening_media.json';manifest=json.loads(manifest_path.read_text());entries={x['name']:x for x in manifest['assets']}
    story=ROOT/'data/opening_v1.json';content=json.loads(story.read_text())
    for name in ['chen_night1_04','chen_return_after_refusal']:
        job=json.loads((ROOT/'.local/media/audio-jobs'/('opening-2d-'+name.replace('_','-')+'.json')).read_text())
        source,item=adopt.verified_source(job)
        target=ROOT/'assets/audio/opening'/(name+'.ogg');adopt.audio(source,target,-20)
        entries[name]={'name':name,'file':str(target.relative_to(ROOT)),'provider':job['provider'],'source_reference':job['reference'],'source_sha256':item['sha256'],'sha256':sha(target),'duration':duration(target),'transcript':job['transcript']}
        content['voices'][name]=job['transcript']
    # No retry of the two uncertain transport failures. Use an existing isolated
    # bark recording for the required rhythm and author a restrained heartbeat.
    original=json.loads((ROOT/'.local/media/audio-jobs/opening-v1-dog-bark.json').read_text())
    source,item=adopt.verified_source(original)
    target=ROOT/'assets/audio/opening/dog_bark.ogg'
    raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(source),'-ac','1','-ar','44100','-f','f32le','-'])
    isolated=np.frombuffer(raw,dtype='<f4')
    snippets=[isolated[int(.055*44100):int(.405*44100)],isolated[int(.50*44100):int(.87*44100)]]
    rhythm=np.zeros(3*44100)
    for i,start in enumerate([.05,.49,.94,1.90,2.34]):
        bark=snippets[i%2].copy()
        fade=min(220,len(bark)//10)
        bark[:fade]*=np.linspace(0,1,fade);bark[-fade:]*=np.linspace(1,0,fade)
        first=int(start*44100);rhythm[first:first+len(bark)]+=bark*(.95 if i%2 else 1)
    private_dog=ROOT/'.local/review/opening-2d/dog-five.wav'
    with wave.open(str(private_dog),'wb') as out:out.setnchannels(1);out.setsampwidth(2);out.setframerate(44100);out.writeframes((np.clip(rhythm,-1,1)*32767).astype('<i2').tobytes())
    adopt.audio(private_dog,target,-21)
    entries['dog_bark']={'name':'dog_bark','file':str(target.relative_to(ROOT)),'provider':'elevenlabs + local edit','source_reference':original['reference'],'source_sha256':item['sha256'],'sha256':sha(target),'duration':duration(target),'edits':'three distinct bark attacks, a longer pause, two distinct attacks; two isolated natural barks arranged at0.05,0.49,0.94,1.90,2.34s'}
    sr=44100;t=np.arange(20*sr)/sr;audio=np.zeros_like(t);at=0.0
    while at<20:
        bpm=65+(110-65)*at/20
        for offset,weight,hz in [(0,1,52),(.15,.65,66)]:
            d=t-(at+offset);mask=(d>=0)&(d<.22)
            phase=d[mask];envelope=(1-np.exp(-phase/0.006))*np.exp(-phase/.052)
            audio[mask]+=weight*envelope*(np.sin(2*np.pi*hz*phase)+.15*np.sin(2*np.pi*hz*2.4*phase))
        at+=60/bpm
    audio=audio/max(abs(audio))*.64
    private=ROOT/'.local/review/opening-2d/heartbeat.wav';private.parent.mkdir(parents=True,exist_ok=True)
    with wave.open(str(private),'wb') as out:out.setnchannels(1);out.setsampwidth(2);out.setframerate(sr);out.writeframes((audio*32767).astype('<i2').tobytes())
    target=ROOT/'assets/audio/opening/heartbeat.ogg';adopt.audio(private,target,-24)
    entries['heartbeat']={'name':'heartbeat','file':str(target.relative_to(ROOT)),'provider':'local authored sound','source_sha256':sha(private),'sha256':sha(target),'duration':duration(target),'edits':'original damped two-part heart pulses accelerating65 to110BPM over20s; source code scripts/adopt_opening_2d.py'}
    job=json.loads((ROOT/'.local/media/jobs/opening-2d-morning-harbour.json').read_text());source,item=adopt.verified_source(job)
    target=ROOT/'assets/video/opening/morning_peace.ogv'
    subprocess.run(['ffmpeg','-y','-v','error','-i',str(source),'-an','-t','5','-vf','scale=1280:720,fps=24','-c:v','libtheora','-q:v','7',str(target)],check=True)
    entries['morning_peace']={'name':'morning_peace','file':str(target.relative_to(ROOT)),'provider':'minimax','source_reference':job['reference'],'source_sha256':item['sha256'],'sha256':sha(target),'duration':duration(target)}
    manifest['version']=2;manifest['assets']=list(entries.values());manifest_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    story.write_text(json.dumps(content,ensure_ascii=False,indent=2)+'\n')
    print('Updated2D sources adopted;',len(entries),'runtime assets; all original uncertain requests retained without retry.')
if __name__=='__main__':main()
