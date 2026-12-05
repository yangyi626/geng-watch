#!/usr/bin/env python3
"""Edit the game's retained pictures, actual play and original sound into a trailer.

Run on the user's renderer. No generation APIs, new narration, speed changes,
or replacement of retained movies. The edit decision list is the source.
"""
from pathlib import Path
import argparse,datetime,hashlib,json,math,os,subprocess,time,wave
import numpy as np
from PIL import Image,ImageDraw,ImageFont

RATE=48000
PAPER=(232,223,200,255)
GOLD=(200,155,90,255)


def run(command,log,timeout=1800):
    with log.open('w') as stream:
        subprocess.run(command,stdout=stream,stderr=stream,check=True,timeout=timeout)


def pcm(path,start=None,length=None):
    command=['ffmpeg','-v','error','-threads','1']
    if start is not None:command+=['-ss',str(start)]
    command+=['-i',str(path)]
    if length is not None:command+=['-t',str(length)]
    return np.frombuffer(subprocess.check_output(command+['-vn','-ar',str(RATE),'-ac','2','-f','f32le','-']),dtype='<f4').reshape(-1,2).copy()


def write_wave(path,samples):
    with wave.open(str(path),'wb') as out:
        out.setnchannels(2);out.setsampwidth(2);out.setframerate(RATE)
        out.writeframes((np.clip(samples,-1,1)*32767).astype('<i2').tobytes())


def level(samples,target,peak_limit=-5):
    rms=float(np.sqrt(np.mean(samples**2)))
    gain=10**(target/20)/max(rms,1e-9)
    gain=min(gain,10**(peak_limit/20)/max(float(np.max(np.abs(samples))),1e-9))
    return samples*gain


def fade(samples,seconds_in=.5,seconds_out=.5):
    samples=samples.copy()
    a=min(len(samples),round(RATE*seconds_in));b=min(len(samples),round(RATE*seconds_out))
    if a:samples[:a]*=np.sin(np.linspace(0,math.pi/2,a))[:,None]**2
    if b:samples[-b:]*=np.sin(np.linspace(math.pi/2,0,b))[:,None]**2
    return samples


def main():
    p=argparse.ArgumentParser()
    p.add_argument('--root',type=Path,required=True)
    p.add_argument('--sources',type=Path,required=True)
    p.add_argument('--public',type=Path,required=True)
    p.add_argument('--resume',action='store_true')
    a=p.parse_args();root=a.root.resolve();assets=root/'input'
    root.mkdir(parents=True,exist_ok=True);a.public.mkdir(parents=True,exist_ok=True)
    target=a.public/'geng-trailer-v1.mp4'
    if target.exists():raise RuntimeError('Retained trailer already exists. Use a new version directory.')
    plan=json.loads((assets/'promo_v1.json').read_text());w,h,fps=plan['width'],plan['height'],plan['fps']
    shots=plan['shots'];frames=0
    for shot in shots:
        shot['frames']=round(shot['duration']*fps);shot['duration']=shot['frames']/fps
        shot['transition_frames']=round(shot['transition']*fps);shot['transition']=shot['transition_frames']/fps
        shot['start_frame']=frames;shot['start']=frames/fps
        frames+=shot['frames']-shot['transition_frames']
    total=frames/fps
    assert total<300 and shots[-1]['transition_frames']==0
    state={'status':'running','started_at':datetime.datetime.now(datetime.timezone.utc).isoformat(),'duration':total,'frames':frames,'fps':fps,'shots':{},'method':'Retained game recordings, original2D art, existing voice/music/Foley; no new generated assets.'}
    def save():
        temp=root/'status.tmp';temp.write_text(json.dumps(state,ensure_ascii=False,indent=2)+'\n');temp.replace(root/'status.json')
    save()
    for folder in ['raw','parts','overlays','logs']: (root/folder).mkdir(exist_ok=True)
    font=assets/'assets/fonts/NotoSerifSC.ttf'
    def text_overlay(name,lines):
        image=Image.new('RGBA',(w,h),(0,0,0,0));draw=ImageDraw.Draw(image)
        for text,y,size,color in lines:
            f=ImageFont.truetype(str(font),size);box=draw.textbbox((0,0),text,font=f)
            x=(w-(box[2]-box[0]))/2-box[0]
            draw.text((x+1,y+2),text,font=f,fill=(0,0,0,170),stroke_width=2,stroke_fill=(0,0,0,130))
            draw.text((x,y),text,font=f,fill=color)
        path=root/'overlays'/(name+'.png');image.save(path);return path
    gradient=Image.new('RGBA',(w,h),(0,0,0,0));gd=ImageDraw.Draw(gradient)
    for y in range(h-200,h):
        alpha=round(255*min(1,max(0,(y-(h-200))/90)))
        gd.line((0,y,w,y),fill=(0,0,0,alpha))
    gradient.save(root/'overlays/caption-bed.png')
    # A few pixels of slow 2D drift are applied to original paintings only.
    # Real gameplay clips keep every recorded frame at the original speed.
    for i,shot in enumerate(shots):
        name=shot['id'];raw=root/'raw'/(name+'.mp4')
        if a.resume and raw.exists():state['shots'][name]='reused intermediate';save();continue
        command=['ffmpeg','-y','-v','error','-threads','2']
        if shot['type']=='clip':
            command+=['-ss',str(shot['source_in']),'-i',str(a.sources/(shot['route']+'.mp4'))]
            base=f'[0:v]scale={w}:{h}:flags=lanczos,fps={fps},setsar=1,setpts=PTS-STARTPTS,format=rgba[v0]'
        elif shot['type']=='art':
            command+=['-loop','1','-framerate',str(fps),'-i',str(assets/'assets/art'/(shot['art']+'.jpg'))]
            scale=shot['scale'];sw=math.ceil(w*scale/2)*2;sh=math.ceil(h*scale/2)*2;anchor=shot['anchor']
            x=max(0,min(sw-w,sw*anchor[0]-w/2));y=max(0,min(sh-h,sh*anchor[1]-h/2))
            dx=min(12,sw-w-x);dy=min(5,sh-h-y)
            base=f"[0:v]scale={sw}:{sh}:flags=lanczos,crop={w}:{h}:x='{x}+{dx}*(1-cos(PI*t/{shot['duration']}))/2':y='{y}+{dy}*(1-cos(PI*t/{shot['duration']}))/2',fps={fps},setsar=1,setpts=PTS-STARTPTS,format=rgba[v0]"
        else:
            command+=['-f','lavfi','-i',f'color=c=black:s={w}x{h}:r={fps}']
            base='[0:v]format=rgba[v0]'
        layers=[]
        if shot['type']=='card':
            lines=[(shot['title'],425,70,PAPER)]
            if shot.get('subtitle'):lines.append((shot['subtitle'],558,36,GOLD))
            layers.append((text_overlay(name+'-card',lines),.65,shot['duration']-.55,.6,.55))
        elif shot['type']=='title':
            lines=[('更',195,310,PAPER),('THE NIGHT WATCH',581,32,GOLD),(shot['subtitle'],677,44,PAPER),(shot['tagline'],800,58,PAPER)]
            layers.append((text_overlay(name+'-card',lines),1.15,shot['duration']-1.5,1.15,1.5))
        if shot.get('kicker'):
            layers.append((text_overlay(name+'-kicker',[(shot['kicker'],120,47,PAPER)]),.7,shot['duration']-.5,.6,.5))
        if shot.get('captions'):
            # Hide the source clip's small bottom caption only where the
            # trailer carries that same sentence at a readable display size.
            layers.append((root/'overlays/caption-bed.png',0,shot['duration'],0,0))
            for n,(lo,hi,text) in enumerate(shot['captions']):
                layers.append((text_overlay(name+'-caption-'+str(n),[(text,956,53,PAPER)]),lo,hi,.25,.3))
        filters=[base];last='v0'
        for n,(path,lo,hi,fin,fout) in enumerate(layers,1):
            command+=['-loop','1','-framerate',str(fps),'-i',str(path)]
            alpha=f'[{n}:v]format=rgba'
            if fin:alpha+=f',fade=t=in:st={lo}:d={fin}:alpha=1'
            if fout:alpha+=f',fade=t=out:st={hi-fout}:d={fout}:alpha=1'
            alpha+=f'[o{n}]';filters.append(alpha)
            filters.append(f'[{last}][o{n}]overlay=shortest=1:eof_action=pass[v{n}]');last='v'+str(n)
        if i==0:filters.append(f'[{last}]fade=t=in:st=0:d=1.1[first]');last='first'
        filters.append(f'[{last}]format=yuv420p[out]')
        script=root/'logs'/(name+'-filter.txt');script.write_text(';\n'.join(filters))
        command+=['-filter_complex_threads','1','-filter_complex_script',str(script),'-map','[out]','-an','-frames:v',str(shot['frames']),'-c:v','libx264','-threads','2','-preset','fast','-crf','14','-pix_fmt','yuv420p','-r',str(fps),str(raw)]
        state['stage']='render '+name;save();run(command,root/'logs'/(name+'-render.log'))
        state['shots'][name]='rendered';save()
    # Render each overlap with only two decoded inputs, bounding RAM use.
    parts=[]
    for i,shot in enumerate(shots):
        previous=shots[i-1]['transition_frames'] if i else 0
        after=shot['transition_frames'];body_frames=shot['frames']-previous-after
        assert body_frames>0
        body=root/'parts'/f'{i:02d}-body.mp4';parts.append(body)
        if not (a.resume and body.exists()):
            run(['ffmpeg','-y','-v','error','-threads','2','-ss',str(previous/fps),'-i',str(root/'raw'/(shot['id']+'.mp4')),'-an','-frames:v',str(body_frames),'-c:v','libx264','-threads','2','-preset','fast','-crf','16','-pix_fmt','yuv420p','-r',str(fps),str(body)],root/'logs'/f'{i:02d}-body.log')
        if after:
            nxt=shots[i+1];transition=root/'parts'/f'{i:02d}-transition.mp4';parts.append(transition)
            if not (a.resume and transition.exists()):
                kind='fadeblack' if shot['id'] in ['people','stone','well','consent'] else 'fade'
                graph=f'[0:v]settb=1/{fps},setpts=PTS-STARTPTS[a];[1:v]settb=1/{fps},setpts=PTS-STARTPTS[b];[a][b]xfade=transition={kind}:duration={after/fps}:offset=0,format=yuv420p[v]'
                run(['ffmpeg','-y','-v','error','-threads','2','-ss',str((shot['frames']-after)/fps),'-i',str(root/'raw'/(shot['id']+'.mp4')),'-i',str(root/'raw'/(nxt['id']+'.mp4')),'-filter_complex_threads','1','-filter_complex',graph,'-map','[v]','-an','-frames:v',str(after),'-c:v','libx264','-threads','2','-preset','fast','-crf','16','-pix_fmt','yuv420p','-r',str(fps),str(transition)],root/'logs'/f'{i:02d}-transition.log')
        state['stage']='join '+shot['id'];save()
    # Scene audio follows the same equal-power overlap as the image edit.
    state['stage']='sound edit';save()
    library={}
    filtered_library={}
    def source(name):
        if name not in library:
            paths=list((assets/'assets/audio').rglob(name+'.ogg'))
            preferred=[p for p in paths if '/v7/' in str(p)] or [p for p in paths if '/opening/' in str(p)] or paths
            if not preferred:raise FileNotFoundError(name)
            library[name]=pcm(preferred[0])
        return library[name]
    def bed(name,duration,target,filtered=False,offset=0):
        s=source(name)
        if filtered:
            if name not in filtered_library:
                raw=root/(name+'-tower.wav')
                write_wave(raw,s)
                output=subprocess.check_output(['ffmpeg','-v','error','-threads','1','-i',str(raw),'-af','lowpass=f=1200:p=2','-ar',str(RATE),'-ac','2','-f','f32le','-'])
                filtered_library[name]=np.frombuffer(output,'<f4').reshape(-1,2).copy()
            s=filtered_library[name]
        count=round(duration*RATE);n=math.ceil((count+offset)/len(s))+1
        s=np.tile(s,(n,1))[offset:offset+count]
        return level(s,target,-13)
    count=round(total*RATE);mix=np.zeros((count,2),np.float32);scene_rows=[]
    for shot in shots:
        n=round(shot['duration']*RATE);at=round(shot['start']*RATE);segment=np.zeros((n,2),np.float32)
        scene=shot['scene']
        if scene=='recorded':
            recording=pcm(a.sources/(shot['route']+'.mp4'),shot['source_in'],shot['duration'])
            if shot['id']=='strike':recording=recording*min(1.25,10**(-2/20)/max(np.max(np.abs(recording)),1e-9))
            else:recording=level(recording,-23 if shot['id'] in ['duty','focus'] else -27,-6)
            segment[:min(n,len(recording))]+=recording[:n]
        elif scene=='harbor':
            segment+=bed('harbor_water',shot['duration'],-34)
            oar=fade(level(source('oar_single'),-29,-12),.4,.8)
            for t in [0,5]:
                start=round(t*RATE);length=min(len(oar),n-start)
                if length>0:segment[start:start+length]+=oar[:length]
        else:
            segment+=bed('ocean_waves_bed',shot['duration'],-39 if scene=='tower' else (-35 if scene=='sea' else -37),scene=='tower',round((shot['start']%13)*RATE))
            if scene in ['tower','wind']:
                segment+=bed('wind_soft',shot['duration'],-44 if scene=='tower' else -38,False,round((shot['start']%3)*RATE))
        if shot['id']=='epoch':
            door=fade(level(source('wind_door'),-29,-12),.25,.6);length=min(len(door),n-RATE)
            segment[RATE:RATE+length]+=door[:length]
        if shot.get('voice'):
            voice=fade(level(source(shot['voice']),-20,-4),.015,.08);start=round(shot['voice_at']*RATE);length=min(len(voice),n-start);segment[start:start+length]+=voice[:length]
        before=shots[shots.index(shot)-1]['transition'] if shots.index(shot) else 0
        intro=round(before*RATE);outro=round(shot['transition']*RATE)
        if intro:segment[:intro]*=np.sin(np.linspace(0,math.pi/2,intro))[:,None]
        if outro:segment[-outro:]*=np.cos(np.linspace(0,math.pi/2,outro))[:,None]
        end=min(count,at+n);mix[at:end]+=segment[:end-at]
        scene_rows.append({'id':shot['id'],'start':shot['start'],'duration':shot['duration'],'scene':scene,'voice':shot.get('voice'),'voice_at':shot.get('voice_at')})
    def score(name,start,length,target,fade_in,fade_out,ducks=()):
        samples=source(name)[:round(length*RATE)];samples=fade(level(samples,target,-8),fade_in,fade_out);offset=round(start*RATE)
        times=start+np.arange(len(samples))/RATE;envelope=np.ones(len(samples),np.float32)
        for lo,hi,db in ducks:
            # Smooth duck edges make the score breathe under actual listening.
            enter=np.clip((times-lo)/.6,0,1);leave=np.clip((hi-times)/.6,0,1);ratio=np.minimum(enter,leave);envelope*=1-ratio*(1-10**(db/20))
        samples*=envelope[:,None];length=min(len(samples),count-offset);mix[offset:offset+length]+=samples[:length]
    byid={s['id']:s for s in shots}
    score('main_theme',8,byid['strike']['start']-8,-27,2.2,1.4,[(13,31,-7),(35,55,-10),(58,65,-6)])
    score('music_morning_peace',byid['dawn']['start'],19.9,-27,1.8,2.5)
    score('music_ending_legacy',byid['call']['start'],total-byid['call']['start'],-25,2.2,3.5,[(byid['well']['start']+1,total-9,-10)])
    # Start with a small breath of silence and finish on the sea after the score.
    initial=round(.55*RATE);mix[:initial]=0
    ramp=round(.8*RATE);mix[initial:initial+ramp]*=np.linspace(0,1,ramp)[:,None]
    tail=round(1.2*RATE);mix[-tail:]*=np.linspace(1,0,tail)[:,None]
    peak=float(np.max(np.abs(mix)));ceiling=10**(-2/20)
    if peak>ceiling:mix*=ceiling/peak
    write_wave(root/'mix-premaster.wav',mix)
    # A two-pass loudness conform retains the drum's peak and dialogue clarity.
    measure=root/'logs/loudness.json'
    proc=subprocess.run(['ffmpeg','-v','info','-i',str(root/'mix-premaster.wav'),'-af','loudnorm=I=-18:TP=-1.5:LRA=14:print_format=json','-f','null','-'],capture_output=True,text=True,check=True)
    text=proc.stderr;analysis=json.loads(text[text.rfind('{'):text.rfind('}')+1]);measure.write_text(json.dumps(analysis,indent=2)+'\n')
    norm=f"loudnorm=I=-18:TP=-1.5:LRA=14:measured_I={analysis['input_i']}:measured_TP={analysis['input_tp']}:measured_LRA={analysis['input_lra']}:measured_thresh={analysis['input_thresh']}:offset={analysis['target_offset']}:linear=true"
    run(['ffmpeg','-y','-v','error','-threads','2','-i',str(root/'mix-premaster.wav'),'-af',norm,'-ar',str(RATE),'-c:a','pcm_s24le',str(root/'soundtrack.wav')],root/'logs/master.log')
    listing=root/'parts.ffconcat';listing.write_text('ffconcat version1.0\n'.replace('version1.0','version 1.0')+''.join("file '"+str(path)+"'\n" for path in parts))
    state['stage']='final mux';save()
    temporary=a.public/'geng-trailer-v1.tmp.mp4'
    run(['ffmpeg','-y','-v','error','-threads','2','-f','concat','-safe','0','-i',str(listing),'-i',str(root/'soundtrack.wav'),'-map','0:v:0','-map','1:a:0','-c:v','copy','-c:a','aac','-b:a','192k','-t',str(total),'-movflags','+faststart',str(temporary)],root/'logs/mux.log')
    run(['ffmpeg','-v','error','-threads','2','-i',str(temporary),'-f','null','-'],root/'logs/full-decode.log')
    temporary.replace(target);target.chmod(0o644)
    (root/'edit.json').write_text(json.dumps(dict(plan=plan,duration=total,frames=frames,scenes=scene_rows,audio_measurement=analysis),ensure_ascii=False,indent=2)+'\n')
    state.update(status='rendered',stage='await actual picture/audio review',bytes=target.stat().st_size,sha256=hashlib.file_digest(target.open('rb'),'sha256').hexdigest(),finished_at=datetime.datetime.now(datetime.timezone.utc).isoformat());save()
    print(json.dumps(state,ensure_ascii=False))


if __name__=='__main__':main()
