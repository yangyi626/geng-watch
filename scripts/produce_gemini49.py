#!/usr/bin/env python3
"""Produce the user's Spec B–D assets, reserving every paid identity once.

Run --execute to submit the prepared list, or --adopt to reuse verified sources.
Credentials and original provider responses remain in the ignored .local tree.
"""
import argparse
import base64
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
PRIVATE = ROOT / '.local/gemini49'
PLAN = ROOT / 'data/media/gemini49_production.json'
sys.path.insert(0, str(ROOT / '.local/gemini49/python'))
sys.path.insert(0, str(ROOT / 'scripts'))
import produce_audio as audio


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def duration(path):
    return float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries',
                 'format=duration', '-of', 'csv=p=0', str(path)], text=True, timeout=30))


def figure_mask(ink):
    """Keep the figure and nearby held props, excluding detached sheet labels."""
    import numpy as np
    from PIL import Image, ImageFilter
    from scipy import ndimage

    # Label the entire sheet once. Repeated Python floodfills over paper grain
    # made a small atlas take minutes and allocated a mask for every ink speck.
    foreground = ndimage.maximum_filter(ink > .035, size=3)
    labels, count = ndimage.label(foreground)
    sizes = np.bincount(labels.ravel())
    sizes[0] = 0
    if not count or sizes.max() < 100:
        raise RuntimeError('No foreground figure found in the sheet')
    boxes = ndimage.find_objects(labels)
    main_id = int(sizes.argmax())
    rows, columns = boxes[main_id - 1]
    width, height = columns.stop - columns.start, rows.stop - rows.start
    keep = np.zeros(count + 1, dtype=bool)
    keep[main_id] = True
    for component_id, box in enumerate(boxes, start=1):
        if box is None or sizes[component_id] < 100:
            continue
        other_rows, other_columns = box
        cx = (other_columns.start + other_columns.stop) / 2
        cy = (other_rows.start + other_rows.stop) / 2
        if (columns.start - .15 * width <= cx <= columns.stop + .15 * width
                and rows.start - .15 * height <= cy <= rows.stop + .15 * height):
            keep[component_id] = True
    alpha = (keep[labels] * np.clip(ink * 1.35, 0, 1) * 255).astype('uint8')
    return Image.fromarray(alpha).filter(ImageFilter.GaussianBlur(.45))


def image_job(definition, execute, proxy):
    from PIL import Image, ImageFilter
    name = definition['name']
    directory = PRIVATE / 'images' / name
    directory.mkdir(parents=True, exist_ok=True)
    identity = directory / 'identity.json'
    response = directory / 'response.json'
    source = directory / 'source.png'
    if not identity.exists():
        if not execute:
            raise RuntimeError(name + ': no retained generation identity')
        job = {'name': name, 'reference': 'geng-gemini49-' + uuid.uuid4().hex,
               'project': 'geng-watch', 'status': 'unknown', 'created_at': audio.stamp()}
        descriptor = os.open(identity, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(descriptor, 'w') as stream:
            json.dump(job, stream)
            stream.flush()
            os.fsync(stream.fileno())
        body = directory / 'request.json'
        audio.write_json(body, definition['payload'])
        key = audio.credentials('minimax-tts')
        command = ['curl', '--disable', '--silent', '--show-error', '--proto', '=https',
                   '--max-time', '180', '--max-filesize', '50000000', '--request', 'POST',
                   '--header', '@-', '--data-binary', '@' + str(body), '--output', str(response),
                   '--write-out', '%{http_code}', 'https://api.minimax.cn/v1/image_generation']
        if proxy:
            command += ['--proxy', proxy]
        result = subprocess.run(command, input='Authorization: Bearer ' + key +
                                '\nContent-Type: application/json\n', text=True,
                                capture_output=True, timeout=190)
        job.update(http_status=result.stdout if result.stdout.isdigit() else None,
                   curl_exit=result.returncode)
        audio.write_json(identity, job)
        if result.returncode or not result.stdout.isdigit() or not 200 <= int(result.stdout) < 300:
            raise RuntimeError(name + ': uncertain/rejected response retained; no replacement POST')
    job = json.loads(identity.read_text())
    if not response.exists():
        raise RuntimeError(name + ': response missing; reconcile original identity')
    data = json.loads(response.read_text())
    if data.get('base_resp', {}).get('status_code') != 0:
        raise RuntimeError(name + ': provider rejection retained; inspect private response')
    job.update(status='generated', trace_id=data.get('id'))
    audio.write_json(identity, job)
    if not source.exists():
        payload = data.get('data', {})
        if payload.get('image_base64'):
            source.write_bytes(base64.b64decode(payload['image_base64'][0], validate=True))
        else:
            urls = payload.get('image_urls', [])
            if not urls:
                raise RuntimeError(name + ': no image result')
            download = directory / 'download-response.json'
            audio.write_json(download, {'choices': [{'message': {'content': urls[0]}}]})
            audio.extract_gateway_audio(download, source, proxy)
    with Image.open(source) as image:
        image.verify()
    job.update(status='succeeded', source_sha256=digest(source))
    audio.write_json(identity, job)
    return name, 'succeeded'


def audio_job(definition, execute, proxy):
    name = definition['name']
    identity = ROOT / '.local/media/audio-jobs' / (name + '.json')
    if not identity.exists():
        if not execute:
            raise RuntimeError(name + ': no retained audio identity')
        audio.submit(name, proxy)
    job = json.loads(identity.read_text())
    deadline = time.monotonic() + 950
    while job['status'] != 'succeeded':
        if job.get('status') in ['failed', 'cancelled'] or not job.get('task_id'):
            raise RuntimeError(name + ': original identity needs reconciliation')
        audio.fetch(name, proxy, wait=False)
        job = json.loads(identity.read_text())
        if job['status'] == 'succeeded':
            break
        if time.monotonic() >= deadline:
            raise RuntimeError(name + ': task retained; polling deadline reached')
        time.sleep(8)
    return name, 'succeeded'


def adopt(plan):
    import numpy as np
    from PIL import Image, ImageFilter
    manifest_path = ROOT / 'data/asset_licenses.json'
    licenses = json.loads(manifest_path.read_text())
    licensed = {item['file']: item for item in licenses['assets']}
    additions = []
    for definition in plan['images']:
        source = PRIVATE / 'images' / definition['name'] / 'source.png'
        job = json.loads(source.with_name('identity.json').read_text())
        refined = PRIVATE / 'refinements' / definition['scene']
        if definition['kind']=='background' and (refined/'identity.json').exists():
            refinement=json.loads((refined/'identity.json').read_text())
            if refinement.get('status')!='succeeded':
                raise RuntimeError('Pending art refinement: '+definition['scene'])
            source=refined/'source.png'
            job=refinement
        if job['status'] != 'succeeded' or digest(source) != job['source_sha256']:
            raise RuntimeError('Unverified art source: ' + definition['name'])
        with Image.open(source) as image:
            image = image.convert('RGB')
            if definition['kind'] == 'background':
                targets = [ROOT / 'assets/art/streets' / (definition['scene'] + '.jpg')]
                targets[0].parent.mkdir(parents=True, exist_ok=True)
                # Remove cinematic letterbox bars and leave a clean game framing.
                rows=np.asarray(image,dtype=np.float32).mean(axis=(1,2))
                content=np.flatnonzero(rows>5)
                if content.size:
                    image=image.crop((0,int(content[0]),image.width,min(int(content[-1])+1,image.height-48)))
                image.resize((1280, 720), Image.Resampling.LANCZOS).save(targets[0], quality=92)
            else:
                targets = []
                for index, part in enumerate(['indoor', 'outdoor']):
                    crop = image.crop((index * image.width // 2, 0,
                                       (index + 1) * image.width // 2, image.height))
                    pixels = np.asarray(crop, dtype=np.float32)
                    ink = np.clip((255 - pixels.min(axis=2) - 12) / 210, 0, 1)
                    if not .015 < float((ink > .1).mean()) < .86:
                        raise RuntimeError('Silhouette sheet needs inspection: ' + definition['name'])
                    alpha = figure_mask(ink)
                    grey=pixels.mean(axis=2,keepdims=True)
                    coloured=np.clip((.75*grey+.25*pixels)*.24,0,255).astype('uint8')
                    silhouette = Image.fromarray(coloured).convert('RGBA')
                    silhouette.putalpha(alpha)
                    box = alpha.getbbox()
                    if not box:
                        raise RuntimeError('Empty silhouette: ' + definition['name'])
                    silhouette = silhouette.crop(box)
                    silhouette.thumbnail((512, 640), Image.Resampling.LANCZOS)
                    target = ROOT / 'assets/art/streets' / (definition['scene'] + '_' + part + '.png')
                    target.parent.mkdir(parents=True, exist_ok=True)
                    silhouette.save(target)
                    targets.append(target)
        for target in targets:
            entry = {'file': str(target.relative_to(ROOT)), 'license': 'CC-BY-4.0',
                     'attribution': '望秦社 / Geng contributors', 'sha256': digest(target),
                     'source': 'User-directed MiniMax generation; independent scene/actor layers',
                     'model':job.get('model','image-01'),
                     'source_reference': job['reference']}
            licensed[entry['file']] = entry
            additions.append(entry)
    media_path = ROOT / 'data/director_v7_media.json'
    media = json.loads(media_path.read_text())
    entries = {item['name']: item for item in media['assets']}
    script_path = ROOT / 'data/director_v7.json'
    script = json.loads(script_path.read_text())
    for definition in plan['audio']:
        identity = ROOT / '.local/media/audio-jobs' / (definition['name'] + '.json')
        job = json.loads(identity.read_text())
        if job['status'] != 'succeeded':
            raise RuntimeError('Unfinished audio: ' + definition['name'])
        item = job['files'][0]
        source = ROOT / item['path']
        if digest(source) != item['sha256']:
            raise RuntimeError('Changed audio source: ' + definition['name'])
        for output in definition['outputs']:
            target = ROOT / output['file']
            target.parent.mkdir(parents=True, exist_ok=True)
            tail = float(output.get('tail_silence_seconds', 0))
            filters = 'loudnorm=I=-20:TP=-3:LRA=8,afade=t=in:d=0.01'
            if 'duration' in output:
                length = output['duration']
                filters = f'atrim=duration={length},asetpts=PTS-STARTPTS,apad=whole_dur={length},atrim=duration={length},' + filters
                filters += f',afade=t=out:st={length-.06}:d=0.06'
            if tail:
                filters += ',apad=pad_dur=' + str(tail)
            temporary = target.with_suffix('.tmp.ogg')
            try:
                correction=0.0
                for attempt in range(3):
                    final_filters=filters+(',volume='+str(correction)+'dB' if correction else '')
                    subprocess.run(['ffmpeg', '-nostdin', '-y', '-v', 'error', '-threads', '1',
                                    '-i', str(source), '-af', final_filters, '-ar', str(output['sample_rate']),
                                    '-ac', str(output['channels']), '-c:a', 'libvorbis', '-q:a', '5',
                                    str(temporary)], check=True, timeout=90)
                    pcm=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-threads','1','-i',str(temporary),'-ac','1','-f','f32le','-']),dtype='<f4')
                    peak=float(20*np.log10(max(float(np.max(np.abs(pcm))),1e-12)))
                    if peak<=-3: break
                    correction += -3.5-peak
                else: raise RuntimeError('Unable to retain audio headroom: '+output['name'])
                audio.probe_audio(temporary)
                temporary.replace(target)
            finally:
                temporary.unlink(missing_ok=True)
            entry = {'name': output['name'], 'file': output['file'], 'sha256': digest(target),
                     'duration': duration(target), 'loop': False, 'license': 'CC-BY-4.0',
                     'attribution': '望秦社 / Geng contributors', 'provider': definition['provider'],
                     'source_reference': job['reference'], 'source_task_id': job.get('task_id'),
                     'sample_rate': output['sample_rate'], 'tail_silence_seconds': tail}
            if definition.get('transcript'):
                entry['transcript'] = definition['transcript']
                script['voices'][output['name']] = definition['transcript']
            entries[entry['name']] = entry
            license_entry = {k: entry[k] for k in ['file','sha256','license','attribution']}
            licensed[entry['file']] = license_entry
            additions.append(entry)
    licenses['assets'] = sorted(licensed.values(), key=lambda item: item['file'])
    media['assets'] = list(entries.values())
    for path, value in [(manifest_path, licenses), (media_path, media), (script_path, script)]:
        audio.write_json(path, value)
    audio.write_json(ROOT / 'data/media/gemini49_assets.json',
                     {'version':'gemini49', 'assets': additions, 'models':plan['model_mapping']})
    return len(additions)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--execute', action='store_true')
    mode.add_argument('--adopt', action='store_true')
    parser.add_argument('--jobs', type=int, default=3)
    parser.add_argument('--proxy', default=None)
    args = parser.parse_args()
    plan = json.loads(PLAN.read_text())
    if plan.get('project') != 'geng-watch':
        raise RuntimeError('Foreign production plan')
    definitions = {item['name']:item for item in plan['audio']}
    audio.definitions = lambda: definitions
    tasks = [(image_job, item) for item in plan['images']] + [(audio_job, item) for item in plan['audio']]
    results = {}
    PRIVATE.mkdir(parents=True, exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, min(args.jobs, 3))) as pool:
        futures = {pool.submit(fn, item, args.execute, args.proxy): item['name'] for fn, item in tasks}
        for future in concurrent.futures.as_completed(futures):
            name = futures[future]
            try:
                _, status = future.result()
                results[name] = status
            except Exception as error:
                results[name] = type(error).__name__ + ': ' + str(error)
            audio.write_json(PRIVATE / 'production-status.json', results)
            print(json.dumps({'name':name, 'status':results[name]}, ensure_ascii=False), flush=True)
    if not all(value == 'succeeded' for value in results.values()):
        return 1
    print(json.dumps({'adopted_assets':adopt(plan)}, ensure_ascii=False), flush=True)
    return 0


if __name__ == '__main__':
    sys.exit(main())
