"""Download the calibrated finish maps for the household extension."""
from concurrent.futures import ThreadPoolExecutor
import fetch_surfaces as scans
from pathlib import Path

scans.OUT=Path(__file__).resolve().parents[1]/"native/home"
scans.OUT.mkdir(exist_ok=True)
if __name__=="__main__":
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(scans.asset, [(source,local,[("Diffuse","2k"),("nor_gl","1k"),("Rough","1k")]) for source,local in
                                    [("marble_01","marble"),("terrazzo_tiles","terrazzo"),("brown_leather","hide")]]))
