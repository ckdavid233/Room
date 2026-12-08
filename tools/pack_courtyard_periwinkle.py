"""Pack the official 2K Poly Haven Periwinkle glTF with its separately shipped cutout."""
import argparse
import io
import json
import struct
from hashlib import md5
from pathlib import Path
from PIL import Image

INPUTS = {
    "periwinkle_plant_2k.gltf": "44360496e88a0d45c8264b7038bbd145",
    "periwinkle_plant.bin": "dd2ff3280b0d69c3b03fed2753a6ee84",
    "textures/periwinkle_plant_diff_2k.jpg": "b09235daae59c35d2053c69d7f07ef5d",
    "textures/periwinkle_plant_nor_gl_2k.jpg": "1155b5e4229b0ad518e9581da6a880e9",
    "textures/periwinkle_plant_arm_2k.jpg": "dc02c1e078231764a07b34c4b37589cc",
    "textures/periwinkle_plant_opacity_2k.png": "63e47a58bf56a98091302ccc1dd45413",
}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("source", type=Path)
    p.add_argument("output", type=Path)
    args = p.parse_args()
    files = {k: (args.source / k).read_bytes() for k in INPUTS}
    for key, value in files.items():
        if md5(value, usedforsecurity=False).hexdigest() != INPUTS[key]:
            raise ValueError(f"Unexpected official source: {key}")
    gltf = json.loads(files["periwinkle_plant_2k.gltf"])
    binary = bytearray(files["periwinkle_plant.bin"])
    material = gltf["materials"][0]
    color_tex = material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    color_index = gltf["textures"][color_tex]["source"]
    material["alphaMode"] = "MASK"
    material["alphaCutoff"] = 0.42
    material["pbrMetallicRoughness"]["roughnessFactor"] = 1
    material["occlusionTexture"] = {"index": material["pbrMetallicRoughness"]["metallicRoughnessTexture"]["index"]}
    # The supplier stages six botanical variations side by side. Keep the four
    # whose footprints fit the existing narrow beds without overspilling the path.
    gltf["scenes"][gltf.get("scene", 0)]["nodes"] = [0, 2, 3, 5]
    for i, image in enumerate(gltf["images"]):
        uri = image.pop("uri")
        raw = files[uri]
        kind = "image/jpeg"
        if i == color_index:
            rgb = Image.open(io.BytesIO(raw)).convert("RGBA")
            mask = Image.open(io.BytesIO(files["textures/periwinkle_plant_opacity_2k.png"])).convert("L")
            rgb.putalpha(mask)
            out = io.BytesIO()
            rgb.save(out, format="PNG", optimize=True)
            raw = out.getvalue()
            kind = "image/png"
        binary.extend(b"\0" * (-len(binary) % 4))
        image["bufferView"] = len(gltf["bufferViews"])
        image["mimeType"] = kind
        gltf["bufferViews"].append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(raw)})
        binary.extend(raw)
    binary.extend(b"\0" * (-len(binary) % 4))
    gltf["buffers"] = [{"byteLength": len(binary)}]
    encoded = json.dumps(gltf, separators=(",", ":")).encode()
    encoded += b" " * (-len(encoded) % 4)
    result = struct.pack("<4sII", b"glTF", 2, 28 + len(encoded) + len(binary))
    result += struct.pack("<I4s", len(encoded), b"JSON") + encoded
    result += struct.pack("<I4s", len(binary), b"BIN\0") + binary
    args.output.write_bytes(result)


if __name__ == "__main__":
    main()
