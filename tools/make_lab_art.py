"""Print textures for the in-room photographic enlarger, timer, and supplies."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import math
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "artwork" / "darkroom" / "labels"
DEST.mkdir(parents=True, exist_ok=True)
FONTS = Path("C:/Windows/Fonts")

def font(size, family="arial"):
    return ImageFont.truetype(str(FONTS / (family + ".ttf")), size)

def paper(size, color, seed):
    rng = np.random.default_rng(seed)
    fibres = rng.normal(0, 2.2, (size[1], size[0], 1))
    return Image.fromarray(np.uint8(np.clip(np.array(color) + fibres, 0, 255)))

def tag(file, top, name, caption, color, ink=(47, 47, 41)):
    im = paper((580, 278), color, len(name))
    d = ImageDraw.Draw(im)
    d.line((24, 31, 555, 31), fill=ink, width=3)
    d.text((27, 42), top, font=font(26, "consola"), fill=ink)
    d.text((23, 91), name, font=font(63, "timesbd"), fill=ink)
    d.line((26, 178, 552, 178), fill=ink, width=1)
    d.text((27, 201), caption, font=font(21, "consola"), fill=ink)
    im.save(DEST / (file+".jpg"), quality=96)

tag("nameplate","AFTERLIGHT OPTICAL WORKS","FIELD 35","CONDENSER ENLARGER     No. 0834",(183,170,140))
tag("developer","PAPER PROCESS  /  01","Developer","WORKING SOLUTION   /   500 ml",(212,196,160))
tag("fixer","PAPER PROCESS  /  02","Fixer","PRINT FIXING BATH   /   500 ml",(181,197,177))
tag("box","FERRY OBSERVATORY   /   FILE 07","Silver prints","GELATIN SILVER PAPER   18 x 24 cm",(182,160,126))
tag("sleeve","ISLAND SOUND ARCHIVE","Window Seat","FIELD RECORDINGS      SIDE A / 33 1/3",(216,206,175))
tag("envelope","PIER SERVICE  /  NEGATIVES","Ferry rolls","CONTACT INDEX     GATE / CROSSING / RETURN",(216,198,158))

im = paper((768,768), (211,203,178), 90)
d=ImageDraw.Draw(im)
center=384
d.ellipse((19,19,749,749),outline=(77,73,63),width=4)
d.ellipse((36,36,732,732),outline=(104,100,83),width=2)
def polar(a,r):
    return (center + r*math.cos(a), center+r*math.sin(a))
for n in range(61):
    angle=math.radians(128+284*n/60)
    major=n%5==0
    d.line((polar(angle,315), polar(angle,284 if major else 299)),fill=(57,48,40),width=4 if major else 2)
    if major:
        d.text(polar(angle,249),str(n),font=font(40,"consola"),fill=(51,46,38),anchor="mm")
d.text((384,416),"EXPOSURE",font=font(42,"timesbd"),fill=(62,54,45),anchor="mm")
d.text((384,472),"S E C O N D S",font=font(24,"consola"),fill=(88,74,55),anchor="mm")
im.save(DEST/"timer.jpg",quality=97)
