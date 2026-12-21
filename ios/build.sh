#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p Media
base=../android/app/src/main
cp "$base"/assets/fonts/*.ttf "$base"/assets/licenses/SIL-OFL-1.1.txt ../CREDITS.md ../LICENSE Media/
cp "$base"/assets/fonts/unifont.otf "$base"/assets/fonts/unifont-source.txt Media/
cp "$base"/res/drawable-nodpi/shhware_eye_background.webp Media/
for file in "$base"/feature-res/themes/*/res/drawable-nodpi/{scene_*,backdrop_*,lily_*,higan_bloom*,emblem_*}; do
  if test -f "$file"; then cp "$file" Media/; fi
done
cp "$base"/assets/fonts/*OFL* Media/
for dir in "$base"/assets/pets/*; do
  if test -f "$dir/idle.png"; then cp "$dir/idle.png" "Media/pet_$(basename "$dir").png"; fi
done
cp "$base"/feature-res/pets/*/res/raw/*.mp3 Media/
for file in "$base"/feature-res/themes/*/res/drawable-xxhdpi/*.9.png; do
  cp "$file" "Media/$(basename "$file" .9.png).png"
done
cp "$base"/feature-res/pets/softpaw/res/drawable-nodpi/cat_softpaw.png Media/pet_ash.png
cp "$base"/feature-res/pets/dino/res/drawable-nodpi/dino_preview.png Media/pet_dino.png
cp "$base"/feature-res/themes/softpaw/res/drawable-nodpi/softpaw_pattern.png Media/
cp "$base"/assets/pets/licenses/*.txt Media/
icons=App/Assets.xcassets/AppIcon.appiconset
mkdir -p "$icons"
sips -z 1024 1024 "$base/res/drawable-nodpi/launcher_original.png" --out "$icons/icon.png"
echo '{"info":{"author":"xcode","version":1}}' > App/Assets.xcassets/Contents.json
echo '{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}' > "$icons/Contents.json"
xcodegen generate
swiftc -parse App/*.swift Shared/*.swift
swiftc -parse Widget/*.swift Shared/*.swift
swiftc Shared/Model.swift Tests/main.swift -o /tmp/schedule-tests
/tmp/schedule-tests
xcodebuild -project OpenSchedule.xcodeproj -scheme OpenSchedule -configuration Release -destination 'generic/platform=iOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build -quiet
xcodebuild -project OpenSchedule.xcodeproj -scheme ParserChecks -configuration Debug -destination 'platform=macOS' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build -quiet
build/Build/Products/Debug/ParserChecks
mkdir -p Payload
ditto build/Build/Products/Release-iphoneos/OpenSchedule.app Payload/OpenSchedule.app
test -x Payload/OpenSchedule.app/PlugIns/Timetable.appex/Timetable
ditto -c -k --keepParent Payload OpenSchedule-unsigned.ipa
python3 verify_ipa.py
