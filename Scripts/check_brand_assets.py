"""Validate source icon pixels, PNG encoding and packaged launch configuration."""
from pathlib import Path
import json
import plistlib
import struct
import sys
import zlib

icon_dir = Path("Resources/Assets.xcassets/AppIcon.appiconset")
catalog = json.loads((icon_dir / "Contents.json").read_text())
entry = catalog["images"][0]
assert entry["size"] == "1024x1024"
png = (icon_dir / entry["filename"]).read_bytes()
assert png[:8] == b"\x89PNG\r\n\x1a\n"
offset = 8
idat = bytearray()
header = None
while offset < len(png):
    length = struct.unpack_from(">I", png, offset)[0]
    kind = png[offset + 4:offset + 8]
    data = png[offset + 8:offset + 8 + length]
    crc = struct.unpack_from(">I", png, offset + 8 + length)[0]
    assert zlib.crc32(kind + data) == crc
    if kind == b"IHDR":
        header = struct.unpack(">IIBBBBB", data)
    elif kind == b"IDAT":
        idat.extend(data)
    elif kind == b"IEND":
        break
    offset += length + 12
assert header == (1024, 1024, 8, 2, 0, 0, 0), "Expected opaque RGB icon"
assert len(zlib.decompress(idat)) == 1024 * (1 + 3 * 1024)
if len(sys.argv) > 1:
    app = Path(sys.argv[1])
    with (app / "Info.plist").open("rb") as file:
        info = plistlib.load(file)
    assert info["CFBundleDisplayName"] == "Calci"
    assert info["UILaunchStoryboardName"] == "LaunchScreen"
    assert (app / "LaunchScreen.storyboardc").is_dir() or any(app.glob("*.lproj/LaunchScreen.storyboardc"))
    assert info.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {}).get("CFBundleIconName") == "AppIcon"
print("Calci brand assets validated.")
