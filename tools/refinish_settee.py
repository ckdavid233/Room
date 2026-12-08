"""Refinish only the low roughness part of the settee's existing packed ARM map.

The scan's geometry, UVs, normal/albedo images and ARM red/blue channels are kept.
Uses Pillow; can be run again safely on an already refinished file.
"""
import argparse
import io
import json
from pathlib import Path
import struct

from PIL import Image


def refinish(path: Path) -> None:
    raw = path.read_bytes()
    magic, version, total, n, kind = struct.unpack_from("<4sIIII", raw)
    if (magic, version, total, kind) != (b"glTF", 2, len(raw), 0x4E4F534A):
        raise ValueError("Expected a version-2 binary glTF")
    j = json.loads(raw[20 : 20 + n])
    key = "afterlight_satin_settee_v1"
    extras = j["asset"].setdefault("extras", {})
    if extras.get(key):
        print("Settee already refinished")
        return
    if len(j["materials"]) != 1 or j["materials"][0]["name"] != "sofa_02":
        raise ValueError("Expected the project's single-material settee scan")
    mat = j["materials"][0]["pbrMetallicRoughness"]
    image_idx = j["textures"][mat["metallicRoughnessTexture"]["index"]]["source"]
    record = j["images"][image_idx]
    if "_arm_" not in record.get("name", ""):
        raise ValueError("Expected an AO/roughness/metalness packed texture")
    size, bin_type = struct.unpack_from("<II", raw, 20 + n)
    data = raw[28 + n :]
    if len(data) != size or bin_type != 0x004E4942 or len(j["buffers"]) != 1:
        raise ValueError("Expected one embedded binary buffer")
    view_index = record["bufferView"]
    view = j["bufferViews"][view_index]
    offset = view.get("byteOffset", 0)
    end = offset + view["byteLength"]
    if view.get("buffer") != 0:
        raise ValueError("Expected packed texture in the only buffer")
    for idx, v in enumerate(j["bufferViews"]):
        position = v.get("byteOffset", 0)
        if idx != view_index and position < end and position + v["byteLength"] > offset:
            raise ValueError("Texture aliases another buffer view")
    rough_src = Image.open(io.BytesIO(data[offset:end])).convert("RGB")
    a, g, m = rough_src.split()

    def lift(i: int) -> int:
        r = i / 255
        x = min(1.0, max(0.0, (0.54 - r) / 0.54))
        return round(255 * (r + 0.30 * x * x * (3.0 - 2.0 * x)))

    packed = Image.merge("RGB", (a, g.point([lift(i) for i in range(256)]), m))
    out = io.BytesIO()
    packed.save(out, format="PNG", optimize=True)
    payload = out.getvalue()
    # Keep subsequent interleaved mesh accessors aligned exactly as before.
    padding = bytes((view["byteLength"] - len(payload)) % 4)
    delta = len(payload) + len(padding) - view["byteLength"]
    updated = data[:offset] + payload + padding + data[end:]
    view["byteLength"] = len(payload)
    for idx, v in enumerate(j["bufferViews"]):
        if idx != view_index and v.get("byteOffset", 0) >= end:
            v["byteOffset"] += delta
    j["buffers"][0]["byteLength"] += delta
    record["mimeType"] = "image/png"
    extras[key] = True
    doc = json.dumps(j, separators=(",", ":")).encode("utf-8")
    doc += b" " * (-len(doc) % 4)
    result = (struct.pack("<4sIIII", b"glTF", 2, 28 + len(doc) + len(updated),
                          len(doc), 0x4E4F534A) + doc
              + struct.pack("<II", len(updated), 0x004E4942) + updated)
    cand = path.with_suffix(".candidate")
    cand.write_bytes(result)
    cand.replace(path)
    print(f"Settee roughness refined: {rough_src.width}x{rough_src.height} (same packed map binding)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("asset", nargs="?", type=Path, default=Path(__file__).resolve().parents[1]
                        / "native" / "home" / "scans" / "settee.glb")
    refinish(parser.parse_args().asset)
