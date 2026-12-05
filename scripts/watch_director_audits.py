#!/usr/bin/env python3
"""On renderer, start each movie's second-by-second evidence after encode."""
from pathlib import Path
import datetime
import json
import os
import subprocess
import time
import hashlib

root=Path(__file__).resolve().parent
public=Path('/var/www/geng-previews')/root.name
review=root/'review'
review.mkdir(exist_ok=True)
routes=['legacy','hearth','unfinished','mute','empty','abandoned','refused']
status=dict(status='running',started_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),routes={})


def checkpoint():
    temporary=review/'audit-status.tmp'
    temporary.write_text(json.dumps(status,ensure_ascii=False,indent=2)+'\n')
    temporary.replace(review/'audit-status.json')


checkpoint()
while routes:
    available=[r for r in routes if (public/(r+'.mp4')).exists() and (root/(r+'.json')).exists()]
    if not available:
        time.sleep(5)
        continue
    for route in available:
        out=review/route
        summary_file=out/'summary.json'
        alignment_file=out/'alignment.json'
        if summary_file.exists() and alignment_file.exists():
            prior=json.loads(summary_file.read_text())
            if hashlib.file_digest((public/(route+'.mp4')).open('rb'),'sha256').hexdigest()==prior['sha256']:
                status['routes'][route]=dict(status='measured',seconds=prior['every_second_count'],findings=len(prior['findings']),sha256=prior['sha256'],reused_verified_evidence=True)
                routes.remove(route)
                checkpoint()
                continue
        status['routes'][route]=dict(status='measuring')
        checkpoint()
        try:
            with (root/(route+'-audit.log')).open('w') as log:
                subprocess.run(['/root/codex-renders/geng-watch/qa-venv/bin/python',str(root/'audit_director_v7.py'),str(public/(route+'.mp4')),'--meta',str(root/(route+'.json')),'--out',str(out),'--clips'],check=True,stdout=log,stderr=log,timeout=5400)
                subprocess.run(['/root/codex-renders/geng-watch/qa-venv/bin/python',str(root/'align_director_audio.py'),'--meta',str(root/(route+'.json')),'--audio',str(out/'audio.wav'),'--sources',str(root/'voices'),'--out',str(out/'alignment.json')],check=True,stdout=log,stderr=log,timeout=300)
            summary=json.loads((out/'summary.json').read_text())
            status['routes'][route]=dict(status='measured',seconds=summary['every_second_count'],findings=len(summary['findings']),sha256=summary['sha256'])
        except Exception as error:
            status['routes'][route]=dict(status='failed',error=str(error))
        routes.remove(route)
        checkpoint()
status['status']='measured' if all(x['status']=='measured' for x in status['routes'].values()) else 'failed'
checkpoint()
