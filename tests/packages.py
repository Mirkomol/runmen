"""Validate release bundles before emitting checksums."""
import hashlib
import plistlib
import struct
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
dist = root / "dist"
metadata = plistlib.loads((root / "Info.plist").read_bytes())
binaries = {}
checksums = []
for arch in ("amd64", "arm64", "universal"):
    path = dist / f"Runmen-{arch}.zip"
    with zipfile.ZipFile(path) as archive:
        assert archive.testzip() is None
        prefix = "Runmen.app/Contents/"
        assert plistlib.loads(archive.read(prefix + "Info.plist")) == metadata
        for name in ("Runmen.icns", "LICENSE-lucide", "LICENSE-purego"):
            assert archive.read(prefix + "Resources/" + name) == (root / name).read_bytes()
        exe = prefix + "MacOS/Runmen"
        assert archive.getinfo(exe).external_attr >> 16 & 0o111
        binaries[arch] = archive.read(exe)
        for asset in (root / "web").iterdir():
            if asset.is_file():
                assert asset.read_bytes() in binaries[arch], asset
    checksums.append(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}\n")

fat = binaries["universal"]
assert struct.unpack_from(">II", fat) == (0xCAFEBABE, 2)
expected = {0x1000007: "amd64", 0x100000C: "arm64"}
for offset in (8, 28):
    cpu, _, start, length, align = struct.unpack_from(">IIIII", fat, offset)
    thin = binaries[expected.pop(cpu)]
    assert struct.unpack_from("<II", thin) == (0xFEEDFACF, cpu)
    assert start % (1 << align) == 0 and start + length <= len(fat)
    assert struct.unpack_from("<II", fat, start) == (0xFEEDFACF, cpu)
assert not expected
(dist / "SHA256SUMS.txt").write_text("".join(checksums))
print("Verified", metadata["CFBundleShortVersionString"], "for Intel, Apple Silicon and Universal")
