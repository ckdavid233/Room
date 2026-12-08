"""Fetch the pinned Faster-Godot Windows editor and export templates."""
import concurrent.futures
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import zipfile

BASE = 'https://github.com/vorvek/Faster-Godot/releases/download/faster-godot-4.6.4/'
# The byte lengths and SHA-256 hashes are from the pinned upstream release.
ASSETS = {
    'Faster-Godot_v4.6.4_win64.exe.zip': (
        83194852, 'e2859a026f94be12e5caa08569a6ad6cf0e677d1decfc868fcc703ac63f22552',
    ),
    'Faster-Godot_v4.6.4_export_templates.tpz': (
        122232069, '7234b3f49cff5ef9fc83023fbd2197d04a5826a6f3e4f3d89fc1a28716b2e59f',
    ),
}

def cache_dir():
    default = Path(os.environ['LOCALAPPDATA']) / 'AfterlightTools' / 'FasterGodot-4.6.4'
    return Path(os.environ.get('AFTERLIGHT_ENGINE_DIR', str(default))).resolve()

def valid(path, size, digest):
    if not path.exists() or path.stat().st_size != size:
        return False
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest() == digest

def fetch_archive(path, size, digest):
    curl = ['curl.exe', '-fsSL', '--connect-timeout', '20']
    partial = path.with_suffix('.part')
    direct = subprocess.run(curl + ['--max-time', '70', '-o', str(partial), BASE + path.name])
    if direct.returncode == 0 and valid(partial, size, digest):
        partial.replace(path)
        return
    partial.unlink(missing_ok=True)
    chunk = 4 * 1024 * 1024

    def part(start):
        end = min(size, start + chunk) - 1
        target = path.with_name(f'{path.name}.range-{start}')
        want = end - start + 1
        if target.exists() and target.stat().st_size == want:
            return target
        for attempt in range(4):
            cmd = curl + ['--max-time', '60', '-r', f'{start}-{end}', '--max-filesize',
                          str(want), '-o', str(target), f'{BASE}{path.name}?range={start}']
            if attempt % 2:
                cmd += ['--noproxy', '*']
            status = subprocess.run(cmd)
            if status.returncode == 0 and target.exists() and target.stat().st_size == want:
                return target
            target.unlink(missing_ok=True)
        raise RuntimeError(f'Download failed: {path.name} bytes {start}-{end}. See README for manual download.')

    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        parts = list(pool.map(part, range(0, size, chunk)))
    with partial.open('wb') as dst:
        for target in parts:
            with target.open('rb') as src:
                shutil.copyfileobj(src, dst)
    if not valid(partial, size, digest):
        partial.unlink(missing_ok=True)
        for target in parts:
            target.unlink(missing_ok=True)
        raise RuntimeError(f'SHA-256 validation failed: {path.name}. See README for manual download.')
    partial.replace(path)
    for target in parts:
        target.unlink()

def acquire(cache, name):
    path = cache / name
    size, digest = ASSETS[name]
    if not valid(path, size, digest):
        fetch_archive(path, size, digest)
    with zipfile.ZipFile(path) as archive:
        for member in archive.namelist():
            suffix = member.lower()
            if suffix.endswith(('.exe', '.dll', '.txt')) and (
                'win' in suffix or 'license' in suffix or 'version' in suffix or suffix.endswith('.dll')
            ):
                dest = cache / Path(member).name
                with archive.open(member) as src, dest.open('wb') as out:
                    shutil.copyfileobj(src, out)
    print(f'Verified: {name}', flush=True)

def main():
    cache = cache_dir()
    cache.mkdir(parents=True, exist_ok=True)
    for name in ASSETS:
        acquire(cache, name)
    print(cache)

if __name__ == '__main__':
    main()
