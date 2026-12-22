"""Combine two thin Mach-O executables into an aligned macOS universal binary."""
from pathlib import Path
import struct
import shutil

dist = Path(__file__).parent / "dist"
bundle = Path("Runmen.app")
executable = bundle / "Contents/MacOS/Runmen"
target = dist / "universal"
shutil.copytree(dist / "arm64" / bundle, target / bundle, dirs_exist_ok=True)
alignment = 14
page = 1 << alignment
header = bytearray(struct.pack(">II", 0xCAFEBABE, 2))
offset = page
slices = []
for arch, cpu in [("amd64", 0x1000007), ("arm64", 0x100000C)]:
    data = (dist / arch / executable).read_bytes()
    magic, kind, subtype = struct.unpack_from("<III", data)
    if magic != 0xFEEDFACF or kind != cpu:
        raise ValueError(f"Unexpected architecture for {arch}")
    header.extend(struct.pack(">IIIII", kind, subtype, offset, len(data), alignment))
    slices.append((offset, data))
    offset = (offset + len(data) + page - 1) // page * page

with (target / executable).open("wb") as out:
    out.write(header)
    for offset, data in slices:
        out.seek(offset)
        out.write(data)
