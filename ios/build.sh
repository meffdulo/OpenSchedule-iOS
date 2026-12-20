#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p Media
base=../android/app/src/main
cp "$base"/assets/fonts/*.ttf "$base"/assets/licenses/SIL-OFL-1.1.txt ../CREDITS.md ../LICENSE Media/
cp "$base"/res/drawable-nodpi/shhware_eye_background.webp Media/
for file in "$base"/feature-res/themes/*/res/drawable-nodpi/{scene_*,backdrop_*,lily_*,higan_bloom*,emblem_*}; do
  if test -f "$file"; then cp "$file" Media/; fi
done
cp "$base"/assets/fonts/*OFL* Media/
for dir in "$base"/assets/pets/*; do
  if test -f "$dir/idle.png"; then cp "$dir/idle.png" "Media/pet_$(basename "$dir").png"; fi
done
xcodegen generate
swiftc Shared/Model.swift Tests/main.swift -o /tmp/schedule-tests
/tmp/schedule-tests
xcodebuild -project OpenSchedule.xcodeproj -scheme OpenSchedule -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build -quiet
mkdir -p Payload
ditto build/Build/Products/Release-iphoneos/OpenSchedule.app Payload/OpenSchedule.app
test -x Payload/OpenSchedule.app/PlugIns/Timetable.appex/Timetable
ditto -c -k --keepParent Payload OpenSchedule-unsigned.ipa
