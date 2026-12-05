#!/usr/bin/env python3
"""Attach picture movement and sound continuity to each inspected movie second.

Only decoded-picture fits with enough agreement are used. Numbers describe
observations; they cannot certify cinematic quality or replace playback.
"""
from pathlib import Path
import argparse
import collections
import json
import math


def summarize(folder):
    motion=json.loads((folder/'motion.json').read_text())
    audio=json.loads((folder/'audio-continuity.json').read_text())
    frames=collections.defaultdict(list)
    levels=collections.defaultdict(list)
    for row in motion['rows']:
        if row.get('inlier_ratio',0)>.65 and row.get('fit_residual_px',999)<1.8:
            frames[int(row['time'])].append(row)
    for row in audio['bins']:
        levels[int(row['time'])].append(row)
    seconds=[]
    for second in sorted(levels):
        images=frames[second]
        bins=levels[second]
        maximum=max((r['speed_px_per_second'] for r in images),default=None)
        changes=[abs(b['rms_db']-a['rms_db']) for a,b in zip(bins,bins[1:])]
        seconds.append(dict(second=second,picture_samples=len(images),camera_peak_px_s=round(maximum,3) if maximum is not None else None,camera_peak_width_pct_s=round(maximum/12.8,3) if maximum is not None else None,zoom_peak_pct_s=round(max((abs(r['zoom_percent_per_second']) for r in images),default=0),3) if images else None,quietest_100ms_dbfs=round(min(r['rms_db'] for r in bins),3),loudest_100ms_dbfs=round(max(r['rms_db'] for r in bins),3),largest_100ms_change_db=round(max(changes,default=0),3),near_silent_100ms=sum(r['rms_db']<-60 for r in bins)))
    return dict(method='Six decoded picture samples per second; robust global motion, text/UI excluded. Stereo PCM RMS/peak measured each100ms. Missing picture fits during fades/black are unknown, never treated as stationary.',interpretation='速度按1280×720实片换算；转场、刻意静默、鼓声和其他突发声按故事语境复核，数值不单独判定好坏。',quiet_scene=motion['quiet_scene'],opening=motion['handover'],audio_transitions=audio['transitions'],seconds=seconds)


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('folder',type=Path)
    parser.add_argument('--out',type=Path,required=True)
    args=parser.parse_args()
    result=summarize(args.folder)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(result,ensure_ascii=False,separators=(',',':'))+'\n')
    print(json.dumps(dict(out=str(args.out),seconds=len(result['seconds'])),ensure_ascii=False))


if __name__=='__main__':main()
