"""Marine compass rose for the letter boat's flying bridge."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import math
p=Path(__file__).resolve().parents[1]/'artwork/harbour'
im=Image.new('RGB',(640,640),'#263731');d=ImageDraw.Draw(im)
f=ImageFont.truetype('C:/Windows/Fonts/georgia.ttf',54)
small=ImageFont.truetype('C:/Windows/Fonts/consola.ttf',21)
def pt(a,r):
 a=math.radians(a);return 320+r*math.sin(a),320-r*math.cos(a)
for i in range(180):
 a=i*2
 d.line([pt(a,288),pt(a,244 if i%15==0 else (255 if i%5==0 else 274))],fill='#e7d8a8',width=3 if i%5==0 else 2)
for a,s in [(0,'N'),(90,'E'),(180,'S'),(270,'W')]:d.text(pt(a,207),s,font=f,fill='#ed9066' if s=='N' else '#eddbaf',anchor='mm')
for a in range(0,360,30):
 if a%90:d.text(pt(a,219),str(a),font=small,fill='#bfc8a4',anchor='mm')
for a in range(0,360,45):
 r=148 if a%90==0 else 87
 d.polygon([pt(a,r),pt(a+90,16),(320,320)],fill='#eacea0')
 d.polygon([pt(a,r),pt(a-90,16),(320,320)],fill='#8a9477')
d.ellipse((312,312,328,328),fill='#ba674b');im.save(p/'bridge-compass.jpg',quality=94)
