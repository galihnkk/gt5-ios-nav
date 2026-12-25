#!/usr/bin/env python3
"""Validates GT5 Nav Pro project structure, JSON/JSON5 configs, icons, plist XML, and protocol parity."""
import json
import os
import re
import struct
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []


def check(cond, msg):
    if not cond:
        errors.append(msg)
        print(f"[FAIL] {msg}")
    else:
        print(f"[ OK ] {msg}")


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    if head[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", head[16:24])


def parse_json5_lite(path):
    with open(path, "r", encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"//.*", "", text)
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r",\s*([}\]])", r"\1", text)
    return json.loads(text)


# 1. Watch GT 5 configs
cfg_path = os.path.join(ROOT, "watch-gt5/entry/src/main/config.json")
cfg = json.load(open(cfg_path, encoding="utf-8"))
check("liteWearable" in cfg["module"]["deviceType"], "config.json includes liteWearable deviceType")
perms = {p["name"] for p in cfg["module"].get("reqPermissions", [])}
check("ohos.permission.VIBRATE" in perms, "config.json declares ohos.permission.VIBRATE")
check("pages/index/index" in cfg["module"]["js"][0]["pages"], "config.json registers pages/index/index")

bp = parse_json5_lite(os.path.join(ROOT, "watch-gt5/build-profile.json5"))
prod = bp["app"]["products"][0]
check(re.match(r"^\d+\.\d+\.\d+\(\d+\)$", prod["compatibleSdkVersion"]) is not None,
      f"compatibleSdkVersion format valid ({prod['compatibleSdkVersion']})")
check(re.match(r"^\d+\.\d+\.\d+\(\d+\)$", prod["targetSdkVersion"]) is not None,
      f"targetSdkVersion format valid ({prod['targetSdkVersion']})")

ep = parse_json5_lite(os.path.join(ROOT, "watch-gt5/entry/build-profile.json5"))
check(ep["apiType"] == "faMode", "entry/build-profile.json5 uses faMode")

# 2. Watch string.json & i18n
str_json = json.load(open(os.path.join(ROOT, "watch-gt5/entry/src/main/resources/base/element/string.json"), encoding="utf-8"))
for item in str_json["string"]:
    check(len(item["name"]) <= 22, f"string.json name '{item['name']}' <= 22 chars")
json.load(open(os.path.join(ROOT, "watch-gt5/entry/src/main/js/MainAbility/i18n/id-ID.json"), encoding="utf-8"))
json.load(open(os.path.join(ROOT, "watch-gt5/entry/src/main/js/MainAbility/i18n/en-US.json"), encoding="utf-8"))
print("[ OK ] i18n JSON files valid")

# 3. Icons dimensions
watch_icon = png_size(os.path.join(ROOT, "watch-gt5/entry/src/main/resources/base/media/icon.png"))
check(watch_icon == (114, 114), f"Watch GT 5 icon.png is 114x114 (got {watch_icon})")
ios_icon = png_size(os.path.join(ROOT, "ios-companion/GT5NavApp/Assets.xcassets/AppIcon.appiconset/AppIcon.png"))
check(ios_icon == (1024, 1024), f"iOS AppIcon.png is 1024x1024 (got {ios_icon})")

# 4. Watch JS files avoid JerryScript-unsafe syntax (optional chaining / nullish coalescing)
js_dir = os.path.join(ROOT, "watch-gt5/entry/src/main/js/MainAbility")
for root, _, files in os.walk(js_dir):
    if "wearengine" in root:
        continue
    for fn in files:
        if fn.endswith(".js"):
            p = os.path.join(root, fn)
            src = open(p, encoding="utf-8").read()
            check("?." not in src, f"{fn} has no optional chaining '?.'")
            check("??" not in src, f"{fn} has no nullish coalescing '??'")

# 5. iOS plists & entitlements XML validity
for rel in [
    "ios-companion/GT5NavApp/Info.plist",
    "ios-companion/GT5NavApp/GT5NavApp.entitlements",
    "ios-companion/GT5NavWidgets/Info.plist",
]:
    ET.parse(os.path.join(ROOT, rel))
    print(f"[ OK ] XML valid: {rel}")

# 6. Protocol parity check (Swift WatchNavPayload keys vs JS normalizeNavState)
swift_proto = open(os.path.join(ROOT, "ios-companion/GT5NavApp/Models/WatchProtocol.swift"), encoding="utf-8").read()
js_utils = open(os.path.join(ROOT, "watch-gt5/entry/src/main/js/MainAbility/common/navUtils.js"), encoding="utf-8").read()
shared_keys = [
    "active", "rerouting", "maneuver", "nextManeuver", "distanceToTurn",
    "totalDistance", "tripDistance", "etaSeconds", "speedKmh", "speedLimit",
    "overspeed", "streetName", "nextStreet", "vehicle", "heading",
    "altitude", "slopePct", "totalClimb", "tempC", "rainProb", "rainAlert",
    "darkMode", "muted", "zoom", "mapSeq", "routePoints"
]
for k in shared_keys:
    check((f"var {k}:" in swift_proto) and (f"{k}:" in js_utils), f"Protocol parity key '{k}'")

if errors:
    print(f"\nValidation FAILED with {len(errors)} error(s).")
    sys.exit(1)
print("\nALL VALIDATIONS PASSED!")
