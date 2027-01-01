#!/bin/bash
# Opens Add food on each tab with 30 foods logged, and the Training screens with made-up workouts, in a simulator.
# Fails if the app closes. Prints small pictures in the log, to look at without downloading anything.
set -euo pipefail
trap 'echo "FAILED: line $LINENO: $BASH_COMMAND"' ERR
app=$(cd "$1" && pwd)  # simctl and PlistBuddy want a full path
id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Info.plist")
echo "checking $id"
xcrun simctl list runtimes
# The newest Xcode can come without any iPhone set up, so make one.
phone=$(xcrun simctl list -j | python3 -c '
import json, sys
all = json.load(sys.stdin)
ready = [r for r in all["runtimes"] if r.get("isAvailable") and r.get("platform", "iOS") == "iOS" and "iOS" in r["identifier"]]
if not ready: sys.exit("FAILED: no iOS simulator on this Mac")
newest = max(ready, key=lambda r: [int(n) for n in r["version"].split(".")])
phones = [t["identifier"] for t in newest.get("supportedDeviceTypes", []) if t["name"].startswith("iPhone")]
if not phones: sys.exit("FAILED: no iPhone for " + newest["name"])
print(phones[-1], newest["identifier"])')
echo "using $phone"
phone=$(xcrun simctl create Check $phone)
xcrun simctl bootstatus "$phone" -b
xcrun simctl install "$phone" "$app"
files=$(xcrun simctl get_app_container "$phone" "$id" data)
failed=
open() {
  local name=$1 pid= problem="wasn't drawn in 150 seconds"; shift
  rm -f "$files/tmp/drawn"
  pid=$(xcrun simctl launch --terminate-running-process "$phone" "$id" "$@" | awk '{print $NF}')
  # The app leaves this file when the screen is up. These Macs can be very slow.
  for _ in $(seq 1 75); do
    if ! kill -0 "$pid" 2>/dev/null; then problem="closed the app"; break; fi
    if [ -e "$files/tmp/drawn" ]; then problem=; break; fi
    sleep 2
  done
  sleep 4
  if [ -z "$problem" ] && ! kill -0 "$pid" 2>/dev/null; then problem="closed the app"; fi
  xcrun simctl io "$phone" screenshot "$name.png" >/dev/null 2>&1
  sips -Z 900 "$name.png" --setProperty format jpeg --out "$name.jpg" >/dev/null
  echo "$name JPG:$(base64 -i "$name.jpg" | tr -d '\n')"
  if [ -n "$problem" ]; then echo "FAILED: $name $problem"; failed=1; else echo "opens: $name"; fi
}
open Manual -checkAddFood YES -addFoodMode Manual
open Describe -checkAddFood YES -addFoodMode Describe
open Search -checkAddFood YES -addFoodMode Search
open Scan -checkAddFood YES -addFoodMode Scan
open weighin -checkWeighIn YES
open weights -checkScreen training -trainingPart Weights
open summary -checkScreen training -trainingPart Summary
open coach -checkScreen training -trainingPart Coach
open empty -checkScreen empty -trainingPart Weights
open emptysummary -checkScreen empty -trainingPart Summary
for screen in progress body lift exercise weight reminder nutrition settings appearance; do open $screen -checkScreen $screen; done
if [ -n "$failed" ]; then
  find ~/Library/Logs/DiagnosticReports -name 'Tally*' -exec head -c 6000 {} \; || true
  exit 1
fi
