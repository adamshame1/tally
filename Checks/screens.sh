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
open() {
  local name=$1 wait=$2; shift 2
  pid=$(xcrun simctl launch --terminate-running-process "$phone" "$id" "$@" | awk '{print $NF}')
  sleep "$wait"
  if ! kill -0 "$pid" 2>/dev/null; then
    echo "FAILED: the app closed on $name"
    find ~/Library/Logs/DiagnosticReports -name 'Tally*' -exec head -c 6000 {} \; || true
    exit 1
  fi
  xcrun simctl io "$phone" screenshot "$name.png" >/dev/null 2>&1
  sips -Z 900 "$name.png" --setProperty format jpeg --out "$name.jpg" >/dev/null
  echo "$name JPG:$(base64 -i "$name.jpg" | tr -d '\n')"
  echo "opens: $name"
}
# The first launch in a new simulator is slow.
open Manual 25 -checkAddFood YES -addFoodMode Manual
open Describe 10 -checkAddFood YES -addFoodMode Describe
open Search 10 -checkAddFood YES -addFoodMode Search
open cardio 10 -checkScreen training -trainingPart "Runs & walks"
open weights 10 -checkScreen training -trainingPart Weights
open summary 10 -checkScreen training -trainingPart Summary
open empty 10 -checkScreen empty -trainingPart Weights
for screen in body session lift exercise weight; do open $screen 10 -checkScreen $screen; done
