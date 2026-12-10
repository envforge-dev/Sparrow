"""Validate the unsigned device build; this does not validate signing or distribution."""
from pathlib import Path
import plistlib
import subprocess
import sys

app = Path(sys.argv[1])
with (app / "Info.plist").open("rb") as stream:
    info = plistlib.load(stream)
assert info["CFBundleDisplayName"] == "Calci"
assert info["CFBundleIdentifier"] == "in.mathforge.calculator"
assert info["CFBundleShortVersionString"] == "1.0.0"
assert str(info["CFBundleVersion"]) == "1"
assert "iPhoneOS" in info["CFBundleSupportedPlatforms"]
assert info.get("NSCameraUsageDescription"), "Camera usage disclosure missing"
assert tuple(map(int, info["MinimumOSVersion"].split("."))) == (16, 0)
binary = app / info["CFBundleExecutable"]
assert binary.is_file()
architectures = subprocess.check_output(["lipo", "-archs", str(binary)], text=True).split()
assert "arm64" in architectures
assert (app / "PrivacyInfo.xcprivacy").is_file()
print("Calci unsigned arm64 iPhone release metadata verified.")
