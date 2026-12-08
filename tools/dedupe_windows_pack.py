"""Losslessly compact exact duplicate interior textures in an unsigned Godot V3 Windows export.

Usage: python tools/dedupe_windows_pack.py input-export.exe output-new.exe
The input is never written. The output must not already exist. Only selected interior
texture paths may share stored offsets; every packed name and byte stream is verified.
Run the result through the usual game-specific smoke tests before publishing.
"""
import argparse
from collections import namedtuple
import os
from pathlib import Path
import re
import struct

GDPC = b"GDPC"
ERT = namedtuple("Entry", "name offset size digest flags directory_at")
INTERIOR = re.compile(
    r"^\.godot/imported/(?:room_\d+\.(?:jpg|png)|"
    r"kettle_vintage_electric_kettle_diff_2k(?:_3)?\.(?:jpg|png)|"
    r"(?:enlarger|harbour-tea)_table_albedo\.jpg|"
    r"(?:balanced-lamp|desk_lamp_arm_01)_desk_lamp_arm_01_.+\.jpg)"
    r"-[0-9a-f]{32}(?:\.(?:bptc|s3tc))?\.ctex$", re.ASCII
)

def read_at(f, offset, count):
    f.seek(offset)
    data = f.read(count)
    if len(data) != count:
        raise ValueError("Truncated file")
    return data

def val(f, offset, form):
    return struct.unpack("<"+form, read_at(f, offset, struct.calcsize("<"+form)))

def embedded(f):
    total = f.seek(0, os.SEEK_END)
    size, magic = val(f, total - 12, "Q4s")
    start = total - 12 - size
    if magic != GDPC or start <= 0:
        raise ValueError("Only standard embedded exports are supported")
    if read_at(f, 0, 2) != b"MZ":
        raise ValueError("Only Windows PE exports are supported")
    pe, = val(f, 60, "I")
    magic, machine, num_sections = val(f, pe, "4sHH")
    optional = pe + 24
    opt_len, = val(f, pe + 20, "H")
    opt, = val(f, optional, "H")
    if magic != b"PE\x00\x00" or machine != 0x8664 or opt != 0x20b or opt_len < 152:
        raise ValueError("Only standard x64 PE exports are supported")
    if val(f, optional + 144, "II") != (0, 0):
        raise ValueError("Signed exports must not be rewritten")
    if val(f, optional + 64, "I") != (0,):
        raise ValueError("Input has a PE checksum; not a standard unsigned export")
    pack_fixup = None
    for i in range(num_sections):
        section = optional + opt_len + i * 40
        name, vsize, va, rawsize, rawstart = val(f, section, "8sIIII")
        if name.rstrip(b"\0") == b"pck":
            if i != num_sections - 1 or vsize != 8 or rawstart != start or rawsize != size + 12:
                raise ValueError("Unexpected embedded PCK section layout")
            pack_fixup = section + 16
    if pack_fixup is None:
        raise ValueError("Missing PE PCK section")
    magic, ver, major, minor, patch, flags, data_rel, dir_rel = val(f, start, "4s5I2Q")
    if magic != GDPC or (ver, major) != (3, 4) or flags != 2:
        raise ValueError("Unsupported PCK version or flags")
    if not 40 <= data_rel <= dir_rel <= size:
        raise ValueError("Invalid PCK file layout")
    data, directory = start + data_rel, start + dir_rel
    n, = val(f, directory, "I")
    loc = directory + 4
    rows = []
    for _ in range(n):
        length, = val(f, loc, "I")
        if not 1 <= length <= 16384:
            raise ValueError("Invalid PCK path")
        name = read_at(f, loc + 4, length).rstrip(b"\0").decode("utf-8")
        loc += 4 + length
        off, length, digest, row_flags = val(f, loc, "QQ16sI")
        if row_flags or not 0 <= off <= dir_rel - data_rel or off + length > dir_rel - data_rel:
            raise ValueError(f"Invalid or unsupported PCK entry: {name}")
        rows.append(ERT(name, data + off, length, digest, row_flags, loc - directory))
        loc += 36
    if not 0 <= start + size - loc <= 7:
        raise ValueError("Unexpected bytes after PCK directory")
    return total, start, data, directory, loc, pack_fixup, rows

def same(f, g, a, b, size):
    for pos in range(0, size, 1 << 20):
        take = min(1 << 20, size - pos)
        if read_at(f, a + pos, take) != read_at(g, b + pos, take):
            return False
    return True

def append(f, g, offset, size):
    for pos in range(0, size, 1 << 20):
        g.write(read_at(f, offset + pos, min(1 << 20, size - pos)))

def align(g, base, multiple):
    g.write(b"\0" * (-(g.tell() - base) % multiple))

def compact(source, output):
    if source.resolve() == output.resolve() or output.exists():
        raise ValueError("Refusing to overwrite an existing executable")
    partial = output.with_name(output.name + ".partial")
    owned = False
    try:
        with source.open("rb") as inp:
            full, start, data, old_directory, old_end, fixup, rows = embedded(inp)
            directory = bytearray(read_at(inp, old_directory, old_end - old_directory))
            offsets = {}
            choices = {}
            saved = 0
            duplicates = 0
            with partial.open("xb") as out:
                owned = True
                append(inp, out, 0, data)  # PE plus the PCK header; patched below
                for e in sorted(rows, key=lambda q: q.offset):
                    key = e.size, e.digest
                    distinct = (e.offset, e.size)
                    new_off = offsets.get(distinct)
                    if new_off is None:
                        match = None
                        if INTERIOR.fullmatch(e.name):
                            for prior, offset in choices.get(key, []):
                                if same(inp, inp, prior.offset, e.offset, e.size):
                                    match = offset
                                    duplicates += 1
                                    saved += e.size
                                    break
                        if match is None:
                            align(out, data, 32)
                            new_off = out.tell() - data
                            append(inp, out, e.offset, e.size)
                            if INTERIOR.fullmatch(e.name):
                                choices.setdefault(key, []).append((e, new_off))
                        else:
                            new_off = match
                        offsets[distinct] = new_off
                    struct.pack_into("<Q", directory, e.directory_at, new_off)
                if not duplicates:
                    raise ValueError("No eligible exact duplicates")
                align(out, start, 32)
                new_directory = out.tell()
                out.write(directory)
                # The embedded PCK footer must remain exactly at EOF.
                out.write(b"\0" * ((-(out.tell() + 12)) % 8))
                out.write(struct.pack("<Q4s", out.tell() - start, GDPC))
                end = out.tell()
                out.seek(start + 32)
                out.write(struct.pack("<Q", new_directory - start))
                out.seek(fixup)
                out.write(struct.pack("<I", end - start))
            with partial.open("rb") as out:
                _, ns, nd, _, _, nf, rerows = embedded(out)
                if (ns, nd, nf, len(rerows)) != (start, data, fixup, len(rows)):
                    raise ValueError("Unexpected packed header/directory")
                for a, b in zip(rows, rerows):
                    if (a.name, a.digest, a.size, a.flags) != (b.name, b.digest, b.size, b.flags):
                        raise ValueError(f"Changed directory entry: {a.name}")
                    if not same(inp, out, a.offset, b.offset, a.size):
                        raise ValueError(f"Changed resource bytes: {a.name}")
            if output.exists():
                raise ValueError("Output executable appeared while verifying")
            partial.rename(output)
            owned = False
            print(f"before={full} after={end} saved={full-end} duplicates={duplicates} duplicate_payload={saved} verified_entries={len(rows)}")
    finally:
        if owned:
            partial.unlink(missing_ok=True)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    compact(args.source, args.output)
