#!/usr/bin/env python3
"""Actual video+audio inference at1fps, independently of the game telemetry.

Provider credential is read from stdin and lives only in this process memory.
Each clip identity is reserved before its sole request. Responses and usage are
retained for audit. No models receive tools or act as autonomous agents.
"""
from pathlib import Path
import argparse
import base64
import concurrent.futures
import datetime
import hashlib
import json
import math
import subprocess
import tempfile
import threading
import time


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--root',type=Path,required=True)
    parser.add_argument('--routes',nargs='+',required=True)
    parser.add_argument('--wait',action='store_true')
    parser.add_argument('--audio-only',action='store_true')
    parser.add_argument('--model',default='gemini-2.5-flash')
    parser.add_argument('--proxy')
    parser.add_argument('--retry-provider-failure',action='store_true')
    parser.add_argument('--concurrency',type=int,default=3)
    args=parser.parse_args()
    import sys
    key=sys.stdin.readline().strip()
    if not key: raise RuntimeError('Credential missing from stdin')
    root=args.root.resolve()
    root.mkdir(parents=True,exist_ok=True)
    model=args.model
    status=dict(status='running',started_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),routes={},model=model)
    lock=threading.Lock()
    mode='audio' if args.audio_only else 'semantic'
    status_file=root/(mode+'-'+('-'.join(args.routes) if len(args.routes)<3 else 'all')+'-status.json')

    def checkpoint():
        with lock:
            temporary=status_file.with_suffix('.tmp')
            temporary.write_text(json.dumps(status,ensure_ascii=False,indent=2)+'\n')
            temporary.replace(status_file)

    def inspect(item):
        route,start,length,path=item
        directory=root/route/mode
        directory.mkdir(exist_ok=True)
        result_file=directory/f'{start:05d}.json'
        identity=directory/f'{start:05d}.identity.json'
        if args.audio_only:
            audio_path=directory/f'{start:05d}.mp3'
            if not audio_path.exists():
                subprocess.run(['ffmpeg','-y','-v','error','-threads','1','-i',str(path),'-vn','-ar','24000','-ac','1','-c:a','libmp3lame','-b:a','96k',str(audio_path)],check=True)
            path=audio_path
        sha=hashlib.file_digest(path.open('rb'),'sha256').hexdigest()
        if result_file.exists():
            old=json.loads(result_file.read_text())
            if old.get('source_sha256')==sha and old.get('coverage_complete'): return old
        if identity.exists():
            previous=json.loads(result_file.read_text()) if result_file.exists() else {}
            if not args.retry_provider_failure or previous.get('http_status') not in ['000','429','502','503','504']:
                return dict(route=route,start=start,error='Existing request identity; reconcile retained response rather than repeat inference.')
            # These are confirmed rejected inference requests, not uncertain
            # generation jobs. Retain the original response and identity before
            # one explicit recovery with a verified available analysis model.
            history=directory/'provider-failure-history'/datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%d-%H%M%S-%f')
            history.mkdir(parents=True,exist_ok=True)
            for old in [identity,result_file,directory/f'{start:05d}.response.json']:
                if old.exists(): old.replace(history/old.name)
        identity.write_text(json.dumps(dict(route=route,start=start,source_sha256=sha,status='submitted',submitted_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),model=model)))
        count=int(math.ceil(length-.001))
        prompt=f'''你是本次《更》视听检视中的一个测量工具。只观察这段实际录像的画面与实际声音，不接收工具，不执行其他任务。原片此片段起点为全片第{start}秒，时长{length:.3f}秒。请逐秒检查，共{count}项，second字段必须从0到{count-1}连续，表示本片段相对秒数。
每秒visual记录实际可见的画面/文字/界面及变化；audio记录实际听见的声源及讲话内容，听不清写无法确认，不要凭字幕反推声音；issues只写这一秒有证据的问题，没有则空数组。留意：字幕缺字、越界、覆盖，画面闪切或转场太突兀，图片背景提前显露，语音被截断、相互抢话，敲鼓/音效反常叠加，声景突然断掉，人声无法听清，等待长到缺乏可理解的交互。
这是克制的2D插画听觉叙事。刻意黑屏、没有人物、慢呼吸、留白、重复海浪、安静等待、长夜黑屏、结局文字都不自动算问题。区分你确实看/听到的故障和仅有的审美意见。若有问题，用具体时刻与现象描述，不要编造因果；不能确认的观察写在audio/visual而不列严重故障。不要根据游戏代码或台词预期作答。'''
        if args.audio_only:
            prompt=f'''实际听这个音频，不看字幕也不猜剧情。它来自完整游戏录像第{start}秒起，共{length:.3f}秒。每一秒记录实际可听见的声源，共{count}项，second必须0到{count-1}连续。audio写听见的音乐/环境/音效/语音，听到说话时尽量准确转写本秒可听的词，无法确认的内容明确写不确定。visual一律写“不适用：纯音频复核”。issues仅记录确凿的爆音、削波、语音互相覆盖、末字被截断、突兀硬切、掩盖语音等问题，正常的沉默、自然停顿、混合音效、鼓后骤停都不自动算问题。不能确认是否截断就不要编造故障。特别分辨低鼓、弦乐与浪声，不把所有低频统称音乐。'''
        schema={'type':'OBJECT','properties':{'seconds':{'type':'ARRAY','items':{'type':'OBJECT','properties':{'second':{'type':'INTEGER'},'visual':{'type':'STRING'},'audio':{'type':'STRING'},'issues':{'type':'ARRAY','items':{'type':'STRING'}}},'required':['second','visual','audio','issues']}}},'required':['seconds']}
        media_part={'inlineData':{'mimeType':'audio/mp3' if args.audio_only else 'video/mp4','data':base64.b64encode(path.read_bytes()).decode()}}
        if not args.audio_only: media_part['videoMetadata']={'fps':1}
        thinking={'thinkingLevel':'minimal'} if model.startswith('gemini-3') else {'thinkingBudget':0}
        payload={'contents':[{'role':'user','parts':[{'text':prompt},media_part]}],'generationConfig':{'temperature':0,'maxOutputTokens':16000,'responseMimeType':'application/json','responseSchema':schema,'thinkingConfig':thinking}}
        response_file=directory/f'{start:05d}.response.json'
        with tempfile.NamedTemporaryFile(mode='w',suffix='.json',delete=False,dir=directory) as temporary:
            json.dump(payload,temporary);request_path=Path(temporary.name)
        try:
            command=['curl','--disable','--silent','--show-error','--proto','=https','--max-time','180','--header','@-','--data-binary','@'+str(request_path),'--output',str(response_file),'--write-out','%{http_code}','https://api.openai-next.com/v1beta/models/'+model+':generateContent']
            if args.proxy:command+=['--proxy',args.proxy]
            process=subprocess.run(command,input='Authorization: Bearer '+key+'\nContent-Type: application/json\n',text=True,capture_output=True)
        finally: request_path.unlink(missing_ok=True)
        if process.returncode or process.stdout!='200':
            result=dict(route=route,start=start,error='Provider request failed; identity and response retained.',http_status=process.stdout)
        else:
            response=json.loads(response_file.read_text())
            parts=response.get('candidates',[{}])[0].get('content',{}).get('parts',[])
            text=''.join(p.get('text','') for p in parts if not p.get('thought'))
            try:
                parsed=json.loads(text)
                rows=parsed['seconds']
                coverage=sorted(r['second'] for r in rows)==list(range(count))
                for row in rows: row['global_second']=start+row['second']
                result=dict(route=route,start=start,duration=length,source_sha256=sha,coverage_complete=coverage,seconds=rows,model=response.get('modelVersion',model),response_id=response.get('responseId'),usage=response.get('usageMetadata',{}))
            except Exception as error: result=dict(route=route,start=start,error='Invalid structured response: '+type(error).__name__)
        result_file.write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
        job=json.loads(identity.read_text());job['status']='succeeded' if result.get('coverage_complete') else 'failed';identity.write_text(json.dumps(job,ensure_ascii=False,indent=2)+'\n')
        return result

    checkpoint()
    processed=set()
    while len(processed)<len(args.routes):
        available=[route for route in args.routes if route not in processed and (root/route/'summary.json').exists()]
        if not available:
            if not args.wait: break
            time.sleep(5);continue
        for route in available:
            summary=json.loads((root/route/'summary.json').read_text())
            status['routes'][route]=dict(status='inspecting',clips=len(summary['clips']));checkpoint()
            work=[(route,c['start'],c['duration'],root/route/c['path']) for c in summary['clips']]
            with concurrent.futures.ThreadPoolExecutor(max_workers=max(1,min(3,args.concurrency))) as pool: results=list(pool.map(inspect,work))
            combined=[]
            failures=[]
            for result in results:
                if result.get('coverage_complete'): combined+=result['seconds']
                else: failures.append(dict(start=result.get('start'),error=result.get('error','coverage incomplete')))
            combined.sort(key=lambda r:r['global_second'])
            output=dict(route=route,coverage_complete=not failures and len(combined)==summary['every_second_count'],seconds=combined,failures=failures,findings=[r for r in combined if r['issues']],model=model,review_state='observations pending author evidence review')
            (root/route/(mode+'-review.json')).write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n')
            status['routes'][route]=dict(status='inspected' if output['coverage_complete'] else 'needs-reconciliation',seconds=len(combined),findings=len(output['findings']),failures=failures)
            processed.add(route);checkpoint()
    status['status']='inspected' if len(processed)==len(args.routes) and all(x['status']=='inspected' for x in status['routes'].values()) else 'incomplete'
    checkpoint()
    print(json.dumps(status,ensure_ascii=False))


if __name__=='__main__':main()
