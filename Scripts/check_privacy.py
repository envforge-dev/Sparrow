"""Validate MathForge's expected app-level privacy declaration."""
import pathlib
import plistlib
import sys

path = pathlib.Path(sys.argv[1])
with path.open("rb") as file:
    manifest = plistlib.load(file)
assert manifest["NSPrivacyTracking"] is False, "Unexpected tracking declaration"
assert manifest["NSPrivacyTrackingDomains"] == [], "Unexpected tracking domains"
assert manifest["NSPrivacyCollectedDataTypes"] == [], "Unexpected data collection"
assert manifest["NSPrivacyAccessedAPITypes"] == [
    {
        "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
        "NSPrivacyAccessedAPITypeReasons": ["CA92.1"],
    }
], "Required-reason API declaration changed"
print("MathForge privacy manifest matches expected declaration.")
