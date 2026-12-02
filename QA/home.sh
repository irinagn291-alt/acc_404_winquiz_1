#!/bin/bash
set -euo pipefail
: "${GF_SIMULATOR_UDID:?Run the entire script through the factory simulator pool}"
project=$(cd "$(dirname "$0")/.." && pwd)
evidence="$project/Evidence/Home-baseline"
mkdir -p "$evidence"

xcrun simctl boot "$GF_SIMULATOR_UDID"
xcrun simctl bootstatus "$GF_SIMULATOR_UDID" -b
if [[ -f /tmp/gf-home-now.py ]]; then
  SIMCTL_CHILD_GF_QA_SILENT=1 SIMCTL_CHILD_WINQUIZ_QA_SILENT=1 python3 /tmp/gf-home-now.py > "$evidence/factory-homes.log" 2>&1 || true
fi
xcrun simctl status_bar "$GF_SIMULATOR_UDID" override --time '9:41' --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState charged --batteryLevel 100
home_status=0
xcodebuild -project "$project/FutebolQuizBR.xcodeproj" -scheme VerdeMente -configuration CampoDebug \
  -destination "id=$GF_SIMULATOR_UDID" -parallel-testing-enabled NO -jobs 2 -derivedDataPath /private/tmp/winquiz-build \
  -resultBundlePath "$evidence/Tests.xcresult" ARCHS=arm64 CODE_SIGNING_ALLOWED=NO \
  -only-testing:ProvaCampo/qVerde/testHomeUSWithDailyResult test > "$evidence/test.log" 2>&1 || home_status=$?

if (( home_status == 0 )); then
xcrun xcresulttool export attachments --path "$evidence/Tests.xcresult" --output-path "$evidence/Attachments"
python3 - "$evidence" <<'PY'
import json
from pathlib import Path
import shutil
import sys

evidence = Path(sys.argv[1])
items = evidence / "Attachments"
manifest = json.loads((items / "manifest.json").read_text())
for test in manifest:
    for attachment in test["attachments"]:
        if attachment["suggestedHumanReadableName"].startswith("home-en-US-live_"):
            path = evidence / "iPhone-home-en-US.png"
            shutil.copyfile(items / attachment["exportedFileName"], path)
            print(path)
            sys.exit(0)
raise SystemExit("Missing screenshot attachment for the completed daily question")
PY
fi

if [[ -f "$evidence/continue-on-current-device" ]]; then
  for ((remaining=120; remaining>0; remaining--)); do
    if [[ -f "$evidence/audit-source-ready" ]]; then
      QA_LABEL=Quality-iPhone QA_ALREADY_BOOTED=1 bash "$project/QA/radio.sh"
      exit $?
    fi
    sleep 1
  done
fi
exit "$home_status"
