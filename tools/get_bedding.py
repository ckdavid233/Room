"""Acquire the CC0 bedding scans used by the offline asset compiler."""
from pathlib import Path
import concurrent.futures
import hashlib
import time
import requests

OUT = Path(__file__).resolve().parents[1] / "public" / "bedding"

def get(url, checksum=None):
    for attempt in range(8):
        try:
            response = requests.get(url, timeout=(10, 65))
            response.raise_for_status()
            if checksum and hashlib.md5(response.content).hexdigest() != checksum:
                raise ValueError("Incomplete asset")
            return response
        except (ValueError, requests.RequestException):
            if attempt == 7:
                raise
            time.sleep(1)

def download(entry):
    dest, info = entry
    if dest.exists() and hashlib.md5(dest.read_bytes()).hexdigest() == info["md5"]:
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(get(info["url"], info["md5"]).content)
    print(dest.name, flush=True)

if __name__ == "__main__":
    def info(name):
        return get("https://api.polyhaven.com/files/" + name).json()
    pillow = info("throw_pillows_01")["gltf"]["1k"]["gltf"]
    entries = [(OUT / "pillow.gltf", pillow)]
    entries.extend((OUT / name, asset) for name, asset in pillow["include"].items())
    for kind in ["rough_linen", "wool_boucle"]:
        files = info(kind)
        for key, label in [("Diffuse", "color"), ("nor_gl", "normal"), ("Rough", "roughness")]:
            entries.append((OUT / f"{kind}-{label}.jpg", files[key]["1k"]["jpg"]))
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        list(pool.map(download, entries))
