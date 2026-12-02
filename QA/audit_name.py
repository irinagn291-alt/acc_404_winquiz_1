#!/usr/bin/env python3
"""Verify the display name in the built app and its localization bundles."""
from pathlib import Path
import json
import plistlib
import sys

app = Path(sys.argv[1])
expected = b"WinQuiz 1"
required = {"en-GB", "en-US", "ar-SA", "zh-Hant", "pt-BR"}
report = {"expected": expected.decode(), "bundles": {}}

def plist(file):
    return plistlib.loads(file.read_bytes())

def check_display_name(file):
    name = plist(file)["CFBundleDisplayName"]
    assert isinstance(name, str) and name.encode("utf-8") == expected, (file, repr(name))
    return name

bundles = [app, *sorted(app.glob("PlugIns/*.appex")), *sorted(app.glob("Watch/*.app"))]
for bundle in bundles:
    info = plist(bundle / "Info.plist")
    local = {f.parent.stem: check_display_name(f)
             for f in sorted(bundle.glob("*.lproj/InfoPlist.strings"))}
    assert required.issubset(local), (bundle, required - local.keys())
    if bundle == app:
        assert set(info["CFBundleLocalizations"]).issubset(local), (bundle, local)
        assert info["CFBundleIdentifier"] == "com.futebolquizbr.app"
        assert set(info["UIDeviceFamily"]) == {1, 2}
    report["bundles"][bundle.name] = {
        "default": check_display_name(bundle / "Info.plist"),
        "localized": local,
        "identifier": info["CFBundleIdentifier"],
    }

screen = app / (plist(app / "Info.plist")["UILaunchStoryboardName"] + ".storyboardc")
assert screen.is_dir()
assert any(expected in item.read_bytes() or expected.decode().encode("utf-16le") in item.read_bytes()
           for item in screen.rglob("*") if item.is_file())
report["launchStoryboard"] = expected.decode()
report["watchApp"] = any(item.parent.name == "Watch" for item in bundles)
print(json.dumps(report, ensure_ascii=False, indent=2))
