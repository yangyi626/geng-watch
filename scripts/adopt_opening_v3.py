#!/usr/bin/env python3
"""Adopt verified v3 provider results; never submit generation requests."""
import hashlib
import json
import re
import shutil
import subprocess
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
PRIVATE = ROOT / '.local/media'


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def duration(path):
    return float(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', str(path)], text=True))


def encode(source, target, filters, channels=1):
    target.parent.mkdir(parents=True, exist_ok=True)
    # Vorbis can overshoot PCM peaks. Leave3dB headroom after loudness gain;
    # do not let short generated transients hit full scale during adoption.
    filters += ',aresample=44100,alimiter=limit=0.707946:level=false:attack=1:release=20:latency=true'
    extra_gain = 1.0
    for attempt in range(3):
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', str(source), '-af', filters+f',volume={extra_gain}', '-ar', '44100', '-ac', str(channels), '-c:a', 'libvorbis', '-q:a', '5', str(target)], check=True)
        decoded = subprocess.check_output(['ffmpeg','-v','error','-i',str(target),'-f','f32le','-'])
        peak = float(np.abs(np.frombuffer(decoded,dtype='<f4')).max())
        if peak <= .84:
            return
        extra_gain *= .79 / peak
    raise RuntimeError(f'Post-Vorbis peak guard failed for {target.name}')


def main():
    old = json.loads((ROOT / 'data/opening_media.json').read_text())
    keep = {'chen_01_lamp', 'chen_04_stick', 'chen_05_duty', 'chen_night1_01', 'chen_night1_02', 'chen_morning1_a', 'chen_morning1_b', 'chen_morning1_leave', 'bell', 'music_morning_peace'}
    entries = {a['name']: a.copy() for a in old['assets'] if a['name'] in keep}
    plan = json.loads((ROOT / 'data/media/audio_production.json').read_text())
    for definition in plan['jobs']:
        if not definition['name'].startswith('opening-v3-'):
            continue
        job = json.loads((PRIVATE / 'audio-jobs' / (definition['name'] + '.json')).read_text())
        assert job['status'] == 'succeeded', job['name']
        source_data = job['files'][0]
        source = ROOT / source_data['path']
        assert sha(source) == source_data['sha256']
        for out in definition['outputs']:
            target = ROOT / out['file']
            filters = []
            edits = []
            encode_source = source
            requested_length = out.get('duration')
            if out['name'] == 'dog_bark':
                # The provider returned two natural barks, not the requested
                # 3 / pause / 2 rhythm. Arrange those same recorded attacks;
                # the flow's five-bark rhythm takes priority over table's2s.
                raw = subprocess.check_output(['ffmpeg','-v','error','-i',str(source),'-ac','1','-ar','44100','-f','f32le','-'])
                x = np.frombuffer(raw,dtype='<f4')
                snippets = [x[int(.07*44100):int(.45*44100)].copy(),x[int(.67*44100):int(1.05*44100)].copy()]
                rhythm = np.zeros(3*44100)
                for i, at in enumerate([.04,.50,.96,1.94,2.40]):
                    bark = snippets[i%2].copy()
                    bark[:220] *= np.linspace(0,1,220)
                    bark[-441:] *= np.linspace(1,0,441)
                    first = int(at*44100)
                    rhythm[first:first+len(bark)] += bark
                encode_source = PRIVATE / 'audio-sources/opening-v3-dog-bark/five-barks.wav'
                with wave.open(str(encode_source),'wb') as output:
                    output.setnchannels(1); output.setsampwidth(2); output.setframerate(44100)
                    peak = max(1,float(np.abs(rhythm).max()))
                    output.writeframes((rhythm/peak*.9*32767).astype('<i2').tobytes())
                requested_length = 3.0
                edits.append('same generated natural attacks arranged at0.04,0.50,0.96,1.94,2.40s: three barks, longer pause, two barks;3s flow overrides2s table')
            if requested_length:
                # Keep the loudest short event, including a little leading air.
                length = requested_length
                start = 0.0
                if length < 1:
                    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(source), '-ac', '1', '-ar', '8000', '-f', 'f32le', '-'])
                    samples = np.frombuffer(raw, dtype='<f4')
                    window = min(int(length * 8000), len(samples))
                    energy = np.convolve(samples * samples, np.ones(window), mode='valid')
                    start = max(0, int(energy.argmax()) / 8000 - .025)
                filters += [f'atrim=start={start}:duration={length}', 'asetpts=PTS-STARTPTS']
                edits.append(f'trim {length}s from {start:.4f}s; short events selected by maximum window energy')
            filters += ['loudnorm=I=-20:TP=-2:LRA=8'] if job['provider'] == 'minimax-tts' else ['loudnorm=I=-18:TP=-2:LRA=9']
            if requested_length:
                length = requested_length
                filters += [f'afade=t=in:d=0.003', f'afade=t=out:st={max(0,length-.015)}:d=0.015']
            encode(encode_source, target, ','.join(filters), out.get('channels', 1))
            edits.append('loudness normalized; final PCM limiter -3dB with latency compensation before Vorbis encoding')
            entries[out['name']] = dict(name=out['name'], file=out['file'], provider=job['provider'], job=job['name'], source_reference=job['reference'], source_sha256=sha(source), sha256=sha(target), duration=duration(target), loop=out.get('loop', False), edits='; '.join(edits))
            if 'transcript' in job:
                entries[out['name']]['transcript'] = job['transcript']
    for name, source_name, author, url in [
        ('ocean_waves_bed', 'ocean-cc0.mp3', 'L.Finck', 'https://freesound.org/people/L.Finck/sounds/636552/'),
        ('wind_soft', 'wind-cc0.mp3', 'dhallcomposer', 'https://freesound.org/people/dhallcomposer/sounds/697217/'),
    ]:
        page = ROOT / '.local/review/opening-v3' / ('sea-cc0.html' if name == 'ocean_waves_bed' else 'wind-cc0.html')
        assert 'creativecommons.org/publicdomain/zero/1.0' in page.read_text()
        source = PRIVATE / 'audio-sources' / source_name
        assert duration(source) > 20
        # Overlap the beginning and end by 2 seconds, creating a clean loop seam.
        raw = subprocess.check_output(['ffmpeg','-v','error','-i',str(source),'-t','24','-ac','2','-ar','44100','-f','f32le','-'])
        samples = np.frombuffer(raw,dtype='<f4').reshape(-1,2)
        assert len(samples) == 24*44100
        n = 2*44100
        ramp = np.linspace(0,1,n)[:,None]
        seam = samples[-n:]*(1-ramp)+samples[:n]*ramp
        loop = np.concatenate([samples[n:-n],seam])
        private_loop = PRIVATE / 'audio-sources' / (name+'-loop.wav')
        with wave.open(str(private_loop),'wb') as out:
            out.setnchannels(2); out.setsampwidth(2); out.setframerate(44100)
            out.writeframes((np.clip(loop,-1,1)*32767).astype('<i2').tobytes())
        target = ROOT / 'assets/audio/environment' / (name + '.ogg')
        encode(private_loop, target, 'loudnorm=I=-18:TP=-2:LRA=8', 2)
        entries[name] = dict(name=name, file=str(target.relative_to(ROOT)), provider='CC0 field recording', author=author, source_url=url, license='CC0-1.0', license_url='https://creativecommons.org/publicdomain/zero/1.0/', source_sha256=sha(source), sha256=sha(target), duration=duration(target), loop=True, edits='first24s,2s cyclic crossfade,44.1kHz stereo Vorbis,loudness normalized')
    foot = next(a.copy() for a in old['assets'] if a['name'] == 'footsteps')
    dest = ROOT / 'assets/audio/environment/footsteps.ogg'
    shutil.copyfile(ROOT / foot['file'], dest)
    foot['file'] = str(dest.relative_to(ROOT))
    foot['sha256'] = sha(dest)
    entries['footsteps'] = foot
    voices = {n: a['transcript'] for n, a in entries.items() if 'transcript' in a}
    (ROOT / 'data/opening_v3.json').write_text(json.dumps(dict(version=3, voices=voices, duration=90, shot_ids=['title','lamp','sea','oar','stick','watch','morning']), ensure_ascii=False, indent=2) + '\n')
    (ROOT / 'data/opening_v3_media.json').write_text(json.dumps(dict(version=3, assets=list(entries.values())), ensure_ascii=False, indent=2) + '\n')
    cut_drum()
    print(f'Adopted {len(entries)} verified audio assets and RGBA512 drum; no network submissions.')


def cut_drum():
    source = PRIVATE / 'image-sources/opening-v3-drum/source.png'
    img = Image.open(source).convert('RGBA')
    # Retain the generated face/rim/fastenings; remove the unwanted stand,
    # painted checkerboard and floor shadow. Supersampled matte gives real alpha.
    factor = 3
    matte = Image.new('L', (1024 * factor, 1024 * factor))
    draw = ImageDraw.Draw(matte)
    draw.ellipse(tuple(int(x * factor) for x in (135, 70, 887, 833)), fill=255)
    for box in [(474,50,538,123), (116,432,178,493), (843,423,902,481), (180,206,231,276), (780,205,830,275)]:
        draw.rounded_rectangle(tuple(int(x * factor) for x in box), radius=9*factor, fill=255)
    matte = matte.resize((1024,1024), Image.Resampling.LANCZOS)
    rgb = np.asarray(img)[:,:,:3].astype(float)
    # Remove painted white/checker pixels around the irregular iron hardware.
    # Protect the colored leather and ink outline; the provider's source is RGB.
    light = rgb.min(axis=2)
    neutral = rgb.max(axis=2)-light < 42
    background = Image.fromarray(((light > 150) & neutral).astype('uint8')*255)
    ImageDraw.floodfill(background,(0,0),128)
    exterior = np.asarray(background) == 128
    alpha = np.asarray(matte).copy()
    alpha[exterior] = 0
    yy,xx = np.ogrid[:1024,:1024]
    outside_face = ((xx-510)/342)**2+((yy-450)/346)**2 > 1
    alpha[outside_face & neutral & (light > 150)] = 0
    matte = Image.fromarray(alpha).filter(ImageFilter.MinFilter(3))
    img.putalpha(matte)
    img = img.crop((104,40,912,848)).resize((488,488), Image.Resampling.LANCZOS)
    result = Image.new('RGBA', (512,512))
    result.alpha_composite(img, (12,12))
    target = ROOT / 'assets/art/drum_ui.png'
    result.save(target)
    job = json.loads((PRIVATE / 'image-jobs/opening-v3-drum.json').read_text())
    meta = dict(file='assets/art/drum_ui.png', provider='MiniMax image-01', source_sha256=sha(source), sha256=sha(target), size=[512,512], mode='RGBA', edits='local antialiased drum-face matte; remove stand, background and floor shadow; resize512', reference=job.get('reference','opening-v3-drum'))
    (ROOT / 'data/media/drum_ui.json').write_text(json.dumps(meta, ensure_ascii=False, indent=2)+'\n')
    preview = Image.new('RGBA', (512,512), '#15202a')
    preview.alpha_composite(result)
    preview.convert('RGB').save(ROOT / '.local/review/opening-v3/drum-matte.jpg')


if __name__ == '__main__':
    main()
