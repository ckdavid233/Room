"""Sew the long edges, weighted hem and reinforced curtain heading at fabric scale."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import random
target=Path(__file__).resolve().parents[1]/'native/atmosphere/linen-tailoring.png'
w,h=640,1280
im=Image.new('RGBA',(w,h));p=ImageDraw.Draw(im)
for x in (9,w-10):
    p.rectangle((x-5,0,x+4,h),fill=(113,100,73,42))
    p.line((x+5,0,x+5,h),fill=(203,190,151,92),width=2)
    for y in range(0,h,5):p.line((x,y,x,y+2),fill=(77,76,57,114))
for y in [36,42,h-24,h-21]:
    p.rectangle((0,y-2,w,y+1),fill=(139,126,101,56))
    for x in range(0,w,5):
        p.line((x,y,x+2,y),fill=(88,79,58,118),width=1)
        p.point((x+3,y+1),fill=(217,200,164,105))
for i in range(9):
    x=round((i+.2)*w/8.4)
    for j in range(9):p.line((x-3,8+j,x+3,7+j),fill=(129,118,91,101),width=1)
im.save(target,optimize=True)
