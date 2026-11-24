from pathlib import Path
from PIL import Image, ImageDraw

out=Path(__file__).resolve().parents[1] / 'native'
scale=4
im=Image.new('RGBA',(256*scale,256*scale),(0,0,0,0))
d=ImageDraw.Draw(im)
def coords(items): return tuple(round(v*scale) for v in items)
d.rounded_rectangle(coords((4,4,252,252)),radius=46*scale,fill='#253c38')
d.rounded_rectangle(coords((47,38,204,219)),radius=5*scale,fill='#f0e7cc')
d.rectangle(coords((56,47,195,210)),fill='#657d71')
d.ellipse(coords((100,69,181,150)),fill='#e8b46c')
d.polygon([coords(p) for p in [(56,174),(195,108),(195,210),(56,210)]], fill='#334f49')
d.polygon([coords(p) for p in [(56,191),(195,128),(195,138),(56,201)]],fill='#b8b591')
d.rectangle(coords((84,43,90,215)),fill='#f0e7cc')
im.resize((256,256),Image.Resampling.LANCZOS).save(out/'icon.png')
im.resize((256,256),Image.Resampling.LANCZOS).save(out/'icon.ico',sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])

