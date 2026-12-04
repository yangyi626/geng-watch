#!/usr/bin/env python3
"""Transcribe the uploaded v7 director's absolute second cues into data."""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[1]


def e(at, sound='', gain=-14, direction='', **kw):
    return dict(at=at, sound=sound, gain=gain, direction=direction, **kw)


nights = {
    1: dict(duration=70, sea=-14, wind=-80, directions=['sea'], cues=[
        e(15,'seabird_flock',-10,'sea',lesson=1), e(35,'oar_single',-8,'sea',lesson=2), e(55,'dog_calm',-8,'sea',lesson=3),e(65,'oar_distant',-14,'sea',lesson=4,ephemeral=True)]),
    2: dict(duration=90, sea=-14, wind=-18, directions=['sea','west'], cues=[
        e(4,'tower_flame',-22),e(10,'oar_single',-12,'west',channel='arrival',gap=3),e(20,'baby_cry',-14,'town'),e(30,'oar_single',-8,'west',channel='arrival',gap=3),e(30.5,'man_cough',-14,'west'),e(32,'harbor_plank',-18,'west'),e(35,'baby_cry',-14,'town'),e(35,'hush_voice',-16,'town'),e(45,action='stop',channel='baby'),e(50,'dog_calm',-16,'town'),e(55,'tower_beam',-20),e(65,'harbor_rope',-14,'west'),e(65.5,'harbor_water',-12,'west',channel='hull',gap=0),e(66,action='stop',channel='arrival'),e(67,'footsteps_gravel',-16,'west',tail_gain=-24),e(80,'door_open',-20,'town')]),
    3: dict(duration=70, sea=-16, wind=-20, directions=['sea','west','east','town'], cues=[
        e(8,'tower_flame',-22),e(15,'baby_cry',-12,'town',channel='baby',gap=2),e(25,'hush_voice',-16,'town'),e(30,action='fade',channel='baby',to=-30,seconds=6),e(36,action='stop',channel='baby'),e(35,'night_heron',-14,'east'),e(50,'harbor_rope',-20,'west')]),
    4: dict(duration=110, sea=-14, wind=-18, directions=['sea','west','east','town'], cues=[
        e(4,'tower_beam',-20),e(10,'oar_distant',-12,'sea',ephemeral=True),e(25,'oar_group',-8,'sea',channel='fleet',gap=2,critical=True,duck=True),e(35,'weapons_distant',-8,'sea',critical=True),e(45,'dog_frantic',-8,'east',critical=True),e(60,'whisper_group',-10,'sea',critical=True),e(85,'footsteps_shore',-8,'east',critical=True)]),
    5: dict(duration=60, sea=-15, wind=-20, directions=['sea','west','east','town'], cues=[
        e(20,'tower_flame',-22),e(30,'muffled_boom',-18,'sea',ephemeral=True),e(40,'ocean_irregular',-16,'sea')]),
    6: dict(duration=100, sea=-14, wind=-18, directions=['sea','west','east','town'], cues=[
        e(5,'oar_single',-10,'sea',channel='merchant',gap=3),e(8,'tower_flame',-20),e(10,'oar_tap',-18,'sea',variant='B',channel='second_oar',gap=6),e(15,action='light',direction='sea'),e(20,'tower_flame',-20),e(25,'well_cry',-14,'town'),e(30,'well_cry',-10,'town'),e(32,'tower_flame',-20),e(35,'well_scream',-8,'town'),e(35.5,'well_splash',-10,'town'),e(35.5,action='well-choice'),e(40,'well_cry',-14,'town',stayed=True),e(44,'tower_flame',-20),e(55,'well_cry',-20,'town',stayed=True),e(70,action='stop',channel='well'),e(80,action='stop',channel='merchant',variant='A'),e(85,'footsteps_shore',-8,'sea',variant='B')]),
    7: dict(duration=120, sea=-12, wind=-16, directions=['sea','west','east','town'], cues=[
        e(5,'oar_group',-8,'sea',channel='fleet',gap=0,critical=True,duck=True),e(15,'oar_single',-8,'west',channel='westboat',gap=3,critical=True),e(15,'whisper_group',-10,'west',critical=True),e(25,'weapons_distant',-8,'east',critical=True),e(25.5,'footsteps_shore',-8,'east',critical=True),e(35,'woman_lure',-10,'town'),e(50,'whisper_group',-8,'sea',critical=True),e(70,action='heart'),e(85,'weapons_close',-6,'east',critical=True),e(95,'footsteps_running',-8,'east',critical=True)]),
    8: dict(duration=50, sea=-18, wind=-24, directions=['sea','west','east','town'], cues=[
        e(15,'wind_soft',-20,seconds=3),e(30,'night_heron',-14,'sea'),e(40,'water_drip',-18,'sea')]),
    9: dict(duration=100, sea=-12, wind=-18, directions=['sea','west','east','town'], cues=[]),
}
for n in nights.values():
    n['cues'].sort(key=lambda x:x['at'])
(ROOT/'data/director_nights.json').write_text(json.dumps(nights,ensure_ascii=False,indent=2)+'\n')
print('Nine absolute-time night timelines written.')
