"""Retrieve the CC0 MakeHuman base mesh, armature and skinning weights."""
from pathlib import Path
import os
import io
import zipfile
import requests
from concurrent.futures import ThreadPoolExecutor

REV="a8bc2d54ff0ac92e78ff71431b1023eda42bf482"
CACHE=Path(os.environ.get("LOCALAPPDATA",Path.home()/".cache"))/"AfterlightTools"/"MakeHuman-hand"
FILES=["makehuman/data/3dobjs/base.obj","makehuman/data/rigs/default.mhskel",
       "makehuman/data/rigs/default_weights.mhw","LICENSE.md"]
PACK="https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip"

class RemotePack(io.RawIOBase):
    def __init__(self):
        super().__init__()
        self.length=int(requests.head(PACK,timeout=20).headers["content-length"])
        self.offset=0
        self.start=-1
        self.chunk=b""
    def tell(self):return self.offset
    def seek(self,amount,where=0):
        self.offset=(0,self.offset,self.length)[where]+amount
        return self.offset
    def read(self,count=-1):
        if count<0:count=self.length-self.offset
        if count==0:return b""
        stop=min(self.offset+count,self.length)
        if self.offset<self.start or stop>self.start+len(self.chunk):
            self.start=self.offset
            end=min(self.length,max(stop,self.offset+65536))-1
            r=requests.get(PACK+"?range="+str(self.start),headers={"Range":f"bytes={self.start}-{end}"},timeout=55)
            r.raise_for_status()
            if r.status_code!=206:raise ValueError("Pack server did not honour the byte range")
            self.chunk=r.content
        start=self.offset-self.start
        self.offset=stop
        return self.chunk[start:start+count]

def skin_image():
    out=CACHE/"skin.png"
    if out.exists():return
    with zipfile.ZipFile(RemotePack()) as pack:
        target=next(n for n in pack.namelist() if n.startswith("skins/young_asian_male/") and n.endswith(".png"))
        out.write_bytes(pack.read(target))
        print("Skin material",target)

def fetch(file):
    out=CACHE/Path(file).name
    if not out.exists():
        r=requests.get("https://raw.githubusercontent.com/makehumancommunity/makehuman/"+REV+"/"+file,timeout=45)
        r.raise_for_status()
        out.write_bytes(r.content)
    return out

if __name__=="__main__":
    CACHE.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(4) as jobs:
        for asset in jobs.map(fetch,FILES):print(asset.name,asset.stat().st_size)
    skin_image()
