#!/bin/bash
# Needs Xcode, Godot 4.7.2 and its official iOS export template.
set -euo pipefail

cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
out="$PWD/build/ios"
licenses="$PWD/docs/licenses"
work=$(mktemp -d "${TMPDIR:-/tmp}/axiom.XXXXXXXX")
mkdir -p "$out" "$work/Payload"

# Godot exports sources only. A nonempty placeholder team is required by its
# exporter even though Xcode will build the app without a provisioning profile.
"$GODOT" --headless --import 2>&1 | tee "$work/import.log"
# Godot can return success when a dependent script fails to load.
if grep -E 'SCRIPT ERROR:|ERROR: Failed to load script' "$work/import.log"; then
  exit 1
fi
"$GODOT" --headless --script tests/campaign.gd
"$GODOT" --headless --fixed-fps 60 --script tests/controller.gd
"$GODOT" --headless --export-release iOS "$work/Axiom.ipa"
cd "$work"
test -s Axiom.pck
# Godot includes empty descriptions for unused permissions by default.
plist=Axiom/Axiom-Info.plist
for key in NSCameraUsageDescription NSPhotoLibraryUsageDescription NSMicrophoneUsageDescription; do
  if [[ -z $(plutil -extract "$key" raw -o - "$plist") ]]; then
    plutil -remove "$key" "$plist"
  fi
done
xcodebuild -version
xcodebuild -project Axiom.xcodeproj -scheme Axiom -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$work/DerivedData" \
  ARCHS=arm64 MARKETING_VERSION="0.1.${GITHUB_RUN_NUMBER:-0}" CURRENT_PROJECT_VERSION="${GITHUB_RUN_NUMBER:-1}" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM="" build

app="Payload/Axiom.app"
ditto "DerivedData/Build/Products/Release-iphoneos/Axiom.app" "$app"
cp "$licenses"/Godot-*.txt "$app/"
test -s "$app/Axiom.pck"
plutil -lint "$app/Info.plist"
binary=$(plutil -extract CFBundleExecutable raw -o - "$app/Info.plist")
test -x "$app/$binary"
xcrun lipo "$app/$binary" -verify_arch arm64

# Archive from a fresh directory to prevent stale entries surviving a rebuild.
zip -qry Axiom-unsigned.ipa Payload
unzip -tq Axiom-unsigned.ipa
cp Axiom/Images.xcassets/AppIcon.appiconset/Icon-1024.png "$out/icon.png"
mv Axiom-unsigned.ipa "$out/Axiom.ipa"
cd "$out"
shasum -a 256 Axiom.ipa | tee Axiom.ipa.sha256
