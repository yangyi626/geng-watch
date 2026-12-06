#!/usr/bin/env python3
"""Remove baked-in residents from retained street paintings, once per edit identity."""
import base64
import concurrent.futures
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'.local/gemini49/python'))
sys.path.insert(0,str(ROOT/'scripts'))
from PIL import Image
import produce_audio as audio

PROMPT = ('Edit only the people in this Ming dynasty Chinese coastal street painting. '
          'REMOVE EVERY human figure, including the large foreground resident and any tiny distant people. '
          'Reconstruct the empty wooden pier, floor, stone paving or workshop threshold behind them. '
          'Keep the architecture, perspective, weather, muted grey-brown and indigo colours, warm paper windows, '
          'coarse rice paper ink texture and all other scenery exactly as in the reference. '
          'The painting is an EMPTY game background; independent silhouettes will be added later. '
          'No people, no human shadows, no new props, no text or logos.')

def refine(scene):
    folder=ROOT/'.local/gemini49/refinements'/scene
    folder.mkdir(parents=True,exist_ok=True)
    identity=folder/'identity.json'
    response=folder/'response.json'
    source=folder/'source.png'
    if not identity.exists():
        original=ROOT/'.local/gemini49/images'/('gemini49-'+scene+'-background')/'source.png'
        with Image.open(original) as image:
            content=io.BytesIO()
            image.convert('RGB').save(content,format='PNG')
        body={'model':'MiniMax-H3-Image','prompt':PROMPT,
              'images':[{'image_url':'data:image/png;base64,'+base64.b64encode(content.getvalue()).decode()}],
              'size':'1280x720','n':1,'response_format':'b64_json','output_format':'png'}
        job={'scene':scene,'reference':'gemini49-clean-'+uuid.uuid4().hex,'status':'unknown','model':body['model']}
        descriptor=os.open(identity,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
        with os.fdopen(descriptor,'w') as stream:
            json.dump(job,stream)
            stream.flush()
            os.fsync(stream.fileno())
        request=folder/'request.json'
        audio.write_json(request,body)
        key=audio.credentials('minimax-tts')
        result=subprocess.run(['curl','--disable','--silent','--show-error','--proto','=https',
                               '--max-time','620','--max-filesize','40000000','--header','@-',
                               '--data-binary','@'+str(request),'--output',str(response),
                               '--write-out','%{http_code}','https://api.minimax.cn/v1/images/edits'],
                              input='Authorization: Bearer '+key+'\nContent-Type: application/json\n',
                              text=True,capture_output=True,timeout=630)
        job.update(http_status=result.stdout,curl_exit=result.returncode)
        audio.write_json(identity,job)
        if result.returncode or result.stdout!='200':
            raise RuntimeError(scene+': edit identity/response retained; no automatic retry')
    job=json.loads(identity.read_text())
    data=json.loads(response.read_text())
    result=data.get('data',[])
    if not result or result[0].get('error'):
        raise RuntimeError(scene+': no successful edit; inspect private response')
    if not source.exists():
        source.write_bytes(base64.b64decode(result[0]['b64_json'],validate=True))
    with Image.open(source) as image: image.verify()
    job.update(status='succeeded',source_sha256=audio.sha(source),request_id=data.get('request_id'))
    audio.write_json(identity,job)
    return {'scene':scene,'status':'succeeded','reference':job['reference']}

if __name__=='__main__':
    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        for result in pool.map(refine,['east_wharf','tofu_mill']):
            print(json.dumps(result),flush=True)
