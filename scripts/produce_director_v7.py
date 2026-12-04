#!/usr/bin/env python3
"""Execute the explicitly authorized v7 audio list, once per reserved identity.

Completed source hashes are reused. Transport uncertainty is retained for
reconciliation, never retried by generating a replacement. No video generation.
"""
from pathlib import Path
import concurrent.futures
import hashlib
import importlib.util
import json
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
PRIVATE = ROOT / '.local/media'


def run_job(pair):
    script, definition = pair
    name = definition['name']
    folder = 'jobs' if script == 'produce_media.py' else 'audio-jobs'
    identity = PRIVATE / folder / (name + '.json')
    log = PRIVATE / 'diagnostics' / (name + '.log')
    log.parent.mkdir(parents=True, exist_ok=True)
    with log.open('a') as stream:
        if not identity.exists():
            result = subprocess.run([sys.executable, str(ROOT / 'scripts' / script), 'submit', name], stdout=stream, stderr=stream)
            if result.returncode:
                return name, 'submission retained; inspect identity and response'
        job = json.loads(identity.read_text())
        if job['status'] != 'succeeded':
            if job.get('task_id'):
                result = subprocess.run([sys.executable, str(ROOT / 'scripts' / script), 'fetch', name, '--wait'], stdout=stream, stderr=stream)
                if result.returncode:
                    return name, 'fetch incomplete; existing identity retained'
            else:
                return name, 'identity has no task ID; reconcile without POST'
    job = json.loads(identity.read_text())
    return name, job['status']


def adopt(pairs):
    module_spec = importlib.util.spec_from_file_location('adopt_v3', ROOT / 'scripts/adopt_opening_v3.py')
    module = importlib.util.module_from_spec(module_spec)
    module_spec.loader.exec_module(module)
    existing=ROOT/'data/director_v7_media.json'
    manifest = json.loads((existing if existing.exists() else ROOT/'data/opening_v5_media.json').read_text())
    entries = {x['name']: x.copy() for x in manifest['assets']}
    voices = json.loads((ROOT / 'data/opening_v5.json').read_text())['voices']
    current_spec=ROOT/'data/director_v7.json'
    if current_spec.exists(): voices.update(json.loads(current_spec.read_text())['voices'])
    for script, definition in pairs:
        folder = 'jobs' if script == 'produce_media.py' else 'audio-jobs'
        job = json.loads((PRIVATE / folder / (definition['name'] + '.json')).read_text())
        if job['status'] != 'succeeded':
            raise RuntimeError('Not complete: ' + definition['name'])
        source_item = job['files'][0]
        source = ROOT / source_item['path']
        assert module.sha(source) == source_item['sha256']
        for output in definition['outputs']:
            target = ROOT / output['file']
            target.parent.mkdir(parents=True, exist_ok=True)
            length = output.get('duration', module.duration(source))
            start=output.get('start',0)
            filters = f'atrim=start={start}:duration={length},asetpts=PTS-STARTPTS,apad=whole_dur={length},atrim=duration={length},loudnorm=I={-22 if script == "produce_media.py" else -18}:TP=-3:LRA=9,afade=t=in:d=0.005,afade=t=out:st={max(0,length-.06)}:d=0.06'
            module.encode(source, target, filters, output.get('channels', 2))
            entry = dict(name=output['name'], file=output['file'], provider=job['provider'], source_reference=job['reference'], source_task_id=job.get('task_id'), source_sha256=source_item['sha256'], sha256=module.sha(target), duration=module.duration(target), loop=output.get('loop', False), edits=f'specified duration excerpt from {start}s; natural source; short boundary fades; normalized and post-encode peak checked')
            entries[entry['name']] = entry
            if definition.get('transcript'):
                voices[entry['name']] = definition['transcript']
    spec = dict(version=7, duration=70, voices=voices, preface_seconds=32, reveal_seconds=2)
    return_voice=ROOT/'assets/audio/opening/chen_return_after_refusal.ogg'
    if return_voice.exists():
        entries['chen_return_after_refusal']=dict(name='chen_return_after_refusal',file=str(return_voice.relative_to(ROOT)),provider='minimax-tts',sha256=module.sha(return_voice),duration=module.duration(return_voice),loop=False,source_reference='opening-2d-chen-return-after-refusal retained completed job')
        voices['chen_return_after_refusal']='昨夜的话，就当我没说。灯还在。'
    (ROOT / 'data/director_v7_media.json').write_text(json.dumps(dict(version=7, assets=list(entries.values())), ensure_ascii=False, indent=2)+'\n')
    (ROOT / 'data/director_v7.json').write_text(json.dumps(spec, ensure_ascii=False, indent=2)+'\n')
    return len(entries)


def main():
    # Audio and music clients share this project's privately stored gateway
    # credential. The value is passed only via the child environment.
    sys.path.insert(0, str(ROOT/'scripts'))
    import produce_audio
    if not os.environ.get('OPENAI_NEXT_API_KEY'):
        os.environ['OPENAI_NEXT_API_KEY'] = produce_audio.credentials('elevenlabs')
    pairs = []
    for filename, script in [('audio_production.json','produce_audio.py'),('production.json','produce_media.py')]:
        for job in json.loads((ROOT/'data/media'/filename).read_text())['jobs']:
            if job['name'].startswith('director-v7-'):
                pairs.append((script, job))
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        results = list(pool.map(run_job, pairs))
    report = dict(results=results, complete=all(s == 'succeeded' for _,s in results))
    if report['complete']:
        report['adopted'] = adopt(pairs)
    (PRIVATE/'diagnostics/director-v7-production.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps(report,ensure_ascii=False))
    return 0 if report['complete'] else 1


if __name__ == '__main__':
    sys.exit(main())
