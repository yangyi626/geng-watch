#!/usr/bin/env python3
"""Reproducible authored materials and Foley. No cloud credentials or runtime AI.

Fallback Foley is physical/modal synthesis, explicitly identified as such in the
manifest. Field recordings, when present, are mixed by prepare_field_recordings.py.
"""
from pathlib import Path
import hashlib
import json
import subprocess
import wave
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
TEX = ROOT / 'assets/textures'
AUDIO = ROOT / 'assets/audio'
RNG = np.random.default_rng(20261203)
SR = 44100
N = 512


def noise(n, scale):
    a = RNG.uniform(0, 255, (scale, scale)).astype('uint8')
    return np.asarray(Image.fromarray(a).resize((n, n), Image.Resampling.BICUBIC), dtype=float) / 255


def material(name, base, height, roughness=0.85, variation=0.3):
    h = (height - height.min()) / max(1e-6, np.ptp(height))
    color = np.clip(np.array(base)[None, None, :] * (1 - variation / 2 + variation * h[:, :, None]), 0, 255)
    Image.fromarray(color.astype('uint8')).save(TEX / (name + '.png'))
    dx, dy = np.gradient(h)
    normal = np.dstack((-dy * 7, dx * 7, np.ones_like(h)))
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    Image.fromarray(((normal * 0.5 + 0.5) * 255).astype('uint8')).save(TEX / (name + '_normal.png'))
    Image.fromarray(np.clip((roughness + (h - .5) * .18) * 255, 0, 255).astype('uint8')).save(TEX / (name + '_roughness.png'))


def textures():
    TEX.mkdir(parents=True, exist_ok=True)
    y, x = np.mgrid[:N, :N]
    grain = sum(noise(N, s) / (i + 1) for i, s in enumerate([8, 24, 80, 256]))
    stone = grain.copy()
    # Irregular staggered masonry, weather stains and pitted stone.
    for row in range(8):
        lo, hi = row * 64, (row + 1) * 64
        offset = 32 if row % 2 else 0
        stone[lo:lo + 4] = 0.12
        joints = ((x[lo:hi] + offset) % 128) < 4
        stone[lo:hi][joints] = 0.12
        stone[lo + 4:lo + 8] *= .65
    material('masonry', [133, 142, 133], stone, .83, .75)
    material('stone', [116, 128, 123], grain + .18 * np.sin(x / 45 + grain * 8), .78, .6)
    wood = .4 * np.sin(x * .28 + np.sin(y * .012) * 2 + noise(N, 12) * 6)
    wood += .22 * np.sin(x * .8 + noise(N, 8) * 12) + .6 * noise(N, 180)
    wood[:, (x[0] % 128) < 4] -= 1
    material('wood', [97, 69, 45], wood, .88, .7)
    plaster = .6 * grain + .5 * noise(N, 6)
    plaster += .3 * np.cos(y / 130)
    material('plaster', [170, 166, 141], plaster, .96, .3)
    tiles = np.cos(x * np.pi / 20) * .3 + grain * .35
    tiles[(y % 64) < 4] -= .5
    material('tiles', [69, 83, 85], tiles, .85, .6)
    rad = np.sqrt(((x - 256) / 360) ** 2 + ((y - 256) / 360) ** 2)
    leather = noise(N, 256) * .25 + noise(N, 12) * .22 + .7 * (1 - rad)
    leather += .05 * np.sin(rad * 85)
    material('leather', [177, 143, 97], leather, .76, .5)
    material('paper', [196, 166, 112], noise(N, 256) * .3 + noise(N, 16), .95, .23)
    # Soft water reflection mask / smoke billboard.
    xx = (x - 256) / 256
    yy = (y - 256) / 256
    alpha = np.clip((1 - (xx ** 2 + yy ** 2)) * .32, 0, 1) ** 2
    a = np.zeros((N, N, 4), dtype='uint8')
    a[:, :, :3] = [136, 166, 171]
    a[:, :, 3] = (alpha * 255).astype('uint8')
    Image.fromarray(a).save(TEX / 'mist.png')


def smooth_noise(length, cutoff=1200, seed=None):
    rng = RNG if seed is None else np.random.default_rng(seed)
    a = rng.normal(0, 1, length)
    freq = np.fft.rfftfreq(length, 1 / SR)
    spectrum = np.fft.rfft(a)
    spectrum /= np.sqrt(1 + (freq / cutoff) ** 6)
    result = np.fft.irfft(spectrum, n=length)
    return result / max(np.std(result), 1e-8)


def timeline(sec):
    return np.arange(round(sec * SR)) / SR


def write_sound(name, data, peak=.7, loop=False):
    data = np.nan_to_num(data)
    # Remove subsonic DC; gentle edges prevent digital clicks.
    data -= np.mean(data, axis=0)
    data *= peak / max(np.max(np.abs(data)), 1e-6)
    edge = min(2205, len(data) // 8)
    ramp = np.linspace(0, 1, edge)
    if data.ndim == 2:
        ramp = ramp[:, None]
    data[:edge] *= ramp
    data[-edge:] *= ramp[::-1]
    wav = AUDIO / (name + '.wav')
    with wave.open(str(wav), 'wb') as f:
        f.setnchannels(2 if data.ndim == 2 else 1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((data * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(wav), '-c:a', 'libvorbis', '-q:a', '5', str(AUDIO / (name + '.ogg'))], check=True)
    wav.unlink()
    return {'file': 'assets/audio/' + name + '.ogg', 'source': 'authored physical/modal synthesis', 'license': 'CC-BY-4.0', 'loop': loop}


def audio():
    AUDIO.mkdir(parents=True, exist_ok=True)
    entries = []
    t = timeline(24)
    swell = (.4 + .6 * (np.sin(2 * np.pi * t / 8.0) * .5 + .5))
    sea = smooth_noise(len(t), 800) * swell + .19 * smooth_noise(len(t), 5500) * swell ** 4
    stereo = np.column_stack((sea, np.roll(sea, 1700) * .9 + .1 * smooth_noise(len(t), 1400)))
    entries.append(write_sound('sea_bed', stereo, .52, True))
    wind = smooth_noise(len(t), 380) * (.3 + .2 * np.sin(t * .7) + .12 * np.sin(t * 1.3))
    entries.append(write_sound('wind_bed', np.column_stack((wind, np.roll(wind, 1200))), .26, True))
    t = timeline(7)
    surf = smooth_noise(len(t), 1700) * np.sin(np.pi * t / 7) ** 1.7
    entries.append(write_sound('surf', surf, .65))
    t = timeline(1.9)
    drum = np.zeros_like(t)
    for freq, weight, decay in [(67, 1, 3.1), (108, .52, 4.7), (148, .31, 5.2), (183, .21, 6.5), (257, .13, 9)]:
        drum += weight * np.sin(2 * np.pi * (freq * t + 3.5 * (1 - np.exp(-t * 20)))) * np.exp(-t * decay)
    drum += smooth_noise(len(t), 1800) * np.exp(-t * 45) * .75
    entries.append(write_sound('drum', drum, .92))
    t = timeline(5)
    oar = np.zeros_like(t)
    for start in [.2, 1.65, 3.1]:
        a = np.maximum(t - start, 0)
        env = np.where(t > start, np.exp(-a * 3) * (1 - np.exp(-a * 60)), 0)
        oar += smooth_noise(len(t), 1600) * env * .4
        oar += np.sin(2 * np.pi * (120 * a + 35 * a ** 2)) * env * .06
        # Blade dripping after the stroke.
        for d in [.65, .88, 1.06]:
            b = t - start - d
            oar += np.where(b > 0, np.sin(2 * np.pi * (1600 * b - 320 * b ** 2)) * np.exp(-np.maximum(b, 0) * 80), 0) * .035
    entries.append(write_sound('oar', oar, .68))
    t = timeline(3)
    metal = np.zeros_like(t)
    for start in [.18, .88, 1.75]:
        a = np.maximum(t - start, 0)
        env = np.where(t > start, np.exp(-a * 5), 0)
        for f, w in [(734, 1), (1093, .57), (1826, .2), (2590, .1)]:
            metal += np.sin(2 * np.pi * f * a) * env * w
        metal += smooth_noise(len(t), 5200) * np.where(t > start, np.exp(-a * 35), 0) * .5
    entries.append(write_sound('metal', metal, .53))
    t = timeline(5)
    steps = np.zeros_like(t)
    for i, start in enumerate([.15, .78, 1.48, 2.05, 2.76, 3.4, 4.05]):
        a = np.maximum(t - start, 0)
        env = np.where(t > start, np.exp(-a * 24), 0)
        steps += (smooth_noise(len(t), 2100) * .5 + np.sin(2 * np.pi * (110 + i * 3) * a)) * env
        steps += smooth_noise(len(t), 3200) * np.where(t > start + .1, np.exp(-np.maximum(a - .1, 0) * 18), 0) * .14
    entries.append(write_sound('steps', steps, .68))
    t = timeline(4)
    whisper = smooth_noise(len(t), 2300) * (np.sin(t * 7.7) ** 8 + .15 * np.sin(t * 4.3) ** 6) * np.sin(np.pi * t / 4)
    entries.append(write_sound('whisper', whisper, .38))
    voice = np.zeros_like(t)
    for f in [116, 171, 223]:
        voice += np.sin(2 * np.pi * f * t + np.sin(t * 8)) * .3
    voice *= (np.sin(t * 5) ** 6 + .1) * np.sin(np.pi * t / 4)
    voice += smooth_noise(len(t), 700) * .13
    entries.append(write_sound('voice', voice, .34))
    t = timeline(3.7)
    dog = np.zeros_like(t)
    for start in [.15, .7, 2.05]:
        a = np.maximum(t - start, 0)
        env = np.where((t > start) & (a < .3), np.sin(np.pi * np.minimum(a, .3) / .3), 0)
        phase = 2 * np.pi * (170 * a - 100 * a ** 2)
        dog += (np.sin(phase) + .5 * np.sin(3 * phase) + .24 * smooth_noise(len(t), 1800)) * env
    entries.append(write_sound('dog', dog, .4))
    t = timeline(4.5)
    bird = np.zeros_like(t)
    for start, f in [(.12, 1400), (1.8, 1700), (3.25, 1550)]:
        a = np.maximum(t - start, 0)
        env = np.where((t > start) & (a < .7), np.sin(np.pi * np.minimum(a, .7) / .7), 0)
        bird += np.sin(2 * np.pi * (f * a - 450 * a ** 2 + 20 * np.sin(a * 21))) * env
    entries.append(write_sound('bird', bird, .36))
    t = timeline(6)
    bell = sum(w * np.sin(2 * np.pi * f * t) * np.exp(-t * decay) for f, w, decay in [(440, 1, .8), (880, .3, 1.4), (1132, .2, 1.7), (1818, .1, 2)])
    entries.append(write_sound('bell', bell, .48))
    # Sparse original pentatonic dawn motif; silence is preserved during listening.
    t = timeline(32)
    music = np.zeros_like(t)
    for start, midi in [(0, 50), (4, 57), (8, 62), (12, 64), (17, 69), (21, 64), (25, 62), (28, 57)]:
        a = np.maximum(t - start, 0)
        f = 440 * 2 ** ((midi - 69) / 12)
        env = np.where(t > start, (1 - np.exp(-a * 3)) * np.exp(-a * .48), 0)
        music += sum(w * np.sin(2 * np.pi * f * harmonic * a) * np.exp(-a * .03 * harmonic) for harmonic, w in [(1, 1), (2, .35), (3, .16), (5, .04)]) * env
    music = np.column_stack((music, np.roll(music, 700)))
    entries.append(write_sound('dawn_music', music, .46))
    manifest = {'sample_rate': SR, 'generator': 'scripts/generate_native_assets.py', 'notes': 'No MiniMax or Suno calls. Generated cues are Foley synthesis, not claimed as field recordings.', 'assets': entries}
    (ROOT / 'data/audio_manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')


if __name__ == '__main__':
    textures()
    audio()
    print('Generated 7 PBR materials and 14 authored audio streams.')
