"""Retrieve only selected CC0 MakeHuman wardrobe, eye and hair assets."""
import argparse,zipfile,struct,zlib,binascii,json,time
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import requests
from fetch_hand import RemotePack,PACK,CACHE
from PIL import Image,ImageDraw
store=CACHE.parent/'MakeHuman-resident'
store.mkdir(exist_ok=True,parents=True)
index=store/'zip-index.json'
def entries():
    if index.exists():return json.loads(index.read_text())
    with zipfile.ZipFile(RemotePack()) as pack:
        rows={p.filename:[p.header_offset,p.compress_size,p.file_size,p.compress_type,p.CRC] for p in pack.infolist() if not p.is_dir()}
    index.write_text(json.dumps(rows))
    return rows
def fetch(name,desc):
    dest=store/name
    if dest.exists() and dest.stat().st_size==desc[2]:return dest
    offset,compressed,size,method,crc=desc
    last=None
    for attempt in range(3):
        try:
            r=requests.get(PACK+'?entry='+str(offset),headers={'Range':f'bytes={offset}-{offset+compressed+1023}'},timeout=48)
            r.raise_for_status()
            if r.status_code!=206:raise RuntimeError('Archive range unsupported')
            head=r.content
            n,x=struct.unpack_from('<HH',head,26)
            payload=head[30+n+x:30+n+x+compressed]
            raw=zlib.decompress(payload,-15) if method==8 else payload
            if len(raw)!=size or binascii.crc32(raw)&0xffffffff!=crc:raise ValueError(name+' checksum')
            dest.parent.mkdir(parents=True,exist_ok=True)
            dest.write_bytes(raw)
            return dest
        except Exception as ex:
            last=ex
            time.sleep(.35*(attempt+1))
    raise last
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--thumbs',action='store_true')
    arg=ap.parse_args()
    rows=entries()
    if arg.thumbs:
        names=[k for k in rows if k.endswith('.thumb') and any(k.startswith(prefix) for prefix in ['clothes/male_','clothes/shoes','hair/short'])]
    else:
        dirs=['clothes/male_casualsuit05/','clothes/shoes01/','hair/short02/','eyes/low-poly/','eyebrows/eyebrow004/']
        names=[k for k in rows if (any(k.startswith(p) for p in dirs) and not k.endswith(('.thumb','_ao.png'))) or (k.startswith('eyes/materials/') and ('brown' in k and k.endswith('.png')))]
    with ThreadPoolExecutor(5) as threads:files=list(threads.map(lambda s:fetch(s,rows[s]),names))
    if arg.thumbs:
        sheet=Image.new('RGB',(700,((len(files)+4)//5)*141),'#d9d2be')
        pen=ImageDraw.Draw(sheet)
        for j,f in enumerate(files):
            a=Image.open(f).convert('RGB');a.thumbnail((134,109))
            x=j%5*140;y=j//5*141
            sheet.paste(a,(x+(140-a.width)//2,y))
            pen.text((x+2,y+111),f.stem,fill='#161913')
        sheet.save(store/'wardrobe.jpg')
    print('CC0 items checked:',len(files))
if __name__=='__main__':main()
