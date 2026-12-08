"""Original deterministic outdoor leaf atlas; no third-party source."""
from pathlib import Path
import random, math
from PIL import Image,ImageDraw,ImageFilter
root=Path(__file__).resolve().parents[1]
rng=random.Random(5830)
size=384
im=Image.new('RGBA',(size,size))
d=ImageDraw.Draw(im)
leaves=[]
branch_color=(77,62,41,255)
def twig(x,y,angle,length,depth):
  u,v=x+math.cos(angle)*length,y+math.sin(angle)*length
  d.line([(x,y),(u,v)],fill=branch_color,width=depth+1)
  for i in range(3,15):
    t=i/15
    for side in [-1,1]:
      a=angle+side*rng.uniform(.44,1.35)
      r=rng.uniform(2,17)*(.54 if depth==0 else 1)
      cx=x+(u-x)*t+math.cos(a)*r;cy=y+(v-y)*t+math.sin(a)*r
      leaves.append((cx,cy,a,rng.uniform(3,9)*(1.24 if depth==0 else 1)))
  if depth:
    for side in [-1,1,-1]:
      t=rng.uniform(.32,.89)
      twig(x+(u-x)*t,y+(v-y)*t,angle+side*rng.uniform(.32,1.18),length*rng.uniform(.43,.73),depth-1)
for i in range(14):
  ang=-math.pi*.5+(i-6.5)*.233+rng.uniform(-.25,.25)
  twig(192+rng.uniform(-10,10),246+rng.uniform(-36,11),ang,rng.uniform(64,114),2)
rng.shuffle(leaves)
for x,y,a,l in leaves:
  w=l*rng.uniform(.38,.62);c=math.cos(a);s=math.sin(a)
  pts=[(x-l*c,y-l*s),(x-w*s,y+w*c),(x+.43*l*c-.81*w*s,y+.43*l*s+.81*w*c),(x+l*c,y+l*s),(x+.39*l*c+.77*w*s,y+.39*l*s-.77*w*c),(x+w*s,y-w*c)]
  k=rng.uniform(-22,31);yellow=rng.randrange(5)==0
  color=(int(83+k+(14 if yellow else 0)),int(104+k),int(46+k*.72),255)
  d.polygon(pts,fill=color)
  if l>6.6:
    d.line((x-l*c*.69,y-l*s*.69,x+l*c*.68,y+l*s*.68),fill=tuple(min(255,max(0,g+10)) for g in color[:3])+(255,),width=1)
im=im.filter(ImageFilter.GaussianBlur(.38))
box=im.getbbox()
im=im.crop(box).resize((256,256),Image.Resampling.LANCZOS)
im.save(root/'native/atmosphere/courtyard-leaves.webp',format='WEBP',lossless=True,method=6)
