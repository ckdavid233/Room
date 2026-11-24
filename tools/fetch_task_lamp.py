"""Fetch Poly Haven's editable arm-lamp rig and its verified 2K maps."""
import hashlib,os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import requests
cache=Path(os.environ['LOCALAPPDATA'])/'AfterlightTools/desk-lamp'
cache.mkdir(exist_ok=True,parents=True)
url='https://api.polyhaven.com/files/desk_lamp_arm_01'
s=requests.Session();s.headers['User-Agent']='Afterlight interiors 1.2 / offline model preparation'
d=s.get(url,timeout=25);d.raise_for_status()
spec=d.json()['blend']['2k']['blend']
files=[('DeskSource.blend',spec),*spec.get('include',{}).items()]
def fetch(pair):
    name,info=pair;target=cache/name
    if target.exists() and hashlib.md5(target.read_bytes()).hexdigest()==info['md5']:return
    target.parent.mkdir(parents=True,exist_ok=True)
    data=requests.get(info['url'],headers=s.headers,timeout=75);data.raise_for_status()
    assert hashlib.md5(data.content).hexdigest()==info['md5'],name
    target.write_bytes(data.content)
with ThreadPoolExecutor(4) as ex:list(ex.map(fetch,files))
print(cache,len(files))
