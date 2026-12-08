"""Repack verified Poly Haven Forest Ground 03 1K JPGs for the runtime."""
import argparse
from hashlib import md5
from pathlib import Path
from PIL import Image

FILES = {
    "diffuse": "0a63f012ae0e3663451b5a0e5049975a",
    "nor_gl": "9f44096b43a0f796ae6f52d7fe784698",
    "rough": "99b60c4ba1dc799e8eddf6e2f1460c09",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    maps = {}
    for name, digest in FILES.items():
        src = args.source / f"{name}.jpg"
        if md5(src.read_bytes(), usedforsecurity=False).hexdigest() != digest:
            raise ValueError(f"Official 1K map checksum does not match: {src}")
        with Image.open(src) as photo:
            if photo.size != (1024, 1024):
                raise ValueError(f"Unexpected resolution: {photo.size}")
            maps[name] = photo.convert("L" if name == "rough" else "RGB")
    color = maps["diffuse"].convert("RGBA")
    color.putalpha(maps["rough"])
    color.save(args.output / "trail_scan.webp", quality=88, method=6, exact=True)
    maps["nor_gl"].save(args.output / "trail_normal.webp", quality=88, method=6)


if __name__ == "__main__":
    main()
