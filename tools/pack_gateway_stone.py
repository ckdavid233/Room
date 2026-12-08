"""Pack Poly Haven Rock 01 1K source JPGs as small trail-light maps."""
import argparse
from hashlib import md5
from pathlib import Path
from PIL import Image

MAPS = {
    "diffuse": ("trail_light_stone.webp", "5897cd4496982b03cad0c3e2358486c0"),
    "nor_gl": ("trail_light_stone_normal.webp", "d5a1d0797aaeb1ac3520504911058903"),
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    for name, (output, digest) in MAPS.items():
        src = args.source / f"{name}.jpg"
        if md5(src.read_bytes(), usedforsecurity=False).hexdigest() != digest:
            raise ValueError(f"Official 1K map checksum does not match: {src}")
        with Image.open(src) as photo:
            if photo.size != (1024, 1024):
                raise ValueError(f"Unexpected resolution: {photo.size}")
            texture = photo.convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
            texture.save(args.output / output, quality=90, method=6)


if __name__ == "__main__":
    main()
