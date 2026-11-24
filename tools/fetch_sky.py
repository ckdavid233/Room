"""Download and verify the day panorama used by both courtyard plates."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import hashlib, requests
root=Path(__file__).resolve().parents[1]/'native/surfaces'
def get(item):
    name,res=item
    meta=requests.get('https://api.polyhaven.com/files/'+name,timeout=40).json()['hdri'][res]['hdr']
    dest=root/(name+'.hdr')
    if dest.exists() and hashlib.md5(dest.read_bytes()).hexdigest()==meta['md5']:return
    # Keep retries independent of already received ranges.
    size=meta['size'];chunk=1024*1024
    def part(a):
        end=min(a+chunk,size)-1
        for retry in range(3):
            try:
                r=requests.get(meta['url']+'?segment='+str(a),headers={'Range':f'bytes={a}-{end}'},timeout=(15,55))
                r.raise_for_status()
                if len(r.content)==size:return r.content[a:end+1]
                if len(r.content)==end-a+1:return r.content
                raise ValueError('Short panorama range')
            except (requests.RequestException,ValueError):
                if retry==2:raise
    with ThreadPoolExecutor(5) as executor:
        data=b''.join(executor.map(part,range(0,size,chunk)))
    assert hashlib.md5(data).hexdigest()==meta['md5']
    dest.write_bytes(data)
    print(name,res,len(data),flush=True)
if __name__ == '__main__':
    get(('urban_courtyard_02','4k'))

