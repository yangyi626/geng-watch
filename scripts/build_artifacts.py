#!/usr/bin/env python3
"""Bind each completed Godot export to its source and exact output files."""
import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXECUTABLES = {'linux':'Geng-Watch.x86_64','windows':'Geng-Watch.exe','web':'index.html'}
MANIFEST = 'BUILD_ARTIFACTS.json'


def snapshot(build):
    files = {}
    for path in sorted(build.rglob('*')):
        if path.is_symlink():
            raise RuntimeError('Export contains a symlink: '+str(path))
        if not path.is_file() or path==build/MANIFEST:
            continue
        with path.open('rb') as stream:
            digest = hashlib.file_digest(stream,'sha256').hexdigest()
        files[path.relative_to(build).as_posix()] = {'bytes':path.stat().st_size,'sha256':digest}
    return files


def stamp_export(build, platform, info):
    if not (build/EXECUTABLES[platform]).is_file():
        raise FileNotFoundError(build/EXECUTABLES[platform])
    temporary = build/(MANIFEST+'.tmp')
    temporary.unlink(missing_ok=True)
    value = {'version':1,'platform':platform,'commit':info['commit'],'godot':info['godot'],
             'built_at':info['built_at'],'files':snapshot(build)}
    # The temporary manifest is deliberately outside the fingerprint snapshot.
    temporary.write_text(json.dumps(value,indent=2)+'\n',encoding='utf-8')
    temporary.replace(build/MANIFEST)
    return value


def verify_export(build, platform, info):
    path = build/MANIFEST
    if not path.is_file():
        raise RuntimeError('Export this platform before packaging: '+platform)
    value = json.loads(path.read_text(encoding='utf-8'))
    if (value.get('version')!=1 or value.get('platform')!=platform
            or value.get('commit')!=info['commit'] or value.get('godot')!=info['godot']
            or not (build/EXECUTABLES[platform]).is_file()):
        raise RuntimeError('Stale platform export: '+platform)
    if snapshot(build)!=value.get('files'):
        raise RuntimeError('Export files changed after completion: '+platform)
    return value


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stamp',action='store_true',help='Only after all exports completed successfully')
    args = parser.parse_args()
    info = json.loads((ROOT/'data/build_info.json').read_text(encoding='utf-8'))
    for platform in EXECUTABLES:
        build = ROOT/'builds'/platform
        if args.stamp: stamp_export(build,platform,info)
        verify_export(build,platform,info)
    print(json.dumps({'platforms':list(EXECUTABLES),'commit':info['commit'],'verified':True}))


if __name__=='__main__': main()
