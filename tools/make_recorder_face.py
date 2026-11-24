"""Print the screen-printed legend of the Field 07 quarter-speed recorder."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"artwork/recorder"
OUT.mkdir(parents=True,exist_ok=True)
w,h=1260,785
rng=np.random.default_rng(37)
grain=rng.normal(0,1.8,(h,w,1))+rng.normal(0,.85,(h,1,1))
im=Image.fromarray(np.clip(np.array([65,73,70])+grain,0,255).astype("uint8"))
d=ImageDraw.Draw(im)
def font(size,bold=False):
    return ImageFont.truetype("C:/Windows/Fonts/"+("arialbd.ttf" if bold else "consola.ttf"),size)
ivory=(209,204,179); red=(221,123,88); white=(237,232,211)
def txt(x,y,line,px,color=ivory,b=False):d.text((x,y),line,font=font(px,b),fill=color)
txt(48,34,"FIELD  07",58,white,True)
txt(51,102,"PORTABLE STEREO TAPE RECORDER",23)
txt(867,48,"AFTERLIGHT",32,white,True)
txt(869,94,"TYPE I   /   4.76 cm/s",21)
d.line((48,150,1208,150),fill=ivory,width=2)
d.line((54,645,1208,645),fill=(138,147,132),width=2)
for i,name in enumerate(["REC","PLAY","REW","F.FWD","STOP"]):
    txt(71+166*i,690,name,23,red if i==0 else ivory,True)
txt(898,681,"VOLUME",18)
txt(1080,681,"INPUT",18)
txt(887,470,"L    •     R",22,white)
txt(846,579,"STEREO MONITOR",18)
# A few original rub marks on the exposed corners, printed in physical scale.
for _ in range(290):
    x,y=int(rng.uniform(4,w-4)),int(rng.uniform(4,h-4))
    if min(x,w-x,y,h-y)>35:continue
    d.line((x,y,x+rng.uniform(1,12),y+rng.uniform(-2,2)),fill=(91,99,91))
im.save(OUT/"field-panel.jpg",quality=95)
paper=Image.new("RGB",(650,228),(210,198,166))
d=ImageDraw.Draw(paper)
d.rectangle((4,4,645,223),outline=(98,91,73),width=3)
d.rectangle((21,22,628,46),fill=(147,82,54))
d.text((26,63),"A     ROOM TONE",fill=(60,57,49),font=font(39,True))
d.line((27,134,617,134),fill=(121,111,90),width=2)
d.text((29,157),"LOW NOISE          C-24     INDEX / 01",fill=(77,73,62),font=font(23))
paper.save(OUT/"cassette-index.jpg",quality=95)
