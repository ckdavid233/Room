"""Fetch the three verified CC0 veneer PBR maps from Poly Haven's asset API."""
import hashlib
from pathlib import Path
import requests
root=Path(__file__).resolve().parents[1]
out=root/'native/surfaces'
source='black_walnut_veneer_02'
session=requests.Session()
session.headers['User-Agent']='Afterlight interiors / local asset preparation'
catalog=session.get('https://api.polyhaven.com/files/'+source,timeout=30)
catalog.raise_for_status()
files=catalog.json()
for semantic,key in [('color','Diffuse'),('normal','nor_gl'),('rough','Rough')]:
    descriptor=files[key]['2k']['jpg']
    target=out/('walnut-'+semantic+'.jpg')
    if target.exists() and hashlib.md5(target.read_bytes()).hexdigest()==descriptor['md5']:continue
    response=session.get(descriptor['url'],timeout=70)
    response.raise_for_status()
    assert hashlib.md5(response.content).hexdigest()==descriptor['md5']
    target.write_bytes(response.content)
    print(target.name,len(response.content))
