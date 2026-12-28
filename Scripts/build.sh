#!/bin/bash
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
build_dir="${NOTCHAGENT_BUILD_DIR:-/private/tmp/NotchAgent-build-$UID}"
mkdir -p "$build_dir"
# Hardened Runtime requires the app and embedded Sparkle framework to share an Apple identity.
signing_identity="${NOTCHAGENT_SIGNING_IDENTITY:-}"
if [ -z "$signing_identity" ]; then
  signing_identity="$(security find-identity -v -p codesigning | sed -nE 's/.*"(Developer ID Application:[^"]+)".*/\1/p' | head -1)"
  if [ -z "$signing_identity" ]; then
    signing_identity="$(security find-identity -v -p codesigning | sed -nE 's/.*"(Apple Development:[^"]+)".*/\1/p' | head -1)"
  fi
fi
if [ -z "$signing_identity" ] || [ "$signing_identity" = - ]; then
  printf 'A valid Apple signing identity is required for a Hardened Runtime release with Sparkle. Set NOTCHAGENT_SIGNING_IDENTITY, or run a Debug build from Xcode.\n' >&2
  exit 1
fi
signing_team="$(security find-certificate -c "$signing_identity" -p | openssl x509 -noout -subject -nameopt multiline | sed -nE 's/^ *organizationalUnitName *= *([A-Z0-9]{10})$/\1/p' | head -1)"
[ -n "$signing_team" ] || { printf 'Could not read the signing team.\n' >&2; exit 1; }
swift "$project_dir/Scripts/MakeIcon.swift" "$build_dir/AppIcon.iconset"
iconutil -c icns "$build_dir/AppIcon.iconset" -o "$project_dir/Resources/AppIcon.icns"
xcodebuild -project "$project_dir/NotchAgent.xcodeproj" -scheme NotchAgent \
  -configuration Release -derivedDataPath "$build_dir/DerivedData" \
  -destination 'generic/platform=macOS' \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$signing_identity" DEVELOPMENT_TEAM="$signing_team" build
printf '\nBuilt: %s\n' "$build_dir/DerivedData/Build/Products/Release/NotchAgent.app"
