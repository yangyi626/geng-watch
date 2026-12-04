#!/usr/bin/env python3
"""Every-second measurements from decoded final H264/AAC, with image evidence.

This is evidence collection, not an aesthetic pass. Semantic visual/listening
review is separately attached and the author must resolve its findings.
"""
from pathlib import Path
import argparse
import hashlib
import json
import math
import subprocess
import wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('movie', type=Path)
    parser.add_argument('--meta', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--clips', action='store_true')
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    data = json.loads(args.meta.read_text())
    meta = json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(args.movie)]))
    video = next(s for s in meta['streams'] if s['codec_type']=='video')
    audio = next(s for s in meta['streams'] if s['codec_type']=='audio')
    num, den = map(int,video['avg_frame_rate'].split('/'))
    fps = num/den
    duration = float(meta['format']['duration'])
    pts = subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','frame=best_effort_timestamp_time','-of','csv=p=0',str(args.movie)],text=True)
    times = []
    for line in pts.splitlines():
        try: times.append(float(line.split(',')[0]))
        except ValueError: pass
    step_error = max(abs((b-a)-1/fps) for a,b in zip(times,times[1:]))
    frames = out/'frames'
    frames.mkdir(exist_ok=True)
    subprocess.run(['ffmpeg','-y','-v','error','-threads','1','-i',str(args.movie),'-vf',f'select=not(mod(n\\,{round(fps)})),scale=640:360','-vsync','0','-start_number','0','-q:v','3',str(frames/'%05d.jpg')],check=True)
    pcm = out/'audio.wav'
    subprocess.run(['ffmpeg','-y','-v','error','-threads','1','-i',str(args.movie),'-vn','-ar','24000','-ac','2','-c:a','pcm_s16le',str(pcm)],check=True)
    with wave.open(str(pcm)) as reader:
        rate=reader.getframerate()
        samples=np.frombuffer(reader.readframes(reader.getnframes()),dtype='<i2').astype(np.float32).reshape(-1,2)/32768
    frame_base=data.get('frame_base',len(times)-data['frame_count'])
    snapshots=data['samples']
    snapshot_index=0
    rows=[]
    previous=None
    images=sorted(frames.glob('*.jpg'))
    findings=[]
    for second,image_path in enumerate(images):
        img=Image.open(image_path).convert('RGB')
        arr=np.asarray(img,dtype=np.float32)
        luma=arr@np.array([.2126,.7152,.0722],np.float32)
        block=samples[second*rate:min(len(samples),(second+1)*rate)]
        peak=float(np.max(np.abs(block))) if block.size else 0
        rms=float(np.sqrt(np.mean(block**2))) if block.size else 0
        while snapshot_index+1<len(snapshots) and snapshots[snapshot_index+1]['frame']+frame_base<=second*fps:
            snapshot_index+=1
        snapshot=snapshots[snapshot_index] if snapshots else {}
        issues=[]
        corner_values=[arr[y:y+15,x:x+15].max() for x,y in [(3,3),(620,110),(3,190)]]
        if snapshot.get('step') in ['history','history_skip','invitation'] and max(corner_values)>5:
            issues.append('pure-black background leak')
        for label in snapshot.get('text',[]):
            if label['min_height']>label['rect'][3]+3 and label['alpha']>.3:
                issues.append('text height exceeds box: '+label['text'][:35])
        if peak>=.999: issues.append('audio sample clipping')
        mad=float(np.mean(np.abs(arr-previous))) if previous is not None else 0
        row=dict(second=second,frame=second*round(fps),step=snapshot.get('step'),night=snapshot.get('night'),night_second=snapshot.get('night_second'),mean_luma=round(float(luma.mean()),3),black_fraction=round(float(np.mean(luma<5)),5),change=round(mad,4),peak_db=round(20*math.log10(max(peak,1e-9)),2),rms_db=round(20*math.log10(max(rms,1e-9)),2),audio_sources=snapshot.get('audio',[]),speech=snapshot.get('speech',''),text=snapshot.get('text',[]),choices=snapshot.get('choices',[]),issues=issues,image='frames/'+image_path.name)
        rows.append(row)
        if issues: findings.append(dict(second=second,issues=issues))
        previous=arr
    # Each actual second appears exactly once, in chronological contact sheets.
    sheet_files=[]
    cell_w,cell_h,columns,per_sheet=160,106,16,240
    font=ImageFont.load_default()
    for start in range(0,len(images),per_sheet):
        subset=images[start:start+per_sheet]
        sheet=Image.new('RGB',(columns*cell_w,math.ceil(len(subset)/columns)*cell_h),(20,20,20))
        draw=ImageDraw.Draw(sheet)
        for i,path in enumerate(subset):
            x,y=(i%columns)*cell_w,(i//columns)*cell_h
            with Image.open(path) as im: sheet.paste(im.resize((160,90)),(x,y+16))
            sec=start+i;draw.text((x+2,y+2),f'{sec//60:02d}:{sec%60:02d}',font=font,fill=(225,210,185))
        name=f'contact-{start:05d}.jpg';sheet.save(out/name,quality=87);sheet_files.append(name)
    clips=[]
    if args.clips:
        directory=out/'clips';directory.mkdir(exist_ok=True)
        for start in range(0,int(math.ceil(duration)),45):
            length=min(45,duration-start)
            if length<.2: continue
            target=directory/f'{start:05d}.mp4'
            subprocess.run(['ffmpeg','-y','-v','error','-threads','1','-ss',str(start),'-i',str(args.movie),'-t',str(length),'-vf','fps=1:round=down,scale=960:-2','-c:v','libx264','-threads','1','-preset','fast','-crf','20','-c:a','aac','-b:a','128k','-movflags','+faststart',str(target)],check=True)
            clips.append(dict(start=start,duration=length,path='clips/'+target.name,sha256=hashlib.file_digest(target.open('rb'),'sha256').hexdigest()))
    wall=np.array(data['wall_frame_ms'])
    summary=dict(route=data['route'],duration=duration,fps=fps,frames=len(times),audio_duration=float(audio.get('duration',duration)),max_pts_step_error=step_error,audio_peak_db=20*math.log10(max(float(np.max(np.abs(samples))),1e-9)),capture_measured_fps=len(wall)/(float(wall.sum())/1000),wall_frame_p95_ms=float(np.percentile(wall,95)),wall_frame_p99_ms=float(np.percentile(wall,99)),every_second_count=len(rows),every_second_coverage=len(images)>=int(duration),findings=findings,contact_sheets=sheet_files,clips=clips,sha256=hashlib.file_digest(args.movie.open('rb'),'sha256').hexdigest(),aesthetic_review='pending separate actual audio/visual inspection')
    (out/'seconds.json').write_text(json.dumps(rows,ensure_ascii=False,separators=(',',':'))+'\n')
    (out/'summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps({k:summary[k] for k in ['route','duration','frames','every_second_count','capture_measured_fps','audio_peak_db']}))


if __name__=='__main__':main()
