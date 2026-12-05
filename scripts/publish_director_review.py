#!/usr/bin/env python3
"""Publish only reviewed, non-secret game evidence to the user's video host."""
from pathlib import Path
import argparse
import json
import shutil


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--root',type=Path,required=True)
    parser.add_argument('--public',type=Path,required=True)
    parser.add_argument('--routes',nargs='+',required=True)
    args=parser.parse_args()
    for route in args.routes:
        source=args.root/'review'/route
        author=json.loads((source/'author-review.json').read_text())
        assert author['status']=='reviewed',route
        for mode in ['semantic','audio']:
            assert json.loads((source/(mode+'-review.json')).read_text())['coverage_complete'],(route,mode)
        target=args.public/'qa'/route
        target.mkdir(parents=True,exist_ok=True)
        target.chmod(0o755)
        safe=['summary.json','seconds.json','semantic-review.json','audio-review.json','alignment.json','author-review.json']
        safe += [name for name in ['perception.json','music-review.json'] if (source/name).exists()]
        safe+=json.loads((source/'summary.json').read_text())['contact_sheets']
        for name in safe:
            dest=target/name
            shutil.copyfile(source/name,dest)
            dest.chmod(0o644)
        shutil.copytree(source/'frames',target/'frames',dirs_exist_ok=True)
        for path in (target/'frames').rglob('*'):
            path.chmod(0o755 if path.is_dir() else 0o644)
        (target/'frames').chmod(0o755)
        print(route,'reviewed evidence published')


if __name__=='__main__':main()
