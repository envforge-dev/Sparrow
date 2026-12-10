"""Report measured unsigned iPhone release bundle sizes, not App Store estimates."""
import argparse
import collections
import json
import os
from pathlib import Path
import plistlib
import subprocess
import zipfile

p = argparse.ArgumentParser()
p.add_argument("app", type=Path)
p.add_argument("--output", type=Path, required=True)
args = p.parse_args()
app = args.app.resolve()
with (app / "Info.plist").open("rb") as f:
    info = plistlib.load(f)
executable = info["CFBundleExecutable"]
binary = app / executable

def classify(path):
    parts = path.parts
    name = path.name
    if parts[0] == executable:
        return "Main executable"
    if parts[0] == "Frameworks":
        return "Embedded frameworks and dylibs"
    if parts[0] == "PlugIns":
        return "App extensions"
    if parts[0] == "_CodeSignature":
        return "Code signature resources"
    if name == "Assets.car":
        return "Compiled asset catalog"
    if name.startswith("AppIcon") or name.startswith("Calci") and name.endswith(".png"):
        return "Standalone icons"
    if name == "PrivacyInfo.xcprivacy":
        return "Privacy manifest"
    if any(part.endswith(".storyboardc") for part in parts):
        return "Launch and storyboard resources"
    if name in {"Info.plist", "PkgInfo", "embedded.mobileprovision"}:
        return "App metadata and provisioning"
    return "Other resources"

rows = []
groups = collections.defaultdict(lambda: {"files": 0, "bytes": 0, "allocated_bytes": 0})
with zipfile.ZipFile(args.output.with_suffix(".zip"), "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for file in sorted(app.rglob("*")):
        if not file.is_file() or file.is_symlink():
            continue
        rel = file.relative_to(app)
        st = file.stat()
        category = classify(rel)
        size = st.st_size
        allocated = st.st_blocks * 512
        rows.append({"path": str(rel), "category": category, "bytes": size, "allocated_bytes": allocated})
        groups[category]["files"] += 1
        groups[category]["bytes"] += size
        groups[category]["allocated_bytes"] += allocated
        z.write(file, "Payload/" + app.name + "/" + str(rel))

linked = subprocess.check_output(["otool", "-L", str(binary)], text=True).splitlines()[1:]
total = sum(row["bytes"] for row in rows)
report = {
    "commit": os.environ.get("GITHUB_SHA", "local"),
    "configuration": "Release / iphoneos / unsigned",
    "display_name": info.get("CFBundleDisplayName"),
    "version": info.get("CFBundleShortVersionString"),
    "build": info.get("CFBundleVersion"),
    "minimum_ios": info.get("MinimumOSVersion"),
    "architecture": subprocess.check_output(["lipo", "-archs", str(binary)], text=True).strip(),
    "bundle_regular_file_bytes": total,
    "bundle_regular_file_allocated_bytes_on_runner": sum(row["allocated_bytes"] for row in rows),
    "file_count": len(rows),
    "unsigned_deflate_zip_bytes": args.output.with_suffix(".zip").stat().st_size,
    "main_executable_bytes": binary.stat().st_size,
    "categories": dict(groups),
    "files": rows,
    "linked_libraries": [line.strip() for line in linked if line.strip()],
    "limitations": [
        "Regular file totals exclude directory metadata and symlinks; filesystem allocation is measured on the runner, not the iPhone.",
        "Unsigned compressed ZIP is a size proxy, not a signed installable IPA or App Store download size.",
        "App Store thinning, signing, encryption, device storage allocation and user data can change final size.",
        "System frameworks are provided by iOS and are not counted as embedded app files."
    ]
}
args.output.write_text(json.dumps(report, indent=2) + "\n")
print("CALCI_SIZE_REPORT_BEGIN")
print(json.dumps(report, indent=2))
print("CALCI_SIZE_REPORT_END")
if os.environ.get("GITHUB_STEP_SUMMARY"):
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as out:
        out.write("# Calci measured unsigned iPhone Release size\n\n")
        out.write(f"Commit: {report['commit']}\n\n")
        out.write(f"Total file bytes: {total:,} ({total / 1_000_000:.3f} MB / {total / 1048576:.3f} MiB)\n\n")
        out.write(f"Executable: {report['main_executable_bytes']:,} bytes\n\n")
        out.write(f"Unsigned ZIP: {report['unsigned_deflate_zip_bytes']:,} bytes\n\n")
        out.write("| Category | Files | Bytes |\n|---|---:|---:|\n")
        for name, g in sorted(groups.items(), key=lambda item: -item[1]["bytes"]):
            out.write(f"| {name} | {g['files']} | {g['bytes']:,} |\n")
        out.write("\nNot an App Store download or installed-on-device size.\n")
