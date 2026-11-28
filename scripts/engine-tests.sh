#!/bin/bash
# Two-simulator test against the real engine and SimpleX's public servers: simulator A creates a
# room, its invite is read from the QR code on A's screen, simulator B opens the link and joins,
# and a message goes each way. It uses two simulators of its own ("Hivee Engine Test A" and "B"),
# created on first use and reset to a fresh install every run, so no other simulator's data is
# touched. Needs the network. KEEP=1 leaves both simulators running afterwards.
set -euo pipefail
cd "$(dirname "$0")/.."

maestro="$(command -v maestro || echo "$HOME/.maestro/bin/maestro")"
[[ -x "$maestro" ]] || { echo "Maestro isn't installed: https://docs.maestro.dev/getting-started/installing-maestro" >&2; exit 1; }

bundle=com.midnightcat.hivee
device_type="${DEVICE_TYPE:-com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro}"
runtime="$(xcrun simctl list runtimes | sed -nE 's/^iOS .* - (com\.apple\.CoreSimulator\.SimRuntime\.iOS-[0-9-]+)$/\1/p' | tail -1)"
[[ -n "$runtime" ]] || { echo "No iOS simulator runtime is installed." >&2; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

simulator() {
  local name="Hivee Engine Test $1" id
  id="$(xcrun simctl list devices | sed -nE "s/^ +$name \(([0-9A-F-]{36})\).*/\1/p" | head -1)"
  [[ -n "$id" ]] || id="$(xcrun simctl create "$name" "$device_type" "$runtime")"
  echo "$id"
}
run() { "$maestro" --device "$1" test "${@:2}"; }

a="$(simulator A)"
b="$(simulator B)"
echo "==> Simulators: A $a, B $b"
for id in "$a" "$b"; do
  xcrun simctl boot "$id" 2>/dev/null || true
  xcrun simctl bootstatus "$id" -b >/dev/null
done

echo "==> Building the Debug app"
derived_data=.build/ui-tests
xcodebuild -project Hivee.xcodeproj -scheme Hivee -configuration Debug -destination "platform=iOS Simulator,id=$a" \
  -derivedDataPath "$derived_data" ARCHS=arm64 -quiet build

# Uninstalling removes the app's data and its App Group container; the database key lives in the
# Keychain, which survives that, so it is reset too. Each run then starts with a new profile.
for id in "$a" "$b"; do
  xcrun simctl uninstall "$id" "$bundle" 2>/dev/null || true
  xcrun simctl keychain "$id" reset
  xcrun simctl install "$id" "$derived_data/Build/Products/Debug-iphonesimulator/Hivee.app"
done

echo "==> Starting the engine on both"
run "$a" .maestro/engine/launch.yaml &
launch_a=$!
run "$b" .maestro/engine/launch.yaml
wait "$launch_a"

echo "==> A creates a room"
run "$a" .maestro/engine/create-invite.yaml
xcrun simctl io "$a" screenshot "$work/invite.png" >/dev/null 2>&1
link="$(swift scripts/read-qr.swift "$work/invite.png")"
[[ "$link" == hivee://invite\?link=* ]] || { echo "The QR code on A isn't a Hivee invite: $link" >&2; exit 1; }

echo "==> B joins through the link"
xcrun simctl openurl "$b" "$link"
run "$b" .maestro/engine/accept-invite.yaml
run "$a" .maestro/engine/wait-connected.yaml

tag="$(date +%H%M%S)"
echo "==> A sends to B"
run "$a" -e MESSAGE="Hello from A $tag" .maestro/engine/send.yaml
run "$b" -e MESSAGE="Hello from A $tag" .maestro/engine/expect.yaml
echo "==> B replies to A"
run "$b" -e MESSAGE="Reply from B $tag" .maestro/engine/send.yaml
run "$a" -e MESSAGE="Reply from B $tag" .maestro/engine/expect.yaml

if [[ "${KEEP:-}" != 1 ]]; then
  xcrun simctl shutdown "$a" "$b" 2>/dev/null || true
fi
echo "Engine test passed."
