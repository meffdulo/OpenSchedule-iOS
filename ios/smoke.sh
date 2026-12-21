#!/bin/bash
set -exuo pipefail
cd "$(dirname "$0")"
id=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; print(next(d["udid"] for os,items in sorted(json.load(sys.stdin)["devices"].items(),key=lambda x: ("iOS-18-5" in x[0],x[0]),reverse=True) if "iOS" in os for d in items if "iPhone" in d["name"]))')
xcrun simctl boot "$id" || xcrun simctl list devices booted
xcodebuild -project OpenSchedule.xcodeproj -scheme OpenSchedule -configuration Debug -destination "id=$id" -derivedDataPath build build -quiet
xcrun simctl bootstatus "$id" -b
xcrun simctl install "$id" build/Build/Products/Debug-iphonesimulator/OpenSchedule.app
xcrun simctl launch "$id" org.meffdulo.OpenSchedule
sleep 6
mkdir -p screenshots
xcrun simctl io "$id" screenshot screenshots/first-launch.png
for style in shh mac glass; do
  xcrun simctl terminate "$id" org.meffdulo.OpenSchedule
  xcrun simctl launch "$id" org.meffdulo.OpenSchedule "preview=$style"
  sleep 4
  xcrun simctl io "$id" screenshot "screenshots/$style.png"
done
xcrun simctl terminate "$id" org.meffdulo.OpenSchedule
