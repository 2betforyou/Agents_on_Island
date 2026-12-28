#!/bin/bash
# Generate the signed Sparkle feed uploaded beside each release ZIP.
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
archive="${1:?Pass the release ZIP path}"
app="${2:?Pass the built app path}"
build_dir="${NOTCHAGENT_BUILD_DIR:-/private/tmp/NotchAgent-build-$UID}"
tools="${SPARKLE_BIN_DIR:-$build_dir/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin}"
account="${SPARKLE_KEY_ACCOUNT:-app.notchagent.desktop.updates}"
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")"
expected_key="$(/usr/libexec/PlistBuddy -c 'Print SUPublicEDKey' "$app/Contents/Info.plist")"
public_key="$("$tools/generate_keys" --account "$account" -p)"
if [ "$public_key" != "$expected_key" ]; then
  printf 'The update signing key does not match the public key in this app.\n' >&2
  exit 1
fi
scratch="$(mktemp -d "${TMPDIR:-/tmp}/aoi-appcast.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
cp "$archive" "$scratch/$(basename "$archive")"
notes="$project_dir/docs/releases/v$version.md"
if [ -f "$notes" ]; then
  cp "$notes" "$scratch/$(basename "${archive%.zip}").md"
fi
feed="$(dirname "$archive")/appcast.xml"
"$tools/generate_appcast" --account "$account" --maximum-deltas 0 --embed-release-notes \
  --download-url-prefix "https://github.com/2betforyou/Agents_on_Island/releases/download/v$version/" \
  -o "$feed" "$scratch"
"$tools/sign_update" --account "$account" --verify "$feed"
printf '\nUpload %s with the release ZIP. Keep the signing key in your login keychain.\n' "$feed"
