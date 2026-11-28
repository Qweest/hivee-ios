#!/bin/bash
# Builds the Debug app, installs it on a simulator and runs the Maestro flows in .maestro/ against
# it in demo mode. Uses the first booted iPhone simulator unless SIMULATOR names another (a name or
# UDID). Extra arguments go to `maestro test`, e.g. a single flow: scripts/ui-tests.sh .maestro/chat.yaml
set -euo pipefail
cd "$(dirname "$0")/.."

maestro="$(command -v maestro || echo "$HOME/.maestro/bin/maestro")"
[[ -x "$maestro" ]] || { echo "Maestro isn't installed: https://docs.maestro.dev/getting-started/installing-maestro" >&2; exit 1; }

device="${SIMULATOR:-$(xcrun simctl list devices booted | sed -nE 's/^ +iPhone.*\(([0-9A-F-]{36})\) \(Booted\).*/\1/p' | head -1)}"
[[ -n "$device" ]] || { echo "Boot an iPhone simulator first, or set SIMULATOR." >&2; exit 1; }

derived_data=.build/ui-tests
xcodebuild -project Hivee.xcodeproj -scheme Hivee -configuration Debug -destination "platform=iOS Simulator,id=$device" \
  -derivedDataPath "$derived_data" ARCHS=arm64 -quiet build
xcrun simctl install "$device" "$derived_data/Build/Products/Debug-iphonesimulator/Hivee.app"

if [[ $# -eq 0 ]]; then set -- .maestro; fi
"$maestro" --device "$device" test "$@"
