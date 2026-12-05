#!/usr/bin/env python3
"""Package only the inspected v7 native builds and tracked source."""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import zipfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT.parent/'deliverables/geng-watch-v7'


def archive(name, entries):
    path=OUT/('更_v7_'+name+'.zip')
    with zipfile.ZipFile(path,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as package:
        for source,relative in sorted(entries,key=lambda x:x[1]):
            package.write(source,'Geng-v7-'+name+'/'+relative)
    with zipfile.ZipFile(path) as package:
        bad=package.testzip()
        if bad: raise RuntimeError(bad)
    return dict(file=path.name,bytes=path.stat().st_size,sha256=hashlib.file_digest(path.open('rb'),'sha256').hexdigest())


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    common=[ROOT/name for name in ['README.md','LICENSE','AUDIO_CREDITS.md','MEDIA_CREDITS.md','docs/DIRECTOR_V7_TASK.md','docs/DIRECTOR_V7_IMPLEMENTATION.md','docs/DIRECTOR_V7_FEEL_REVIEW.md','data/director_v7.json','data/director_v7_media.json','data/director_nights.json','data/director_routes.json','assets/fonts/OFL.txt']]
    common+=sorted((ROOT/'LICENSES').glob('*.txt'))
    results=[]
    linux=ROOT/'builds/director-v7/Geng-Watch.x86_64'
    results.append(archive('Linux',[(linux,linux.name)]+[(p,p.relative_to(ROOT).as_posix()) for p in common]))
    for platform in ['windows','web']:
        build=ROOT/'builds/director-v7'/platform
        if platform=='web':
            for name in ['start-web.sh','start-web.bat']:
                shutil.copyfile(ROOT/'scripts/web'/name,build/name)
            (build/'start-web.sh').chmod(0o755)
        entries=[(p,p.relative_to(build).as_posix()) for p in build.rglob('*') if p.is_file()]
        results.append(archive('Windows' if platform=='windows' else 'Web',entries+[(p,p.relative_to(ROOT).as_posix()) for p in common]))
    tracked=subprocess.check_output(['git','ls-files','-z'],cwd=ROOT).decode().split('\0')
    entries=[(ROOT/name,name) for name in tracked if name and (ROOT/name).is_file()]
    assert not any(name.startswith(('.env','.local/','.git/')) for _,name in entries)
    results.append(archive('源码',entries))
    checksums=OUT/'SHA256SUMS.txt'
    checksums.write_text(''.join(x['sha256']+'  '+x['file']+'\n' for x in results))
    (ROOT/'.local/review/director-v7/packages.json').write_text(json.dumps(dict(commit=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),packages=results),ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(results,ensure_ascii=False,indent=2))


if __name__=='__main__':main()
