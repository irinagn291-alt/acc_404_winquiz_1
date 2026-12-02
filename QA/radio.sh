#!/bin/bash
set -euo pipefail
: "${GF_SIMULATOR_UDID:?Run the entire script through the factory simulator pool}"
: "${QA_LABEL:?Set a unique label for the run}"
project=$(cd "$(dirname "$0")/.." && pwd)
evidence="$project/Evidence/$QA_LABEL"
mkdir -p "$evidence"
if ! python3 - "$project/Resources" <<'PYLOCALES'
import json
from pathlib import Path
import sys
resources = Path(sys.argv[1])
cards = json.loads((resources / "Perguntas.json").read_text())
assert all("fi-FI" in c["text"] and "fi-FI" in c["explanation"] and "fi-FI" in c["options"] for c in cards)
assert "fi-FI" in json.loads((resources / "Palavras.json").read_text())
PYLOCALES
then
  printf '%s\n' 'The Tier-1 resources were still being assembled when the pool granted the device.' > "$evidence/not-ready.txt"
  exit 78
fi

# The UI tests log audio cues without opening an audio session.
if [[ "${QA_ALREADY_BOOTED:-}" != "1" ]]; then
  xcrun simctl boot "$GF_SIMULATOR_UDID"
fi
xcrun simctl bootstatus "$GF_SIMULATOR_UDID" -b
xcrun simctl status_bar "$GF_SIMULATOR_UDID" override --time '9:41' --dataNetwork wifi --wifiMode active --wifiBars 3 --batteryState charged --batteryLevel 100

plan=()
if [[ "${QA_PROFILE:-}" == "tablet" ]]; then
  for test in test00OnboardingCarousel test01RulesAndContent test06DuelResumesAfterRelaunch \
      test08TimedRadioDial test09SystemLocalesAndScreens testHomeUSWithDailyResult; do
    plan+=("-only-testing:ProvaCampo/qVerde/$test")
  done
fi

record_start=$(python3 -c 'from time import time; print(time())')
xcrun simctl io "$GF_SIMULATOR_UDID" recordVideo --codec=h264 --force "$evidence/onboarding-raw.mov" > "$evidence/recording.log" 2>&1 &
recorder=$!
trap 'kill -INT "$recorder" 2>/dev/null || true' EXIT

set +e
xcodebuild -project "$project/FutebolQuizBR.xcodeproj" -scheme VerdeMente -configuration CampoDebug \
  -destination "id=$GF_SIMULATOR_UDID" -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 -derivedDataPath /private/tmp/winquiz-build \
  -resultBundlePath "$evidence/Tests.xcresult" -jobs 2 ARCHS=arm64 CODE_SIGNING_ALLOWED=NO \
  ${plan[@]+"${plan[@]}"} test > "$evidence/test.log" 2>&1 &
test_pid=$!
while kill -0 "$test_pid" 2>/dev/null && ! grep -Eq 'WINQUIZ_MORPH_END|Test Case .*test00OnboardingCarousel.* (passed|failed)' "$evidence/test.log"; do
  sleep 0.4
done
kill -INT "$recorder" 2>/dev/null
for attempt in {1..30}; do
  if ! kill -0 "$recorder" 2>/dev/null; then break; fi
  sleep 0.2
done
if kill -0 "$recorder" 2>/dev/null; then kill -TERM "$recorder" 2>/dev/null; fi
wait "$recorder"
wait "$test_pid"
status=$?
xcrun xcresulttool get test-results summary --path "$evidence/Tests.xcresult" > "$evidence/summary.json"
xcrun xcresulttool export attachments --path "$evidence/Tests.xcresult" --output-path "$evidence/Attachments"
xcrun simctl spawn "$GF_SIMULATOR_UDID" log show --style json --last 2h \
  --predicate 'subsystem == "com.futebolquizbr.app" AND category == "RadioCue"' > "$evidence/audio-events.json"
python3 - "$evidence" "$record_start" <<'PY'
from pathlib import Path
import re
import subprocess
import sys
p = Path(sys.argv[1])
start = float(sys.argv[2])
log = (p / 'test.log').read_text()
markers = {name: float(time) for name, time in re.findall(
    r'WINQUIZ_(MORPH_START|MORPH_END|FIRST_LAUNCH|REVERSE_START|REVERSE_END) ([\d.]+)', log)}
raw = p / 'onboarding-raw.mov'
tool = ['xcrun', 'swift', '-module-cache-path', '/private/tmp/wq-launch-swift',
        str(p.parent.parent / 'QA' / 'audit_launch.swift'), str(raw)]
if raw.exists():
    start = raw.stat().st_birthtime
with (p / 'recording.log').open('a') as report:
    if 'FIRST_LAUNCH' in markers and raw.exists():
        subprocess.run([*tool, str(p / 'launch-screen.png'), str(markers['FIRST_LAUNCH'] - start)],
                       stdout=report, stderr=subprocess.STDOUT)
    if markers.keys() >= {'REVERSE_START', 'REVERSE_END'} and raw.exists():
        reverse = markers['REVERSE_START'] + (markers['REVERSE_END'] - markers['REVERSE_START']) * 0.63 - start
        subprocess.run([*tool, str(p / 'onboarding-reverse-intermediate.png'), str(reverse), '--frame'],
                       stdout=report, stderr=subprocess.STDOUT)
if markers.keys() >= {'MORPH_START', 'MORPH_END'} and raw.exists():
    offset = max(0, markers['MORPH_START'] - start - 1.0)
    duration = markers['MORPH_END'] - markers['MORPH_START'] + 1.2
    clip = p / 'onboarding-morph.mov'
    args = ['/usr/bin/avconvert', '--source', str(raw), '--preset', 'Preset1280x720',
            '--output', str(clip), '--start', str(offset), '--duration', str(duration), '--replace']
    with (p / 'recording.log').open('a') as report:
        if subprocess.run(args, stdout=report, stderr=subprocess.STDOUT).returncode == 0:
            if (p / 'launch-screen.png').exists():
                raw.unlink()
PY
printf '%s\n' "$status" > "$evidence/exit-status.txt"
exit "$status"
