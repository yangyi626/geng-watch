#!/usr/bin/env python3
"""Download attributed real recordings and create deterministic in-game edits.

Run AFTER generate_native_assets.py. Requires numpy and ffmpeg. Source files are
cached outside the repository. A proxy may be passed with --proxy if needed.
Adapted dog.ogg remains CC BY-SA 3.0; see AUDIO_CREDITS.md.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SR = 44100


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--proxy')
    parser.add_argument('--cache', type=Path, default=Path.home() / '.cache/geng-field-recordings')
    args = parser.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    sources = json.loads((ROOT / 'data/field_sources.json').read_text())
    manifest_path = ROOT / 'data/audio_manifest.json'
    manifest = json.loads(manifest_path.read_text())
    entries = {e.get('name', Path(e['file']).stem): e for e in manifest['assets']}
    for key, source in sources.items():
        cache = args.cache / (key + '.source')
        if not cache.exists() or cache.stat().st_size == 0:
            cmd = ['curl', '-fL', '--retry', '2', '--connect-timeout', '20', '--max-time', '180',
                   '-A', 'GengWatch/1.0 (open-source game; attribution retained)']
            if args.proxy:
                cmd += ['--proxy', args.proxy]
            subprocess.run(cmd + ['-o', str(cache) + '.tmp', source['url']], check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
            Path(str(cache) + '.tmp').replace(cache)
        source_hash = hashlib.sha256(cache.read_bytes()).hexdigest()
        if source.get('sha256') and source['sha256'] != source_hash:
            raise ValueError(f'{key}: downloaded source hash does not match')
        source['sha256'] = source_hash
        # Keep spatial placement in Godot rather than bake direction into files.
        raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(cache), '-ac', '1',
                                       '-ar', str(SR), '-af', 'highpass=f=70,lowpass=f=8500',
                                       '-f', 'f32le', '-'])
        signal = np.frombuffer(raw, dtype='<f4').copy()
        if signal.size < SR // 10:
            raise ValueError(f'{key}: source is unexpectedly short')
        if key == 'steps':
            # The source is one recorded step. Space six strikes naturally,
            # retaining its gravel attack rather than looping a short click.
            stride = int(SR * .72)
            sequence = np.zeros(stride * 6 + signal.size)
            for step in range(6):
                start = step * stride
                sequence[start:start + signal.size] += signal * (1.0 if step % 2 == 0 else .82)
            signal = sequence
        edits = [('sea_bed', 28, .55), ('surf', 8, .64)] if key == 'sea' else [(key, 6, .64 if key == 'dog' else .57)]
        for name, seconds, peak in edits:
            clip = signal[:min(signal.size, int(seconds * SR))].copy()
            if name == 'sea_bed':
                # Crossfade the tail into the head so the loop crosses continuously.
                overlap = min(SR * 2, clip.size // 4)
                ramp = np.linspace(0, 1, overlap)
                seam = clip[-overlap:] * (1 - ramp) + clip[:overlap] * ramp
                clip = np.concatenate([seam, clip[overlap:-overlap]])
            else:
                n = min(SR // 5, clip.size // 4)
                clip[:n] *= np.linspace(0, 1, n)
                clip[-n:] *= np.linspace(1, 0, n)
            clip *= peak / max(.001, np.max(np.abs(clip)))
            output = ROOT / f'assets/audio/{name}.ogg'
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR),
                            '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '6', str(output)],
                           input=clip.astype('<f4').tobytes(), check=True)
            entries[name] = {'name': name, 'file': f'assets/audio/{name}.ogg',
                             'seconds': round(clip.size / SR, 3), 'type': 'adapted field recording',
                             'source': key, 'author': source['author'], 'license': source['license'],
                             'page': source['page'], 'source_sha256': source_hash,
                             'edits': 'mono, resampled 44.1 kHz, 70–8500 Hz band limit, trimmed, faded/loop crossfade, peak normalized',
                             'sha256': hashlib.sha256(output.read_bytes()).hexdigest()}
    manifest['assets'] = list(entries.values())
    manifest['notes'] = 'Sea, surf, dog and steps use attributed real recordings. Other sounds and sparse dawn music are authored synthesis. No MiniMax/Suno generation.'
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')
    (ROOT / 'data/field_sources.json').write_text(json.dumps(sources, ensure_ascii=False, indent=2) + '\n')
    print('Prepared four field-recording edits; hashes and source licenses saved.')


if __name__ == '__main__':
    main()
