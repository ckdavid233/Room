"""Ink, paper grain, 35mm rebate, and offset cover designs for The Last Ferry."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageFilter
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
DEST=ROOT/"native"/"archive"
FONT=Path("C:/Windows/Fonts")
RNG=np.random.default_rng(25831)

def face(name,n):
    return ImageFont.truetype(str(FONT/(name+".ttf")),n)

def paper(w,h,rgb,cloth=False):
    base=np.asarray(rgb)[None,None,:]
    a=RNG.normal(0,3.4,(h,w))
    if cloth:
        y,x=np.mgrid[:h,:w]
        a+=3.4*np.cos(x*1.82)+3.8*np.cos(y*1.63+x*.03)
    clouds=Image.fromarray(RNG.integers(0,255,(max(3,h//73),max(3,w//73)),dtype='uint8')).resize((w,h),Image.Resampling.BICUBIC)
    a+=(np.asarray(clouds).astype(float)-128)*.034
    return Image.fromarray(np.uint8(np.clip(base+a[:,:,None],0,255)))

def save(im,key):
    im.save(DEST/(key+".jpg"),quality=94,subsampling=0)

def photo(key,w,h):
    return ImageOps.fit(Image.open(DEST/(key+".jpg")).convert("L"),(w,h),method=Image.Resampling.LANCZOS)

def rule(d,a,b,c,width=2):d.line([a,b],fill=c,width=width)
ink=(44,51,47)
cream=(231,221,187)
cherry=(135,62,45)
im=paper(1024,1024,(29,60,64))
d=ImageDraw.Draw(im)
d.text((64,43),"HARBOUR FIELD RECORDINGS",font=face("consola",27),fill=cream)
d.text((851,46),"017 A",font=face("consola",25),fill=cream)
rule(d,(64,99),(961,99),cream,2)
d.text((57,116),"Window",font=face("times",141),fill=cream)
d.text((59,241),"Seat",font=face("timesi",151),fill=cream)
pic=ImageOps.colorize(photo("crossing",894,415),"#20363b","#dbd0a5")
im.paste(pic,(65,479))
d.text((66,929),"ISLAND LINE     /     33 ⅓ RPM",font=face("consola",29),fill=cream)
save(im,"lp-front")
im=paper(1024,1024,(205,196,166))
d=ImageDraw.Draw(im)
d.text((67,65),"Window Seat",font=face("timesi",80),fill=ink)
d.text((73,176),"DUBBING COPY   /   FERRY SERVICE",font=face("consola",28),fill=ink)
rule(d,(69,229),(958,229),ink)
for i,(track,place,timing) in enumerate([("01","The gate","05:40"),("02","Crossing","15:10"),("03","Last departure","21:08")]):
    yy=295+i*93
    d.text((72,yy),track,font=face("consola",27),fill=cherry)
    d.text((150,yy-14),place,font=face("times",48),fill=ink)
    d.text((795,yy),timing,font=face("consola",28),fill=ink)
d.text((72,682),"For whoever winds the clock next.",font=face("timesi",40),fill=ink)
d.text((73,752),"FIELD NOTES / ARCHIVE COPY 017",font=face("consola",24),fill=ink)
d.rectangle((69,903,948,954),outline=ink,width=2)
d.text((88,915),"PIER SERVICE        MONO        ISLAND PRESS",font=face("consola",24),fill=ink)
save(im,"lp-back")
im=paper(688,960,(44,69,76),True);d=ImageDraw.Draw(im)
for x in range(19,33,4):rule(d,(x,0),(x,960),(28,47,53),2)
fig=(189,160,103)
d.text((73,80),"CHART  /  07",font=face("consola",25),fill=fig)
d.text((64,329),"Ferry",font=face("times",107),fill=fig)
d.text((69,446),"Almanac",font=face("timesi",91),fill=fig)
d.arc((62,632,479,899),195,356,fill=fig,width=2)
d.arc((62,644,479,911),197,351,fill=fig,width=2)
d.text((72,849),"FIELD BOOK  •  ISLAND LINE",font=face("consola",25),fill=fig)
save(im,"book-cover")
im=paper(688,960,(217,206,172));d=ImageDraw.Draw(im)
d.text((52,48),"Last boat",font=face("timesi",66),fill=ink)
d.text((56,143),"PIER  /  TRACK 03",font=face("consola",25),fill=cherry)
for y in range(236,888,52):rule(d,(56,y),(638,y),(163,163,137),1)
coast=[(60,396),(113,374),(158,391),(194,334),(246,326),(283,298),(316,302),(341,279),(397,298),(461,243),(515,234),(566,248),(626,231)]
d.line(coast,fill=ink,width=3)
d.line([(64,573),(124,528),(173,557),(216,513),(301,507),(385,469),(456,491),(552,464),(632,471)],fill=ink,width=3)
d.line([(104,445),(252,419),(387,443),(555,368)],fill=cherry,width=4)
for xx,yy,s in [(104,445,"A"),(252,419,"B"),(555,368,"C")]:
    d.ellipse((xx-7,yy-7,xx+7,yy+7),fill=cherry)
    d.text((xx+12,yy+8),s,font=face("timesi",28),fill=ink)
d.text((51,655),"Not the ship.",font=face("timesi",44),fill=ink)
d.text((48,722),"The light it leaves.",font=face("timesi",40),fill=ink)
save(im,"book-leaf")
im=paper(960,620,(199,165,108));d=ImageDraw.Draw(im)
d.rectangle((32,28,927,590),outline=(149,119,75),width=3)
d.text((66,62),"NEGATIVE FILE",font=face("consola",31),fill=ink)
d.text((60,132),"Pier Service",font=face("timesi",96),fill=ink)
rule(d,(62,269),(894,269),ink)
d.text((67,301),"ROLL  07",font=face("consola",32),fill=ink)
d.text((68,385),"To be printed before I go.",font=face("timesi",42),fill=ink)
d.text((67,506),"05:40   /   GATE",font=face("consola",32),fill=cherry)
save(im,"file-cover")
for i,key in enumerate(["gate","crossing","return"]):
    im=paper(1024,640,(62,43,31))
    p=ImageOps.invert(photo(key,872,477))
    im.paste(ImageOps.colorize(p,"#37291d","#c8aa75"),(76,76))
    d=ImageDraw.Draw(im)
    for x in range(22,1006,65):
        for y in [15,596]:d.rounded_rectangle((x,y,x+32,y+22),radius=4,fill=(222,203,153))
    d.text((80,555),f"FERRY   F7   {12+i*6}     ▸      PANCHROMATIC 400",font=face("consola",23),fill=(202,157,93))
    save(im,"film-"+key)
