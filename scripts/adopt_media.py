#!/usr/bin/env python3
"""Adopt already generated local media. This command makes no network requests."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
PRIVATE = ROOT / '.local/media'


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def verified_source(job, index=0):
    if job.get('status') != 'succeeded':
        raise ValueError('Job is not succeeded: ' + job['name'])
    item = job['files'][index]
    path = (ROOT / item['path']).resolve()
    if not path.is_relative_to(PRIVATE.resolve()) or not path.is_file() or digest(path) != item['sha256']:
        raise ValueError('Source is missing or changed: ' + job['name'])
    return path, item


def probe(path, kind):
    result = subprocess.run(['ffprobe', '-v', 'error', '-show_streams', '-show_format', '-of', 'json', str(path)], capture_output=True, text=True, check=True)
    data = json.loads(result.stdout)
    if not any(s['codec_type'] == kind for s in data['streams']):
        raise ValueError('No expected stream in ' + str(path))
    subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-threads', '2', '-i', str(path), '-map', '0:a:0' if kind == 'audio' else '0:v:0', '-f', 'null', '-'], check=True, capture_output=True)
    return float(data['format']['duration'])


def audio(source, output, lufs, channels=1, start=0, duration=None):
    output.parent.mkdir(parents=True, exist_ok=True)
    command = ['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', str(source)]
    if start: command += ['-ss', str(start)]
    if duration: command += ['-t', str(duration)]
    filters = 'highpass=f=40,loudnorm=I=%s:TP=-3:LRA=10,afade=t=in:d=%s' % (lufs, 1.5 if duration else .04)
    if duration:
        filters += ',afade=t=out:st=%s:d=1.5' % max(0, duration - 1.5)
    command += ['-map', '0:a:0', '-vn', '-af', filters, '-ac', str(channels), '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '5', '-fflags', '+bitexact', '-map_metadata', '-1', str(output)]
    subprocess.run(command, check=True, capture_output=True)
    return probe(output, 'audio')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--music-candidate', type=int, choices=[1, 2], default=1)
    parser.add_argument('--effects-source', choices=['field', 'elevenlabs'], default='field')
    args = parser.parse_args()
    plan = json.loads((ROOT / 'data/media/audio_production.json').read_text())
    manifest = json.loads((ROOT / 'data/audio_manifest.json').read_text())
    entries = {x.get('name', Path(x['file']).stem): x for x in manifest['assets']}
    adopted = []
    for definition in plan['jobs']:
        if definition['provider'] == 'elevenlabs' and args.effects_source == 'field':
            for output in definition['outputs']:
                entry = entries.get(output['name'], {})
                path = ROOT / output['file']
                if not entry.get('field_source') or not path.is_file() or digest(path) != entry.get('sha256'):
                    raise ValueError('Prepare the licensed Foley before adoption: ' + output['name'])
                adopted.append(entry)
            continue
        job = json.loads((PRIVATE / 'audio-jobs' / (definition['name'] + '.json')).read_text())
        source, item = verified_source(job)
        for output in definition['outputs']:
            path = (ROOT / output['file']).resolve()
            if not path.is_relative_to((ROOT / 'assets/audio').resolve()):
                raise ValueError('Invalid audio target')
            duration = audio(source, path, output['lufs'], output['channels'])
            entry = {'name': output['name'], 'file': output['file'], 'source': 'AI-generated audio from the user-authorized API', 'provider': job['provider'], 'model': job['payload'].get('model', job['payload'].get('model_id')), 'source_sha256': item['sha256'], 'source_reference': job['reference'], 'license': 'Generated media: provider output terms; see MEDIA_CREDITS.md', 'duration': duration, 'sha256': digest(path), 'loop': output.get('loop', False), 'edits': '44.1 kHz Vorbis, channel conversion, 40 Hz highpass, loudness/peak normalization and short entrance fade'}
            if job.get('transcript'): entry['transcript'] = job['transcript']
            entries[output['name']] = entry
            adopted.append(entry)
    music_job = json.loads((PRIVATE / 'jobs/dawn-theme-v1.json').read_text())
    music_source, music_item = verified_source(music_job, args.music_candidate - 1)
    for name, start, length in [('dawn_music', 8, 27), ('ending_music', 0, 90)]:
        path = ROOT / 'assets/audio' / (name + '.ogg')
        duration = audio(music_source, path, -22, 2, start, length)
        entry = {'name': name, 'file': str(path.relative_to(ROOT)), 'provider': 'suno', 'model': 'suno-v6', 'source': 'AI-generated instrumental score; user-authorized Suno task', 'source_task_id': music_job['task_id'], 'source_sha256': music_item['sha256'], 'candidate': args.music_candidate, 'license': 'Generated media: provider output terms; see MEDIA_CREDITS.md', 'duration': duration, 'sha256': digest(path), 'edits': 'excerpt, 44.1 kHz stereo Vorbis, -22 LUFS/-3 dBTP normalization, entrance and ending fades'}
        entries[name] = entry
        adopted.append(entry)
    for outcome, job_name in [('quiet', 'dawn-quiet-v2'), ('breach', 'dawn-breach-v2')]:
        job = json.loads((PRIVATE / 'jobs' / (job_name + '.json')).read_text())
        source, item = verified_source(job)
        path = ROOT / 'assets/video' / (outcome + '.ogv')
        path.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', str(source), '-t', '12', '-an', '-vf', 'scale=1280:720:flags=lanczos', '-r', '24', '-c:v', 'libtheora', '-q:v', '7', '-fflags', '+bitexact', '-map_metadata', '-1', str(path)], check=True, capture_output=True)
        adopted.append({'name': outcome, 'file': str(path.relative_to(ROOT)), 'provider': 'minimax', 'model': 'MiniMax-H3', 'source_task_id': job['task_id'], 'source_sha256': item['sha256'], 'duration': probe(path, 'video'), 'sha256': digest(path), 'license': 'Generated media: provider output terms; see MEDIA_CREDITS.md', 'edits': 'trimmed to authorized 12 seconds, silent 1280x720/24fps Ogg Theora'})
    manifest['assets'] = list(entries.values())
    manifest['notes'] = 'Local field recordings, generated Foley and Mandarin speech; Suno score plays during dawn/ending only. Runtime is fully offline. See AUDIO_CREDITS.md and MEDIA_CREDITS.md.'
    (ROOT / 'data/audio_manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')
    (ROOT / 'data/media_manifest.json').write_text(json.dumps({'version': 1, 'assets': adopted}, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps({'adopted_assets': len(adopted), 'music_candidate': args.music_candidate, 'network_requests': 0}))


if __name__ == '__main__':
    main()
