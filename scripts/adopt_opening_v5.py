#!/usr/bin/env python3
"""Adopt six completed v5 jobs. No provider calls; all sources hash verified."""
from pathlib import Path
import importlib.util
import json
import shutil

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('v3', ROOT / 'scripts/adopt_opening_v3.py')
v3 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(v3)


def main():
    old_path = ROOT / 'data/opening_v3_media.json'
    old = json.loads(old_path.read_text())
    hit = next(a for a in old['assets'] if a['name'] == 'drum_hit')
    legacy = ROOT / 'assets/audio/ui/drum_hit_v3.ogg'
    if not legacy.exists():
        source = ROOT / hit['file']
        assert v3.sha(source) == hit['sha256']
        shutil.copyfile(source, legacy)
    assert v3.sha(legacy) == hit['sha256']
    hit['file'] = str(legacy.relative_to(ROOT))
    old_path.write_text(json.dumps(old, ensure_ascii=False, indent=2) + '\n')
    entries = {a['name']: a.copy() for a in old['assets']}
    entries['drum_hit_legacy'] = entries.pop('drum_hit')
    entries['drum_hit_legacy']['name'] = 'drum_hit_legacy'
    for name in ['drum_far', 'drum_mid', 'drum_near', 'drum_hit', 'guqin_open', 'guqin_tension']:
        job_name = 'opening-v5-' + name.replace('_', '-')
        music = name.startswith('guqin_')
        folder = 'jobs' if music else 'audio-jobs'
        job = json.loads((ROOT / '.local/media' / folder / (job_name + '.json')).read_text())
        assert job['status'] == 'succeeded', job_name
        index = 1 if name == 'guqin_tension' else 0
        item = job['files'][index]
        source = ROOT / item['path']
        assert v3.sha(source) == item['sha256']
        length = 6 if name == 'guqin_tension' else 3
        start = .10 if name == 'guqin_tension' else (.13 if name == 'guqin_open' else 0)
        target = ROOT / ('assets/audio/music' if music else 'assets/audio/ui') / (name + '.ogg')
        filters = f'atrim=start={start}:duration={length},asetpts=PTS-STARTPTS,apad=whole_dur={length},atrim=duration={length},loudnorm=I={-22 if music else -18}:TP=-3:LRA=9,afade=t=in:d=0.005,afade=t=out:st={length-.12}:d=0.12'
        v3.encode(source, target, filters, 2 if music else 1)
        entries[name] = dict(name=name, file=str(target.relative_to(ROOT)), provider=job['provider'], job=job_name, source_reference=job['reference'], source_task_id=job.get('task_id'), source_sha256=item['sha256'], candidate=index+1, duration=v3.duration(target), sha256=v3.sha(target), loop=False, edits=f'excerpt from{start}s to{start+length}s, short fades, loudness normalization,PCM limiter and post-Vorbis peak guard')
    manifest = dict(version=5, assets=list(entries.values()))
    (ROOT / 'data/opening_v5_media.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')
    spec = json.loads((ROOT / 'data/opening_v3.json').read_text())
    spec.update(version=5, scope='new-game to consent options', preface_seconds=24, reveal_seconds=2)
    (ROOT / 'data/opening_v5.json').write_text(json.dumps(spec, ensure_ascii=False, indent=2) + '\n')
    print(f'Adopted6 new sources;{len(entries)} total resources, all reused resources retained. No generation request.')


if __name__ == '__main__':
    main()
