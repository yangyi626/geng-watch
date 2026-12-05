#!/usr/bin/env python3
"""Measure perceptual continuity from decoded final movies on the review host.

Image motion is estimated from the picture, not assumed from the tween values.
Transitions are reviewed separately from camera movement. Pixel rates refer to
the1280x720 final movie. Flags are observations requiring a viewing decision,
not an automatic aesthetic grade.
"""
from pathlib import Path
import argparse
import json
import math
import subprocess
import cv2
import numpy as np


def image_motion(movie, meta, out):
    rate=6
    width,height=640,360
    source_width=1280
    pipe=subprocess.Popen(['ffmpeg','-v','error','-threads','1','-i',str(movie),'-an','-vf',f'fps={rate},scale={width}:{height}','-pix_fmt','gray','-f','rawvideo','-'],stdout=subprocess.PIPE)
    samples=meta['samples']
    samples_by_second={r['second']:r for r in samples}
    mask=np.ones((height,width),np.uint8)*255
    # Exclude text, clocks and the drum overlay. Keep illustrated masonry,
    # window frame, lamp, skyline and water across the rest of the picture.
    mask[:int(height*.12),:]=0
    mask[int(height*.85):,:]=0
    mask[int(height*.63):,int(width*.36):int(width*.64)]=0
    mask[int(height*.27):int(height*.62),int(width*.32):int(width*.68)]=0
    previous=None
    rows=[]
    index=0
    while True:
        raw=pipe.stdout.read(width*height)
        if len(raw)!=width*height:break
        frame=np.frombuffer(raw,np.uint8).reshape(height,width)
        time=index/rate
        snapshot=samples_by_second.get(int(time),{})
        if previous is not None:
            previous_time=(index-1)/rate
            old=samples_by_second.get(int(previous_time),{})
            stable_scene=snapshot.get('scene')==old.get('scene') and snapshot.get('scene_alpha',1)>.99 and old.get('scene_alpha',1)>.99
            visible=snapshot.get('presentation_visible',False) and snapshot.get('black',1)<.8 and snapshot.get('step') not in ['history','history_skip','invitation','ending']
            row=dict(time=round(time,4),step=snapshot.get('step'),night=snapshot.get('night'),scene=snapshot.get('scene'),eligible=stable_scene and visible,scene_alpha=snapshot.get('scene_alpha',1),black=snapshot.get('black',1))
            if row['eligible']:
                points=cv2.goodFeaturesToTrack(previous,maxCorners=300,qualityLevel=.012,minDistance=12,mask=mask)
                if points is not None and len(points)>=15:
                    next_points,status,error=cv2.calcOpticalFlowPyrLK(previous,frame,points,None,winSize=(23,23),maxLevel=3)
                    a=points[status[:,0]==1].reshape(-1,2)
                    b=next_points[status[:,0]==1].reshape(-1,2)
                    if len(a)>=12:
                        matrix,inliers=cv2.estimateAffinePartial2D(a,b,method=cv2.RANSAC,ransacReprojThreshold=1.3,maxIters=1000,confidence=.98)
                        if matrix is not None:
                            good=inliers[:,0].astype(bool)
                            scale=float(math.hypot(matrix[0,0],matrix[1,0]))
                            center=np.array([width/2,height/2])
                            delta=matrix[:,:2]@center+matrix[:,2]-center
                            residual=np.linalg.norm((a[good]@matrix[:,:2].T+matrix[:,2])-b[good],axis=1)
                            row.update(dx_pixels=float(delta[0]*2),dy_pixels=float(delta[1]*2),vx_px_per_second=float(delta[0]*2*rate),vy_px_per_second=float(delta[1]*2*rate),speed_px_per_second=float(np.linalg.norm(delta)*2*rate),scale=scale,zoom_percent_per_second=float(math.log(max(scale,1e-6))*100*rate),rotation_degrees_per_second=float(math.atan2(matrix[1,0],matrix[0,0])*180/math.pi*rate),inlier_ratio=float(np.mean(good)),feature_count=len(a),fit_residual_px=float(np.median(residual)*2))
            rows.append(row)
        previous=frame.copy()
        index+=1
    pipe.stdout.close()
    if pipe.wait():raise RuntimeError('Video decode failed')
    valid=[r for r in rows if r.get('inlier_ratio',0)>.65 and r.get('fit_residual_px',999)<1.8]
    last=None
    flags=[]
    for row in valid:
        if last and row['time']-last['time']<.19 and row['scene']==last['scene']:
            acceleration=math.hypot(row['vx_px_per_second']-last['vx_px_per_second'],row['vy_px_per_second']-last['vy_px_per_second'])*rate
            row['acceleration_px_per_second2']=acceleration
            zoom_accel=abs(row['zoom_percent_per_second']-last['zoom_percent_per_second'])*rate
            if row['speed_px_per_second']>30 or acceleration>90 or abs(row['zoom_percent_per_second'])>6:
                flags.append(dict(time=row['time'],speed=row['speed_px_per_second'],acceleration=acceleration,zoom_rate=row['zoom_percent_per_second'],scene=row['scene'],step=row['step'],reason='Review candidate: rapid camera movement or change in its speed.'))
        last=row
    quiet=[r for r in valid if r['step']=='night' and abs(r['zoom_percent_per_second'])<1]
    handover=[r for r in valid if r['step']=='handover']
    def stats(items):
        if not items:return {}
        return dict(samples=len(items),speed_median=float(np.median([r['speed_px_per_second'] for r in items])),speed_p95=float(np.percentile([r['speed_px_per_second'] for r in items],95)),speed_max=float(max(r['speed_px_per_second'] for r in items)),zoom_rate_p95=float(np.percentile([abs(r['zoom_percent_per_second']) for r in items],95)),acceleration_p95=float(np.percentile([r.get('acceleration_px_per_second2',0) for r in items],95)))
    result=dict(movie=movie.name,method='KLT picture feature tracking + RANSAC similarity transform at6Hz; global picture only, UI excluded;1280x720 units',sampling_hz=rate,quiet_scene=stats(quiet),handover=stats(handover),review_candidates=flags,rows=rows)
    (out/'motion.json').write_text(json.dumps(result,ensure_ascii=False,separators=(',',':'))+'\n')
    return {k:result[k] for k in ['method','quiet_scene','handover','review_candidates']}


def audio_continuity(movie, meta, out):
    rate=16000
    raw=subprocess.check_output(['ffmpeg','-v','error','-threads','1','-i',str(movie),'-vn','-ar',str(rate),'-ac','2','-f','f32le','-'])
    samples=np.frombuffer(raw,dtype='<f4').reshape(-1,2)
    n=int(rate*.1)
    bins=[]
    for i in range(0,len(samples),n):
        block=samples[i:i+n]
        rms=float(np.sqrt(np.mean(block**2)))
        peak=float(np.max(np.abs(block)))
        bins.append(dict(time=round(i/rate,3),rms_db=20*math.log10(max(rms,1e-9)),peak_db=20*math.log10(max(peak,1e-9))))
    windows=[]
    groups=[]
    for row in meta['transitions']:
        if not groups or row['frame']>groups[-1][-1]['frame']+1:groups.append([])
        groups[-1].append(row)
    voices=[v for v in meta['director_audio_events'] if v['kind']=='voice']
    for group in groups:
        if group[0]['time']<50:continue
        t=group[0]['frame']/24
        start=max(0,t-1)
        end=t+len(group)/24+1
        data=[b for b in bins if start<=b['time']<=end]
        near_voice=[v['id'] for v in voices if v['at']<=end and v['at']+v.get('length',0)>=start]
        steps=[abs(b['rms_db']-a['rms_db']) for a,b in zip(data,data[1:])]
        windows.append(dict(start=t,scene=group[0]['scene'],duration=len(group)/24,voices=near_voice,minimum_rms_db=min(b['rms_db'] for b in data),maximum_rms_db=max(b['rms_db'] for b in data),maximum_100ms_change_db=max(steps,default=0),near_silent_bins=sum(b['rms_db']<-60 for b in data),sea_from_db=group[0]['sea'],sea_to_db=group[-1]['sea'],harbor_from_db=group[0]['harbor'],harbor_to_db=group[-1]['harbor'],interpretation='Needs listening together with the image; dialogue and Foley attacks may legitimately raise RMS.'))
    result=dict(method='Decoded stereo PCM:100ms RMS/peak windows. Silence/drop flags interpreted against authored silence and speech, not standalone pass/fail.',bins=bins,transitions=windows)
    (out/'audio-continuity.json').write_text(json.dumps(result,ensure_ascii=False,separators=(',',':'))+'\n')
    return windows


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('movie',type=Path)
    parser.add_argument('--meta',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    args=parser.parse_args()
    cv2.setNumThreads(2)
    args.out.mkdir(parents=True,exist_ok=True)
    meta=json.loads(args.meta.read_text())
    motion=image_motion(args.movie,meta,args.out)
    sound=audio_continuity(args.movie,meta,args.out)
    report=dict(route=meta['route'],motion=motion,audio_transitions=sound,review_state='Measured candidates; view/listen before deciding a change.')
    (args.out/'perception.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(dict(route=meta['route'],quiet_motion=motion['quiet_scene'],handover_motion=motion['handover'],candidates=len(motion['review_candidates']),transitions=len(sound)),ensure_ascii=False))


if __name__=='__main__':main()
