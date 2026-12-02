#!/bin/bash
set -euo pipefail
: "${GF_SIMULATOR_UDID:?Run this script through the factory simulator pool}"
project=$(cd "$(dirname "$0")/.." && pwd)
: "${QA_LABEL:?Name the evidence directory}"
evidence="$project/Evidence/$QA_LABEL"
mkdir -p "$evidence"

# UI tests enable silent QA before launch and record any radio cue events.
xcrun simctl boot "$GF_SIMULATOR_UDID"
xcrun simctl bootstatus "$GF_SIMULATOR_UDID" -b
set +e
xcodebuild -project "$project/FutebolQuizBR.xcodeproj" -scheme VerdeMente -configuration CampoDebug \
  -destination "id=$GF_SIMULATOR_UDID" -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 -derivedDataPath /private/tmp/winquiz-build \
  -resultBundlePath "$evidence/Tests.xcresult" -jobs 2 ARCHS=arm64 CODE_SIGNING_ALLOWED=NO \
  -only-testing:ProvaCampo/qVerde/test01RulesAndContent \
  -only-testing:ProvaCampo/qVerde/test05EditorialDuelStateAndProgress \
  -only-testing:ProvaCampo/qVerde/test06DuelResumesAfterRelaunch \
  -only-testing:ProvaCampo/qVerde/test07QuestionIDInFiveLocales test > "$evidence/test.log" 2>&1
status=$?
xcrun xcresulttool get test-results summary --path "$evidence/Tests.xcresult" > "$evidence/summary.json"
xcrun xcresulttool export attachments --path "$evidence/Tests.xcresult" --output-path "$evidence/Attachments"
printf '%s\n' "$status" > "$evidence/exit-status.txt"
exit "$status"
