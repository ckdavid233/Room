"""Fetch and verify the portable Windows engine and its matching export template."""
import concurrent.futures
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import urllib.request
import zipfile

BASE = 'https://github.com/vorvek/Faster-Godot/releases/download/faster-godot-4.6.4/'
CACHE = Path(os.environ['LOCALAPPDATA']) / 'AfterlightTools' / 'FasterGodot-4.6.4'
CACHE.mkdir(parents=True, exist_ok=True)
checksums = urllib.request.urlopen(BASE+'SHA256SUMS', timeout=60).read().decode().splitlines()
expected = {line.split()[1].lstrip('*'):line.split()[0] for line in checksums if line.strip()}

def acquire(name):
    path = CACHE / name
    if not path.exists() or hashlib.file_digest(path.open('rb'),'sha256').hexdigest() != expected[name]:
        partial = path.with_suffix('.part')
        size = {'Faster-Godot_v4.6.4_win64.exe.zip':83194852,'Faster-Godot_v4.6.4_export_templates.tpz':122232069}[name]
        chunk = 4*1024*1024
        def part(start):
            end=min(size,start+chunk)-1
            target=CACHE / (name+'.'+str(start))
            for attempt in range(5):
                received=target.stat().st_size if target.exists() else 0
                if received == end-start+1:
                    break
                first=start+received
                command=['curl.exe','-fsSL','--connect-timeout','20','--max-time','420','-r',f'{first}-{end}',BASE+name+f'?range={first}']
                if attempt % 2:
                    command+=['--noproxy','*']
                with target.open('ab') as sink:
                    subprocess.run(command,stdout=sink)
            if target.stat().st_size != end-start+1:
                raise ValueError('Incomplete download range')
            return target
        with concurrent.futures.ThreadPoolExecutor(10) as pool:
            parts=list(pool.map(part,range(0,size,chunk)))
        with partial.open('wb') as dst:
            for target in parts:
                with target.open('rb') as src:
                    shutil.copyfileobj(src,dst)
        with partial.open('rb') as f:
            assert hashlib.file_digest(f, 'sha256').hexdigest()==expected[name], 'Checksum failed'
        partial.replace(path)
        for target in parts:
            target.unlink()
    with zipfile.ZipFile(path) as z:
        for member in z.namelist():
            if member.lower().endswith(('.exe','.dll','.txt')) and ('win' in member.lower() or 'license' in member.lower() or 'version' in member.lower() or member.lower().endswith('.dll')):
                dest=CACHE / Path(member).name
                with z.open(member) as src, dest.open('wb') as out:
                    shutil.copyfileobj(src, out)
    print('Verified:', name, flush=True)

with concurrent.futures.ThreadPoolExecutor(2) as pool:
    list(pool.map(acquire,['Faster-Godot_v4.6.4_win64.exe.zip','Faster-Godot_v4.6.4_export_templates.tpz']))
print(CACHE)

