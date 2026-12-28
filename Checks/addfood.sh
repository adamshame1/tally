#!/bin/bash
# Opens Add food on each tab in a simulator with 30 foods logged, and fails if the app closes.
set -euo pipefail
app=$1
id=$(defaults read "$app/Info" CFBundleIdentifier)
phone=$(xcrun simctl list devices available | grep -E '^ +iPhone' | tail -1 | grep -oE '[0-9A-F-]{36}')
xcrun simctl bootstatus "$phone" -b
xcrun simctl install "$phone" "$app"
for tab in Manual Describe Search; do
  pid=$(xcrun simctl launch --terminate-running-process "$phone" "$id" -checkAddFood YES -addFoodMode "$tab" | awk '{print $NF}')
  sleep 20
  xcrun simctl io "$phone" screenshot "$tab.png" >/dev/null 2>&1
  if ! kill -0 "$pid" 2>/dev/null; then
    echo "FAILED: the app closed on $tab"
    find ~/Library/Logs/DiagnosticReports -name 'Tally*' -exec head -c 6000 {} \; || true
    exit 1
  fi
  sips -Z 900 "$tab.png" --setProperty format jpeg --out "$tab.jpg" >/dev/null
  echo "$tab JPG:$(base64 -i "$tab.jpg" | tr -d '\n')"
  echo "Add food opens on $tab"
done
