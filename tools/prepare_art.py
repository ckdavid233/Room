"""Prepare a colour-calibrated carpet face and a matted print for the room."""
from pathlib import Path
from PIL import Image, ImageOps, ImageEnhance, ImageDraw, ImageFont
import numpy as np, requests, tempfile

out=Path(__file__).resolve().parents[1]/'native/surfaces'
cache=Path(tempfile.gettempdir())/'AfterlightArt'
cache.mkdir(exist_ok=True)
def fetch(name,url):
    path=cache/name
    if not path.is_file():
        r=requests.get(url,timeout=65);r.raise_for_status();path.write_bytes(r.content)
    return Image.open(path).convert('RGB')
art=fetch('tetons-preview.jpg','https://upload.wikimedia.org/wikipedia/commons/thumb/2/21/Adams_The_Tetons_and_the_Snake_River.jpg/1280px-Adams_The_Tetons_and_the_Snake_River.jpg')
sheet=Image.new('RGB',(1800,1380),(217,211,193))
art=ImageOps.colorize(ImageOps.grayscale(art),'#232422','#e5e1d1')
art.thumbnail((1480,1110),Image.Resampling.LANCZOS)
sheet.paste(art,((1800-art.width)//2,91))
draw=ImageDraw.Draw(sheet)
font_dir=Path('C:/Windows/Fonts')
small=ImageFont.truetype(str(font_dir/'times.ttf'),23)
draw.text((180,1240),'THE TETONS AND THE SNAKE RIVER',font=small,fill='#4a4940')
draw.text((1150,1240),'Ansel Adams  /  Wyoming, 1942',font=small,fill='#625f50')
sheet.save(out/'framed-tetons.jpg',quality=95)
rug=fetch('star.jpg','https://collectionapi.metmuseum.org/api/collection/v1/iiif/445364/897354/main-image')
# Exclude the photographic backdrop and rectify the hanging textile.
corners=[(.074,.042),(.066,.950),(.935,.965),(.929,.040)]
quad=[p for x,y in corners for p in (x*rug.width,y*rug.height)]
rug=rug.transform((790,1255),Image.Transform.QUAD,quad,Image.Resampling.BICUBIC)
rug=ImageEnhance.Color(rug).enhance(.83)
rug.save(out/'ushak-wool.jpg',quality=95)
# Lightly painted lime retains the scan's real staining and hand-trowelled relief.
raw=np.asarray(Image.open(out/'plaster-color.jpg').convert('RGB'),dtype=np.float32)
gray=raw@np.array([.2126,.7152,.0722],dtype=np.float32)
relief=np.clip((gray-np.median(gray))/255,-.28,.22)
neutral=np.clip(np.array([217,211,197])[None,None,:]*(1+relief[:,:,None]*.65),0,255)
Image.fromarray(neutral.astype('uint8')).save(out/'limewash.jpg',quality=92)
raw_rough=np.asarray(Image.open(out/'parquet-rough.jpg').convert('L'),dtype=np.float32)
Image.fromarray(np.clip(115+raw_rough*.60,0,255).astype('uint8')).save(out/'satin-wood-rough.jpg',quality=93)

