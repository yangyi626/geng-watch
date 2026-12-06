"""A changing held prop must not resize the actor's body between frames."""
from pathlib import Path
import importlib.util,unittest
import numpy as np
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('adoption',ROOT/'scripts/adopt_resident_art.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
class RegistrationTests(unittest.TestCase):
    def test_changing_prop_extent_does_not_resize_body(self):
        sheet=Image.new('RGB',(1024,1024),'white')
        for i in range(16):
            cell=Image.new('RGB',(256,256),'white');d=ImageDraw.Draw(cell)
            d.rectangle((90,80,110,218),fill=(30,60,125))
            d.rectangle((111,130,180,135),fill=(30,60,125))
            d.rectangle((178,40+i*5,182,215),fill=(140,65,20))
            sheet.paste(cell,((i%4)*256,(i//4)*256))
        frames,entries=module.registered_frames(sheet)
        heights=[]
        for frame in frames:
            rgb=np.asarray(frame)
            body=(rgb[:,:,2]>rgb[:,:,0]*1.5)&(rgb[:,:,3]>200)&(rgb[:,:,2]>80)
            yy,_=np.where(body);heights.append(int(yy.max()-yy.min()))
        self.assertLessEqual(max(heights)-min(heights),1)
        self.assertEqual(len({entry['scale'] for entry in entries}),1)
    def test_every_frame_retains_transparent_margin_and_floor_contact(self):
        sheet=Image.new('RGB',(1024,1024),'white')
        for i in range(16):
            cell=Image.new('RGB',(256,256),'white');d=ImageDraw.Draw(cell);x=i%3;y=i%5
            d.rectangle((90+x,80+y,160+x,220+y),fill=(40,60,90));sheet.paste(cell,((i%4)*256,(i//4)*256))
        frames,_=module.registered_frames(sheet)
        for frame in frames:
            yy,_=np.where(np.asarray(frame.getchannel('A'))>128);self.assertLessEqual(abs(int(yy.max())-238),2)
            self.assertEqual(frame.getpixel((0,0))[3],0)
if __name__=='__main__':unittest.main()
