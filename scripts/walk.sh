#!/bin/bash
# Runs tests on the largest iPhone simulator (6.9", the App Store's picture size) and keeps their pictures in
# build/<name>. Usage: walk.sh <name> <test>... where a test is one of UITests/WalkTests.swift, or "paid" for the path
# from a new phone to a paid clip inside the app itself (Tests/PaidClipTests.swift). IOS=26.2 picks another simulator.
set -uo pipefail
NAME=$1; shift
mkdir -p "build/$NAME"
DEVICE=$(xcrun simctl list devices available -j | IOS="${IOS:-}" python3 -c '
import json,os,re,sys
d=json.load(sys.stdin)["devices"]
number=lambda rt: [int(n) for n in re.findall(r"\d+", rt.split("iOS")[-1])]
want=[int(n) for n in os.environ["IOS"].split(".")] if os.environ["IOS"] else []
c=[(number(rt),x["name"],x["udid"]) for rt,xs in d.items() if "iOS" in rt for x in xs if "Pro Max" in x["name"]]
c=[x for x in c if x[0][:len(want)]==want]
print(sorted(c)[-1][2]); print(sorted(c)[-1][:2], file=sys.stderr)')
echo "Simulator $DEVICE"
xcrun simctl boot "$DEVICE" || true
(xcrun simctl bootstatus "$DEVICE" -b > boot.log 2>&1) & BOOT=$!
xcodebuild build-for-testing -project GenMagic.xcodeproj -scheme GenMagic -derivedDataPath build/derived -destination "id=$DEVICE" \
  CODE_SIGNING_ALLOWED=NO DEBUG_INFORMATION_FORMAT=dwarf COMPILER_INDEX_STORE_ENABLE=NO > test.log 2>&1 \
  || { grep -E "error:" test.log | sort -u | head -20; exit 1; }
wait $BOOT; date -u +"built and booted %T"
xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
run() { # run <result name> <target/class/test>...
  local result=$1; shift
  local only=(); for t in "$@"; do only+=("-only-testing:$t"); done
  xcodebuild test-without-building -project GenMagic.xcodeproj -scheme GenMagic -derivedDataPath build/derived -destination "id=$DEVICE" \
    -parallel-testing-enabled NO -test-timeouts-enabled YES -default-test-execution-time-allowance 1200 -maximum-test-execution-time-allowance 1200 "${only[@]}" ${AGAIN[@]+"${AGAIN[@]}"} -resultBundlePath "build/$result.xcresult" 2>&1 | tee -a test.log | grep --line-buffered -E "Test Case|error:|PAY |PAID CLIP|\*\* TEST"
}
STATUS=0
UI=()
for t in "$@"; do
  if [ "$t" = ways ]; then
    run "$NAME-warm" GenMagicTests/PaidClipTests/testWarmUp || true
    (sleep 12; xcrun simctl io "$DEVICE" screenshot --type=jpeg "build/$NAME/ways-a.jpg"; sleep 40; xcrun simctl io "$DEVICE" screenshot --type=jpeg "build/$NAME/ways-b.jpg") > /dev/null 2>&1 &
    run "$NAME-ways" GenMagicTests/PaidClipTests/testWaysToPay || STATUS=1
  elif [ "$t" = paid ]; then
    # A run of its own that opens the test shop and buys nothing: the first process after an install may still send a
    # payment to Apple's sandbox, which asks for a sign-in and never comes back (flutter/packages pull 13661).
    run "$NAME-warm" GenMagicTests/PaidClipTests/testWarmUp || echo "the warm-up did not pass"
    (while :; do xcrun simctl io "$DEVICE" screenshot --type=jpeg "build/$NAME/live-$(date -u +%H%M%S).jpg" > /dev/null 2>&1; sleep 9; done) & CAMERA=$!
    # A new phone, so not the one that holds the sample clips.
    PHONE=${TEST_RUNNER_GENMAGIC_PHONE:-}; unset TEST_RUNNER_GENMAGIC_PHONE
    run "$NAME-paid" GenMagicTests/PaidClipTests/testFreePictureThenPaidClip || STATUS=1
    # A process of its own: the app keeps one identity for as long as it runs.
    run "$NAME-cut" GenMagicTests/PaidClipTests/testCutOffPurchaseComesBack || STATUS=1
    kill $CAMERA; export TEST_RUNNER_GENMAGIC_PHONE=$PHONE
  else UI+=("GenMagicUITests/WalkTests/$t"); fi
done
if [ ${#UI[@]} -gt 0 ]; then
  # On a phone that has just started, the first test may never begin or time out on its first question (22 Dec 2026, runs
  # 28 and 29), so the app is opened once before them, and a test that fails gets one more try.
  [ -d "build/$NAME-warm.xcresult" ] || run "$NAME-warm" GenMagicTests/PaidClipTests/testWarmUp || echo "the warm-up did not pass"
  AGAIN=(-retry-tests-on-failure -test-iterations 2)
  run "$NAME" "${UI[@]}" || { STATUS=1; grep -E "error:|Failure Reason|Underlying Error|Testing failed" test.log | tail -8 | cut -c1-400; }
  xcrun xcresulttool export attachments --path "build/$NAME.xcresult" --output-path "build/$NAME" > /dev/null || true
  (cd "build/$NAME" && python3 - <<'P'
import json, os
for t in json.load(open("manifest.json")):
    for a in t["attachments"]:
        n = a.get("suggestedHumanReadableName") or a["exportedFileName"]
        if n.endswith(".png"): os.rename(a["exportedFileName"], ("" if n.startswith("store-") else "walk-") + n.split("_")[0] + ".png")
P
  )
fi
[ $STATUS = 0 ] || perl -e 'alarm shift; exec @ARGV' 90 xcrun simctl spawn "$DEVICE" log show --last 6m --predicate 'process == "storekitd"' --style compact 2>/dev/null | grep -iE "purchase|octane|xcode|dialog|authenticat" | cut -c1-400 | tail -40
ls "build/$NAME"
exit $STATUS
