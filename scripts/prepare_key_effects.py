#!/usr/bin/env python3
"""Build local, attributed Foley from cached licensed recordings. No service calls."""
from pathlib import Path
import hashlib
import json
import subprocess
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
SR = 44100


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read(key):
    path = ROOT / '.local/media/key-sources' / (key + '.source')
    raw = subprocess.check_output(['ffmpeg', '-nostdin', '-v', 'error', '-i', str(path), '-ac', '1', '-ar', str(SR), '-af', 'highpass=f=%d,lowpass=f=8500' % (30 if key == 'drum' else 70), '-f', 'f32le', '-'])
    return np.frombuffer(raw, dtype='<f4').copy(), path


def excerpt(signal, seconds, quiet=False):
    block = max(1, int(.1 * SR))
    length = int(seconds * SR)
    starts = np.arange(0, max(1, len(signal) - length), block)
    values = np.array([np.mean(signal[s:s+length] ** 2) for s in starts])
    if quiet:
        values[values < max(values.max() * .01, 1e-12)] = np.inf
    start = int(starts[np.argmin(values) if quiet else np.argmax(values)])
    result = signal[start:start+length].copy()
    if len(result) < length: result = np.pad(result, (0, length - len(result)))
    return result


def save(name, signal, peak=.6, loop=False):
    signal = np.nan_to_num(signal)
    signal -= np.mean(signal)
    signal *= peak / max(1e-8, np.max(np.abs(signal)))
    edge = min(int(.04 * SR), len(signal) // 4)
    ramp = np.linspace(0, 1, edge)
    if signal.ndim == 2: ramp = ramp[:, None]
    signal[:edge] *= ramp
    signal[-edge:] *= ramp[::-1]
    private = ROOT / '.local/media/key-sources' / (name + '.wav')
    with wave.open(str(private), 'wb') as out:
        out.setnchannels(2 if signal.ndim == 2 else 1)
        out.setsampwidth(2)
        out.setframerate(SR)
        out.writeframes((signal * 32767).astype('<i2').tobytes())
    output = ROOT / 'assets/audio' / (name + '.ogg')
    subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', str(private), '-c:a', 'libvorbis', '-q:a', '5', '-fflags', '+bitexact', '-map_metadata', '-1', str(output)], check=True, capture_output=True)
    subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-i', str(output), '-f', 'null', '-'], check=True, capture_output=True)
    return {'name': name, 'file': str(output.relative_to(ROOT)), 'duration': len(signal) / SR, 'sha256': digest(output), 'loop': loop, 'field_source': True}


def main():
    source_path = ROOT / 'data/key_effect_sources.json'
    sources = json.loads(source_path.read_text())
    signals = {}
    for key, source in sources.items():
        signals[key], path = read(key)
        value = digest(path)
        if source.get('sha256') and source['sha256'] != value:
            raise ValueError('Recording changed: ' + key)
        source['sha256'] = value
    outputs = []
    water = excerpt(signals['water'], 5)
    for name, count in [('oar', 1), ('oar_group', 3)]:
        signal = np.zeros(6 * SR)
        for beat, at in enumerate([.25, 1.95, 3.65]):
            for layer in range(count):
                offset = int((.1 + layer * .8 + beat * .4) * SR)
                grain = water[offset:offset+int(.8*SR)].copy()
                t = np.arange(len(grain)) / SR
                envelope = np.sin(np.pi * np.arange(len(grain)) / len(grain)) ** .7
                grain *= envelope
                grain += .035 * np.sin(2*np.pi*(92+layer*9)*t) * np.exp(-t*5) * envelope
                start = int((at + layer*.045)*SR)
                signal[start:start+len(grain)] += grain
        outputs.append(('water', save(name, signal, .64), 'Recorded water grains arranged as strokes, with original damped wooden-body layer; three coordinated layers for the group sample', True))
    metal = excerpt(signals['metal'], 3.5)
    outputs.append(('metal', save('metal', metal, .50), 'Public-domain coin/metal collisions, short isolated excerpt and reduced level', False))
    attack = excerpt(signals['drum'], .18)
    attack *= np.exp(-np.arange(len(attack))/SR*16)
    t = np.arange(int(2.4*SR)) / SR
    drum = sum(w*np.sin(2*np.pi*f*t)*np.exp(-t*d) for f,w,d in [(67,1,3.1),(108,.52,4.7),(148,.31,5.2),(183,.21,6.5),(257,.13,9)])
    drum[:len(attack)] += attack / max(1e-8,np.max(np.abs(attack))) * .9
    outputs.append(('drum', save('drum', drum, .86), 'One isolated CC0 live taiko attack blended with original damped hide resonance; one strike only', True))
    outputs.append(('bird', save('bird', excerpt(signals['bird'],5), .42), 'CC0 gull flight-call excerpt, band limited and faded', False))
    wind = excerpt(signals['wind'], 8, quiet=True)
    outputs.append(('wind', save('wind', wind.copy(), .28), 'Quiet field-recording excerpt, rumble filtered and faded', False))
    stereo = np.column_stack((wind, np.roll(wind, int(.012*SR))))
    outputs.append(('wind', save('wind_bed', stereo, .25, True), 'Same field recording widened gently and edited into an eight-second ambience loop', False))
    path = ROOT / 'data/audio_manifest.json'
    manifest = json.loads(path.read_text())
    entries = {e.get('name',Path(e['file']).stem):e for e in manifest['assets']}
    for key, entry, edits, original in outputs:
        source = sources[key]
        entry.update(source='licensed recording / recording-based Foley', source_key=key, source_sha256=source['sha256'], author=source['author'], page=source['page'], license=source['license'], license_url=source['license_url'], edits=edits)
        if original: entry['original_layer_license'] = 'MIT'
        entries[entry['name']] = entry
    manifest['assets'] = list(entries.values())
    path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
    source_path.write_text(json.dumps(sources,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps({'prepared_effects':len(outputs),'network_requests':0}))


if __name__ == '__main__':
    main()
