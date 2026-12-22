#!/bin/bash
# Runs the named tests of UITests/WalkTests.swift on the largest iPhone simulator (6.9", the App Store's picture size)
# and keeps their pictures in build/<name>. Usage: walk.sh <name> <test>...
set -uo pipefail
NAME=$1; shift
mkdir -p "build/$NAME"
DEVICE=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
c=[(rt,x["name"],x["udid"]) for rt,xs in d.items() if "iOS" in rt for x in xs if "Pro Max" in x["name"]]
print(sorted(c)[-1][2])')
echo "Simulator $DEVICE"
xcrun simctl boot "$DEVICE" || true
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
ONLY=(); for t in "$@"; do ONLY+=("-only-testing:GenMagicUITests/WalkTests/$t"); done
xcodebuild test -project GenMagic.xcodeproj -scheme GenMagic -destination "id=$DEVICE" "${ONLY[@]}" \
  -resultBundlePath "build/$NAME.xcresult" CODE_SIGNING_ALLOWED=NO > test.log 2>&1
STATUS=$?
grep -E "Test Case|error:|\*\* TEST" test.log | sort -u | head -40
xcrun xcresulttool export attachments --path "build/$NAME.xcresult" --output-path "build/$NAME" || true
(cd "build/$NAME" && python3 - "$NAME" <<'P'
import json, os, sys
for t in json.load(open("manifest.json")):
    for a in t["attachments"]:
        n = a.get("suggestedHumanReadableName") or a["exportedFileName"]
        if n.endswith(".png"): os.rename(a["exportedFileName"], ("" if n.startswith("store-") else "walk-") + n.split("_")[0] + ".png")
P
)
ls "build/$NAME"
exit $STATUS
