#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
id=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; print(next(d["udid"] for os,items in sorted(json.load(sys.stdin)["devices"].items(),reverse=True) if "iOS" in os for d in items if "iPhone" in d["name"]))')
xcrun simctl boot "$id"
xcodebuild -project OpenSchedule.xcodeproj -scheme OpenSchedule -configuration Debug -destination "id=$id" -derivedDataPath build build -quiet
xcrun simctl bootstatus "$id" -b
xcrun simctl install "$id" build/Build/Products/Debug-iphonesimulator/OpenSchedule.app
xcrun simctl launch "$id" org.meffdulo.OpenSchedule
sleep 6
xcrun simctl spawn "$id" launchctl list | grep -E '^[0-9]+[[:space:]].*org.meffdulo.OpenSchedule'
xcrun simctl io "$id" screenshot first-launch.png
