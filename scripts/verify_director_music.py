#!/usr/bin/env python3
"""Identify scheduled music in actual mixed PCM, independent of player tags.

The inherited player's sample tag describes its initial stream even after a
music replacement. Keep raw telemetry intact and verify music against retained
sources instead of using that tag as the source name.
"""
from pathlib import Path
import argparse
import json
import subprocess
import numpy as np


def pcm(path, rate=4000):
    raw=subprocess.check_output(['ffmpeg','-v','error','-threads','1','-i',str(path),'-ac','1','-ar',str(rate),'-f','f32le','-'])
    return np.frombuffer(raw,dtype='<f4').astype(np.float64)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('movie',type=Path)
    parser.add_argument('--meta',type=Path,required=True)
    parser.add_argument('--repo',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    args=parser.parse_args()
    data=json.loads(args.meta.read_text())
    catalog=json.loads((args.repo/'data/director_v7_media.json').read_text())['assets']
    names=['main_theme','music_morning_peace','music_morning_loss','music_ending_legacy']
    sources={a['name']:pcm(args.repo/a['file']) for a in catalog if a['name'] in names}
    full=pcm(args.movie)
    events=[]
    for e in data['journal']:
        if e['kind']=='enter' and e['value']=='history':events.append((e['at'],'main_theme'))
        elif e['kind']=='settlement':events.append((e['at'],'music_morning_loss' if e['value']['lost'] else 'music_morning_peace'))
        elif e['kind']=='ending' and e['value']=='legacy':events.append((e['at'],'music_ending_legacy'))
    rate=4000;rows=[]
    for at,expected_name in events:
        anchor=min(data['samples'],key=lambda s:abs(s['sound_clock']-at))
        expected=(anchor['frame']+data.get('frame_base',0))/24+at-anchor['sound_clock']
        # Two seconds after the fade-in, before morning dialogue begins.
        offset=2.0;length=2.0
        segment=full[int((expected+offset-.25)*rate):int((expected+offset+length+.25)*rate)]
        segment=segment-segment.mean()
        candidates=[]
        for name,source in sources.items():
            sample=source[int(offset*rate):int((offset+length)*rate)].copy();sample-=sample.mean()
            fft_size=1<<(len(segment)+len(sample)-2).bit_length()
            convolution=np.fft.irfft(np.fft.rfft(segment,fft_size)*np.fft.rfft(sample[::-1],fft_size),fft_size)
            corr=convolution[len(sample)-1:len(segment)]
            cumulative=np.concatenate(([0.0],np.cumsum(segment*segment)))
            energy=cumulative[len(sample):]-cumulative[:-len(sample)]
            score=corr/np.sqrt(np.maximum(energy*np.dot(sample,sample),1e-20))
            best=int(np.argmax(score))
            candidates.append(dict(name=name,correlation=float(score[best]),offset_ms=(best/rate-.25)*1000))
        candidates.sort(key=lambda v:v['correlation'],reverse=True)
        rows.append(dict(start_seconds=expected,scheduled=expected_name,matched=candidates[0]['name'],correlation=candidates[0]['correlation'],runner_up_margin=candidates[0]['correlation']-candidates[1]['correlation'],offset_ms=candidates[0]['offset_ms'],candidates=candidates))
    result=dict(route=data['route'],method='Correlate decoded mixed PCM against each of the four retained music sources;2s excerpt after fade-in, before morning dialogue. Raw inherited player labels retained separately. This identifies sources, not musical or emotional quality.',events=rows,all_scheduled_sources_match=all(r['matched']==r['scheduled'] for r in rows))
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(dict(route=data['route'],events=len(rows),matched=result['all_scheduled_sources_match'],minimum_correlation=min((r['correlation'] for r in rows),default=0))))


if __name__=='__main__':main()
