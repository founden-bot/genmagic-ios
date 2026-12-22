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
run() { # run <result name> <test>...
  local result=$1; shift
  local only=(); for t in "$@"; do only+=("-only-testing:GenMagicUITests/WalkTests/$t"); done
  xcodebuild test-without-building -project GenMagic.xcodeproj -scheme GenMagic -derivedDataPath build/derived -destination "id=$DEVICE" \
    -parallel-testing-enabled NO "${only[@]}" -resultBundlePath "build/$result.xcresult" >> test.log 2>&1
}
xcodebuild build-for-testing -project GenMagic.xcodeproj -scheme GenMagic -derivedDataPath build/derived -destination "id=$DEVICE" CODE_SIGNING_ALLOWED=NO > test.log 2>&1 \
  || { grep -E "error:" test.log | sort -u | head -20; exit 1; }
# The first process after an install sends a purchase to Apple's sandbox, which asks for a sign-in and never comes back
# (github.com/UrsSchweigert/TheTasteOfCoffee/issues/267; our walk of 22 Dec 2026). One run that opens the shop and buys
# nothing makes the next ones use the test's own store.
run "$NAME-warm" testWarmUp || echo "the warm-up did not pass"
run "$NAME" "$@"
STATUS=$?
grep -E "Test Case|error:|\*\* TEST" test.log | sort -u | head -40
[ $STATUS = 0 ] || xcrun simctl spawn "$DEVICE" log show --last 8m --predicate 'process == "storekitd"' --style compact 2>/dev/null | grep -iE "purchase|octane|sandbox|dialog|authenticat" | tail -40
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
