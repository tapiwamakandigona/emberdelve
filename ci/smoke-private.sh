#!/usr/bin/env bash
# Caller redirects all output to a disposable private file.
set -euo pipefail
umask 077
PACKAGE="com.tsorostudios.emberdelve"
APK=(deliverables/*.apk)
test "${#APK[@]}" -eq 1
adb wait-for-device
adb logcat -c
adb install -r "${APK[0]}"
adb shell am force-stop "$PACKAGE"
adb shell monkey -p "$PACKAGE" -c android.intent.category.LAUNCHER 1
sleep 25
PID="$(adb shell pidof "$PACKAGE" | tr -d '\r')"
test -n "$PID"
adb logcat -d -b crash > "$RUNNER_TEMP/private-crash.log"
if grep -Eq 'FATAL EXCEPTION|Fatal signal' "$RUNNER_TEMP/private-crash.log"; then
  exit 1
fi
adb exec-out screencap -p > deliverables/android-startup.png
python3 - <<'PY'
import json
from pathlib import Path
p = next(Path("deliverables").glob("*.validation.json"))
report = json.loads(p.read_text())
report.update(emulator_smoke=dict(installed=True, launched=True, alive_after_seconds=25,
                                 fatal_exception_seen=False, api=35, abi="x86_64",
                                 coverage="launch only; no purchase or full gameplay test"))
p.write_text(json.dumps(report, indent=2) + "\n")
PY
