#!/bin/bash
set -euo pipefail
[[ "${RUNNER_ENVIRONMENT_CHECK:-}" == github-hosted && "$(uname -m)" == arm64 && "$(id -u)" != 0 ]]
sw_vers
app="$HOME/Applications/Relestro.app"
data="$HOME/Library/Application Support/Relestro"
[[ ! -e "$app" && ! -L "$app" && ! -e "$data" && ! -L "$data" ]]
echo "PASS: clean per-user destination and profile"
pkg="$RUNNER_TEMP/Relestro-Setup-macOS-Apple-Silicon.pkg"
base=https://github.com/fengfranklu/relestro-release/releases/download/v0.4.0
curl -fsSL --proto '=https' --retry 2 --max-time 90 -o "$pkg" "$base/${pkg##*/}"
echo "1cc33bd23f104b013e7e4c1d947362dfcfc7ade5415165183786459cdc22608b  $pkg" | shasum -a 256 -c -
pkgutil --check-signature "$pkg" | tee "$RUNNER_TEMP/sig.txt"
grep -Fq 'Developer ID Installer: Mclean Systems Research Group, LLC (2A5ZXX3BLJ)' "$RUNNER_TEMP/sig.txt"
xcrun stapler validate "$pkg"
spctl -a -t install -vv "$pkg"
installer -dominfo -pkg "$pkg" | grep -Fx CurrentUserHomeDirectory
swiftc check.swift -o "$RUNNER_TEMP/check-launch"
caffeinate -u -t 90 &
sleep 1
installer -pkg "$pkg" -target CurrentUserHomeDirectory -verboseR
[[ -x "$app/Contents/MacOS/Relestro.Desktop" ]]
[[ "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" == 0.4.0 ]]
codesign --verify --deep --strict -R='anchor apple generic and certificate leaf[subject.OU] = "2A5ZXX3BLJ"' "$app"
spctl -a -t execute -vv "$app"
echo "PASS: user installation and installed app signature"
"$app/Contents/MacOS/Relestro.Desktop" --local-smoke-test
"$RUNNER_TEMP/check-launch" "$app"
"$RUNNER_TEMP/check-launch" "$app"
# Remove only the verified application in this disposable account.
mkdir -p "$data"
marker=$(mktemp "$data/retention.XXXXXX")
printf 'retained' > "$marker"
[[ -d "$app" && ! -L "$app" && "$app" == "$HOME/Applications/Relestro.app" ]]
rm -rf -- "$app"
[[ ! -e "$app" && "$(cat "$marker")" == retained ]]
echo "PASS: removal preserved the profile marker"
