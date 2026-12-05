#!/usr/bin/env python3
"""Correlate every recorded voice with its retained source and rendered frame."""
from pathlib import Path
import argparse
import json
import subprocess
import numpy as np

def pcm(path, rate=8000):
    raw=subprocess.check_output(['ffmpeg','-v','error','-threads','1','-i',str(path),'-ac','1','-ar',str(rate),'-f','f32le','-'])
    return np.frombuffer(raw,dtype='<f4').astype(np.float64)

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--meta',type=Path,required=True)
    parser.add_argument('--audio',type=Path,required=True)
    parser.add_argument('--sources',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    args=parser.parse_args()
    data=json.loads(args.meta.read_text());full=pcm(args.audio)
    results=[];rate=8000;fps=24
    for event in data['director_audio_events']:
        if event['kind']!='voice':continue
        name=event['id'];path=args.sources/(name+'.ogg')
        if not path.exists():raise FileNotFoundError(name)
        source=pcm(path);source-=source.mean()
        exact='capture_frame' in event
        # UI button callbacks are deferred; the capture recorder sees such an
        # event on its next update. Map the sound clock through the nearest
        # rendered-frame sample, so both callback and timeline voices share
        # the actual video PTS. The old polling frame was one frame late.
        anchor=min(data['samples'],key=lambda s:abs(s['sound_clock']-event['at']))
        frame_base=data.get('frame_base',0)
        expected=(anchor['frame']+frame_base)/fps+event['at']-anchor['sound_clock']
        lo=max(0,expected-.6);hi=expected+.6
        segment=full[int(lo*rate):int(hi*rate)+len(source)]
        n=len(segment)+len(source)-1;nf=1<<(n-1).bit_length()
        correlation=np.fft.irfft(np.fft.rfft(segment,nf)*np.fft.rfft(source[::-1],nf),nf)[:n][len(source)-1:len(segment)]
        k=int(np.argmax(np.abs(correlation)));part=segment[k:k+len(source)]
        co=float(np.dot(part,source)/np.sqrt(np.dot(part,part)*np.dot(source,source)))
        actual=lo+k/rate
        results.append(dict(id=name,expected=expected,actual=actual,offset_ms=(actual-expected)*1000,correlation=co,basis='sound clock mapped through nearest rendered-frame PTS sample',polling_frame=event.get('capture_frame')))
    offsets=[r['offset_ms'] for r in results]
    spread=max(offsets)-min(offsets) if offsets else 0
    result=dict(route=data['route'],voices=results,offset_spread_ms=spread,minimum_correlation=min((r['correlation'] for r in results),default=1),passed=all(r['correlation']>.75 for r in results) and spread<1000/fps)
    args.out.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps({k:result[k] for k in ['route','passed','offset_spread_ms','minimum_correlation']}))

if __name__=='__main__':main()
