#!/usr/bin/env python3
"""Decode real movie transition frames and compare their image/audio progress."""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
import numpy as np

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--root',type=Path,required=True)
    parser.add_argument('--public',type=Path,required=True)
    args=parser.parse_args()
    evidence=[]
    for route in ['legacy','unfinished']:
        data=json.loads((args.root/(route+'.json')).read_text())
        groups=[]
        for frame in data['transitions']:
            if not groups or frame['frame']>groups[-1][-1]['frame']+1:groups.append([])
            groups[-1].append(frame)
        candidates=[]
        for scene in ['harbor_dusk','tower_night','village_dawn']:
            matches=[g for g in groups if g[0]['scene']==scene and g[0]['time']>50]
            if matches:candidates.append(matches[0])
        dawns=[g for g in groups if g[0]['scene']=='village_dawn']
        candidates += [g for g in dawns if g[0]['black']>.95][:2]
        for group in candidates:
            start=group[0]['frame']+data.get('frame_base',0)
            count=len(group)
            raw=subprocess.check_output(['ffmpeg','-v','error','-threads','1','-ss',str(start/24),'-i',str(args.public/(route+'.mp4')),'-frames:v',str(count),'-vf','scale=320:180','-pix_fmt','rgb24','-f','rawvideo','-'])
            pixels=np.frombuffer(raw,dtype=np.uint8).reshape(-1,180,320,3)
            unique=len({hashlib.sha256(frame.tobytes()).hexdigest() for frame in pixels})
            diffs=np.abs(np.diff(pixels.astype(float),axis=0)).mean(axis=(1,2,3))
            evidence.append(dict(route=route,scene=group[0]['scene'],start_seconds=start/24,frames=count,unique_decoded_frames=unique,intermediate_alpha_frames=sum(0<t['alpha']<1 for t in group),maximum_adjacent_rgb_difference=float(diffs.max()) if len(diffs) else 0,black_from=group[0]['black'],black_to=group[-1]['black'],sea_from_db=group[0]['sea'],sea_to_db=group[-1]['sea'],harbor_from_db=group[0]['harbor'],harbor_to_db=group[-1]['harbor'],passed=unique==count and count>=27))
    result=dict(passed=all(x['passed'] for x in evidence),basis='actual decoded H264 frames plus the same rendered-frame picture/audio envelopes',transitions=evidence)
    (args.root/'review/transition-evidence.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(result,ensure_ascii=False))

if __name__=='__main__':main()
