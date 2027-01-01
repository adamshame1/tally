#!/bin/bash
# Packs a finished, unsigned build as an .ipa for SideStore, which signs it with your own Apple ID.
# SideStore reads the permissions to ask for from the app, so they are written in with a placeholder signature.
set -euo pipefail
app=$1 out=$2
work=$(mktemp -d)
mkdir "$work/Payload"
cp -R "$app" "$work/Payload/Tally.app"
app="$work/Payload/Tally.app"
id=$(defaults read "$app/Info" CFBundleIdentifier)
# Every icon that can be chosen in the app has to be listed, or iPhone refuses to switch to it.
for icon in Tally/Assets.xcassets/Icon*.appiconset; do
  plutil -extract "CFBundleIcons.CFBundleAlternateIcons.$(basename "$icon" .appiconset)" json -o - "$app/Info.plist"
done
sign() {
  sed "s/\$(TALLY_BUNDLE_ID)/$id/g" "$2" > "$work/permissions.plist"
  codesign --force --sign - --entitlements "$work/permissions.plist" --generate-entitlement-der "$1"
  codesign -d --entitlements - --xml "$1" 2>/dev/null | tee "$work/found.plist" | grep -q com.apple.developer.healthkit
  grep -q "group.$id<" "$work/found.plist"
}
sign "$app/PlugIns/TallyWidget.appex" TallyWidget.entitlements
sign "$app" Tally.entitlements
echo "$id, $(defaults read "$app/Info" CFBundleDisplayName), widget $(defaults read "$app/PlugIns/TallyWidget.appex/Info" CFBundleIdentifier)"
ls "$app" "$app/Metadata.appintents"
(cd "$work" && zip -qry Tally.ipa Payload)
mv "$work/Tally.ipa" "$out"
ls -l "$out"
