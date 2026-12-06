#!/usr/bin/env python3
"""Remove the accidental static child from the tower's plate, using its own
neighboring wall/step plane. No model call and no independently drawn patch.

Supply the original plates from commit899cf70 as --source-dir. The source
hashes and exact feathered region live in the shared composition manifest.
"""
from pathlib import Path
import argparse,hashlib,json
from PIL import Image,ImageDraw,ImageFilter
ROOT=Path(__file__).resolve().parents[1]
def main():
    parser=argparse.ArgumentParser();parser.add_argument('--source-dir',type=Path,required=True);args=parser.parse_args()
    recipe=json.loads((ROOT/'data/residents/composition.json').read_text())['static_cleanup']
    for mode in ['peace','breach']:
        file=args.source_dir/('tower_'+mode+'.jpg')
        if hashlib.sha256(file.read_bytes()).hexdigest()!=recipe['source_sha256'][mode]:raise ValueError('Use the original plate, not an already repaired output: '+str(file))
        image=Image.open(file).convert('RGB');layer=image.copy()
        layer.paste(image.crop(tuple(recipe['source_region'])),tuple(recipe['destination']))
        mask=Image.new('L',image.size);ImageDraw.Draw(mask).polygon([tuple(p) for p in recipe['mask']],fill=255)
        mask=mask.filter(ImageFilter.GaussianBlur(recipe['feather']))
        Image.composite(layer,image,mask).save(ROOT/'assets/art/streets'/file.name,quality=97)
if __name__=='__main__':main()
