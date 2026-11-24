"""Fetch the calibrated PBR surface scans used by the native room."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import requests, hashlib, tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'native/surfaces'
OUT.mkdir(parents=True,exist_ok=True)
SESSION=requests.Session()
SESSION.headers['User-Agent']='AfterlightRoom/1.1 material authoring'
def asset(item):
    source,prefix,maps=item
    entry=SESSION.get('https://api.polyhaven.com/files/'+source,timeout=45).json()
    def file(m):
        key,level=m
        obj=entry[key][level]['jpg']
        path=OUT/(prefix+'-'+{'Diffuse':'color','nor_gl':'normal','Rough':'rough'}[key]+'.jpg')
        if path.exists() and hashlib.md5(path.read_bytes()).hexdigest()==obj['md5']:return
        for retry in range(3):
            try:
                data=requests.get(obj['url'],timeout=(15,65)).content
                if hashlib.md5(data).hexdigest()!=obj['md5']:raise ValueError('incomplete texture')
                path.write_bytes(data)
                print(path.name,len(data),flush=True);return
            except (requests.RequestException,ValueError):
                if retry==2:raise
    with ThreadPoolExecutor(3) as ex:list(ex.map(file,maps))
def job():
    with ThreadPoolExecutor(3) as ex:
        list(ex.map(asset,[
            ('herringbone_parquet','parquet',[('Diffuse','2k'),('nor_gl','2k'),('Rough','1k')]),
            ('grey_plaster_03','plaster',[('Diffuse','2k'),('nor_gl','2k'),('Rough','1k')]),
            ('rough_linen','linen',[('Diffuse','2k'),('nor_gl','1k'),('Rough','1k')]),
        ]))
if __name__=='__main__':job()

