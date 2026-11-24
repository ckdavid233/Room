"""Cache source models in the authoring tools directory and verify Poly Haven hashes."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import hashlib, os, requests, time
CACHE=Path(os.environ['LOCALAPPDATA'])/'AfterlightTools/home-scans'
MODELS={'sofa_02':'2k','vintage_electric_kettle':'2k','food_pears_asian_01':'2k','wooden_bowl_01':'1k','potted_plant_02':'2k'}
def grab(job):
    dest,ref=job
    if dest.exists() and hashlib.md5(dest.read_bytes()).hexdigest()==ref['md5']:return
    dest.parent.mkdir(parents=True,exist_ok=True)
    for n in range(3):
        try:
            response=requests.get(ref['url'],timeout=(12,90),headers={'User-Agent':'Afterlight Home authoring'})
            response.raise_for_status()
            if hashlib.md5(response.content).hexdigest()!=ref['md5']:raise ValueError(dest.name+' checksum')
            dest.write_bytes(response.content);return
        except (requests.RequestException,ValueError):
            if n==2:raise
            time.sleep(n+1)
def fetch(name):
    res=MODELS[name]
    ref=requests.get('https://api.polyhaven.com/files/'+name,timeout=35,headers={'User-Agent':'Afterlight Home authoring'}).json()['gltf'][res]['gltf']
    folder=CACHE/name
    jobs=[(folder/(name+'.gltf'),ref)]+[(folder/name_,f) for name_,f in ref['include'].items()]
    with ThreadPoolExecutor(4) as pool:list(pool.map(grab,jobs))
    print(name,sum(j[1]['size'] for j in jobs),flush=True)
if __name__=='__main__':
    with ThreadPoolExecutor(4) as pool:list(pool.map(fetch,MODELS))
