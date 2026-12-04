#!/usr/bin/env python3
"""The user explicitly requested MiniMax image-01 for one transparent drum asset."""
from pathlib import Path
import datetime,hashlib,importlib.util,json,os,subprocess,sys
ROOT=Path(__file__).resolve().parents[1]
def main():
    spec=importlib.util.spec_from_file_location('audio',ROOT/'scripts/produce_audio.py');audio=importlib.util.module_from_spec(spec);spec.loader.exec_module(audio)
    private=ROOT/'.local/media/image-sources/opening-v3-drum';private.mkdir(parents=True,exist_ok=True)
    job_path=ROOT/'.local/media/image-jobs/opening-v3-drum.json';job_path.parent.mkdir(parents=True,exist_ok=True)
    payload={'model':'image-01','prompt':'明代更鼓正面，鼓面皮革纹理，鼓身暗红木质，铆钉排列，水墨暗调风格，背景完全透明，正视角，适合叠在夜景背景上作为可点击 UI 元素。只有单个鼓，不要鼓槌，不要支架，不要地面，不要背景投影，不要文字，不要人物。清晰的圆形鼓面，周围留透明边缘。真实透明PNG而不是棋盘格。单个正面鼓，匹配古朴克制的手绘水墨游戏插画。','aspect_ratio':'1:1','response_format':'url','n':1,'prompt_optimizer':False}
    now=datetime.datetime.now(datetime.timezone.utc).isoformat();job={'name':'opening-v3-drum','platform':'minimax-image','status':'unknown','created_at':now,'payload':payload}
    with job_path.open('x') as h:json.dump(job,h,ensure_ascii=False,indent=2)
    def record(state):
        job['status']=state;job_path.write_text(json.dumps(job,ensure_ascii=False,indent=2))
        subprocess.run([sys.executable,'/root/.codex/skills/project-memory/scripts/memory_ctl.py','--workspace-root','/root','append-job','geng-watch','--job-id','opening-v3-drum','--platform','minimax-image','--purpose','One user-requested front-view drumUI image; no repeated POST','--cost-risk','User explicitly authorized MiniMax image generation','--status-query','Read /root/geng-watch/.local/media/image-jobs/opening-v3-drum.json and retained response; never repeat POST','--status',state],check=True,capture_output=True)
    record('unknown');body=private/'request.json';body.write_text(json.dumps(payload,ensure_ascii=False))
    response=private/'response.json';key=audio.credentials('minimax-tts')
    p=subprocess.run(['curl','--disable','--silent','--show-error','--max-time','240','--header','@-','--data-binary','@'+str(body),'--output',str(response),'--write-out','%{http_code}','https://api.minimax.cn/v1/image_generation'],input='Authorization: Bearer '+key+'\nContent-Type: application/json\n',text=True,capture_output=True)
    job['http_status']=p.stdout;job['curl_exit']=p.returncode
    if p.returncode or p.stdout!='200':record('unknown');raise RuntimeError('Image transport failed; retained without retry')
    data=json.loads(response.read_text());assert data.get('base_resp',{}).get('status_code',0)==0
    job['trace_id']=data.get('trace_id');url=data['data']['image_urls'][0]
    source=private/'source.png'
    subprocess.run(['curl','--disable','--silent','--show-error','--fail','--location','--max-time','120','--output',str(source),url],check=True)
    job['files']=[{'path':str(source.relative_to(ROOT)),'sha256':hashlib.file_digest(source.open('rb'),'sha256').hexdigest()}]
    record('succeeded');print('MiniMax drum image source generated and retained.')
if __name__=='__main__':main()
