#!/bin/bash
set -euo pipefail
: "${GF_SIMULATOR_UDID:?Run this script through the factory simulator pool}"
project=$(cd "$(dirname "$0")/.." && pwd)
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
label=${QA_LABEL:-Phone}
evidence="$project/Evidence/$label"
mkdir -p "$evidence"
if [ -f "$evidence/exit-status.txt" ]; then
  previous=$(cat "$evidence/exit-status.txt")
  printf 'Existing %s QA result: %s\n' "$label" "$previous"
  exit "$previous"
fi
xcrun simctl boot "$GF_SIMULATOR_UDID"
xcrun simctl bootstatus "$GF_SIMULATOR_UDID" -b
xcrun simctl status_bar "$GF_SIMULATOR_UDID" override --time '9:41' --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState charged --batteryLevel 100
runner=$(python3 - "$project" <<'PYR'
from pathlib import Path
import sys,json,hashlib
p=Path(sys.argv[1]);ready=p/'Build/TestWarmup/ready.json'
try:
 d=json.loads(ready.read_text());files=list((p/'Sources').glob('*.swift'))+[p/'QA/Prova.swift']+[f for f in (p/'Resources').rglob('*') if f.is_file()]+[p/n for n in ['AppInfo.plist','WidgetInfo.plist','Futebol.entitlements','Dia.entitlements','FutebolQuizBR.xcodeproj/project.pbxproj']]
 h=hashlib.sha256()
 for f in sorted(files):h.update(str(f.relative_to(p)).encode());h.update(f.read_bytes())
 r=p/'Build/TestWarmup/Build/Products'/d['runner']
 if h.hexdigest()==d['fingerprint'] and r.exists():print(r)
except (OSError,ValueError,KeyError):pass
PYR
)
set +e
if [ -n "$runner" ]; then
  xcodebuild test-without-building -xctestrun "$runner" -destination "id=$GF_SIMULATOR_UDID" -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -resultBundlePath "$evidence/Tests.xcresult" > "$evidence/test.log" 2>&1
else
  xcodebuild -project "$project/FutebolQuizBR.xcodeproj" -scheme VerdeMente -configuration CampoDebug -destination "id=$GF_SIMULATOR_UDID" -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -derivedDataPath "$project/Build/DerivedData" -resultBundlePath "$evidence/Tests.xcresult" -jobs 2 ARCHS=arm64 CODE_SIGNING_ALLOWED=NO test > "$evidence/test.log" 2>&1
fi
status=$?
set -e
xcrun simctl io "$GF_SIMULATOR_UDID" screenshot "$evidence/final-device.png" || true
xcrun xcresulttool export attachments --path "$evidence/Tests.xcresult" --output-path "$evidence/Attachments" || true
xcrun xcresulttool get test-results summary --path "$evidence/Tests.xcresult" > "$evidence/summary.json" || true
printf '%s\n' "$status" > "$evidence/exit-status.txt"
if [ "${FQ_SINGLE_PASS:-0}" != "1" ]; then
  factory=$(cd "$project/../../../.." && pwd)
  if [ "$label" = "Phone" ]; then
    other=Tablet
    template=4671120C-F54F-4008-A170-413F94D007D6
  else
    other=Phone
    template=AE9C227D-E14A-432A-A75E-3B92932BEBA2
  fi
  if [ ! -f "$project/Evidence/$other/exit-status.txt" ]; then
    xcrun simctl shutdown "$GF_SIMULATOR_UDID"
    set +e
    QA_LABEL="$other" FQ_SINGLE_PASS=1 python3 "$factory/gf/genesis/simulator_pool.py" "$template" bash "$project/QA/qa.sh"
    paired=$?
    set -e
    if [ "$status" = "0" ]; then status=$paired; fi
  fi
fi
exit "$status"
