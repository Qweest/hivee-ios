#!/bin/bash
# The daily story against the real engine and SimpleX's public servers, on two simulators of its
# own ("Hivee Engine Test A" and "B", created on first use, so no other simulator is touched).
# Both are erased first, so each run starts as two new users, and builds up state the way real
# use does: two rooms connected in each direction, messages both ways, catching up after a cold
# start and from the background with unread badges and "New", opening a room from a notification
# with the app in the background and closed, deleting a room ("Left the room" on the other side),
# and a restart that must bring everything back. It stops at the first failing step.
#
# A allows notifications and B declines. Simulators get no push token from Apple, so nothing
# registers with Hivee's notification server; the notifications A opens are pushed by this script
# with `simctl push`, shaped like the ones the notification extension shows.
#
# Each run's results go to .build/test-runs/<date-time>/: a log, summary.txt (PASSED or the
# failing step), and per step Maestro's output and, on failure, a screenshot of each simulator.
# Needs the network. KEEP=1 leaves both simulators running afterwards.
set -euo pipefail
cd "$(dirname "$0")/.."

maestro="$(command -v maestro || echo "$HOME/.maestro/bin/maestro")"
[[ -x "$maestro" ]] || { echo "Maestro isn't installed: https://docs.maestro.dev/getting-started/installing-maestro" >&2; exit 1; }

bundle=com.midnightcat.hivee
flows=.maestro/engine
device_type="${DEVICE_TYPE:-com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro}"
runtime="$(xcrun simctl list runtimes | sed -nE 's/^iOS .* - (com\.apple\.CoreSimulator\.SimRuntime\.iOS-[0-9-]+)$/\1/p' | tail -1)"
[[ -n "$runtime" ]] || { echo "No iOS simulator runtime is installed." >&2; exit 1; }

run_dir=".build/test-runs/$(date +%Y-%m-%d_%H%M%S)"
mkdir -p "$run_dir"
exec > >(tee "$run_dir/log.txt") 2>&1
started=$(date +%s)
step_number=0
current="setting up"
finish() {
  local code=$?
  if [[ $code -eq 0 ]]; then
    echo "PASSED in $(( $(date +%s) - started ))s" > "$run_dir/summary.txt"
  else
    echo "FAILED at: $current (after $(( $(date +%s) - started ))s)" > "$run_dir/summary.txt"
  fi
  echo "$(cat "$run_dir/summary.txt"). Results: $run_dir"
  if [[ "${KEEP:-}" != 1 && -n "${a:-}" ]]; then xcrun simctl shutdown "$a" "$b" 2>/dev/null || true; fi
}
trap finish EXIT

simulator() {
  local name="Hivee Engine Test $1" id
  id="$(xcrun simctl list devices | sed -nE "s/^ +$name \(([0-9A-F-]{36})\).*/\1/p" | head -1)"
  [[ -n "$id" ]] || id="$(xcrun simctl create "$name" "$device_type" "$runtime")"
  echo "$id"
}

# step <A|B> <description> <flow> [NAME=value ...]: runs one flow on one simulator. On failure it
# saves a screenshot of both simulators next to Maestro's output and stops the run.
step() {
  local side="$1" description="$2" flow="$3"; shift 3
  local device; [[ "$side" == A ]] && device="$a" || device="$b"
  step_number=$((step_number + 1))
  current="$(printf '%02d' "$step_number") $side: $description"
  local dir="$run_dir/$(printf '%02d' "$step_number")-$side-$flow"
  echo "==> $current"
  local env=()
  for pair in "$@"; do env+=(-e "$pair"); done
  if ! "$maestro" --device "$device" test ${env[@]+"${env[@]}"} --debug-output "$dir" --flatten-debug-output \
      "$flows/$flow.yaml" > "$dir.log" 2>&1; then
    grep -E "FAILED|Assertion|not found" "$dir.log" | head -5 || true
    xcrun simctl io "$a" screenshot "$dir-A.png" >/dev/null 2>&1 || true
    xcrun simctl io "$b" screenshot "$dir-B.png" >/dev/null 2>&1 || true
    exit 1
  fi
}

# connect <creator> <joiner> <name>: the creator makes a room, the joiner opens its invite from the
# QR code on the creator's screen, and both name the room <name>.
connect() {
  local creator="$1" joiner="$2" name="$3" creator_id joiner_id link
  [[ "$creator" == A ]] && { creator_id="$a"; joiner_id="$b"; } || { creator_id="$b"; joiner_id="$a"; }
  step "$creator" "creates $name" create-invite
  xcrun simctl io "$creator_id" screenshot "$run_dir/invite-$name.png" >/dev/null 2>&1
  link="$(swift scripts/read-qr.swift "$run_dir/invite-$name.png")" || true
  current="reading the invite for $name from $creator's QR code"
  [[ "$link" == hivee://invite\?link=* ]] || { echo "The QR code on $creator isn't a Hivee invite: $link"; exit 1; }
  xcrun simctl openurl "$joiner_id" "$link"
  step "$joiner" "joins $name" accept-invite
  step "$creator" "sees $name connect" wait-connected
  step "$creator" "names it $name" rename NAME="$name"
  step "$joiner" "names it $name" rename NAME="$name"
}

# notify <name> <message>: pushes A a notification for room <name>, as the extension would show
# it. The room's id comes from A's saved rooms.
notify() {
  local name="$1" message="$2" container id
  current="pushing A a notification for $name"
  container="$(xcrun simctl get_app_container "$a" "$bundle" group.com.midnightcat.hivee)"
  id="$(python3 -c 'import json,sys
rooms = json.load(open(sys.argv[1]))
print(next(r["room"]["id"] for r in rooms if r["room"]["name"] == sys.argv[2]))' "$container/Hivee/rooms.json" "$name")"
  python3 -c 'import json,sys
print(json.dumps({"aps": {"alert": {"title": sys.argv[1], "body": sys.argv[2]}, "sound": "default",
  "thread-id": sys.argv[3]}, "roomID": sys.argv[3]}))' "$name" "$message" "$id" > "$run_dir/push.json"
  xcrun simctl push "$a" "$bundle" "$run_dir/push.json" >/dev/null
}

a="$(simulator A)"
b="$(simulator B)"
echo "==> Simulators: A $a, B $b"
# Erasing resets what a reinstall keeps, such as the answer to the notification prompt and
# whether iOS asks before opening an invite link in Hivee.
current="erasing the simulators"
for id in "$a" "$b"; do
  xcrun simctl shutdown "$id" 2>/dev/null || true
  xcrun simctl erase "$id"
  xcrun simctl boot "$id"
  xcrun simctl bootstatus "$id" -b >/dev/null
done

current="building the Debug app"
echo "==> Building the Debug app"
derived_data=.build/ui-tests
xcodebuild -project Hivee.xcodeproj -scheme Hivee -configuration Debug -destination "platform=iOS Simulator,id=$a" \
  -derivedDataPath "$derived_data" ARCHS=arm64 -quiet build

current="installing the app"
for id in "$a" "$b"; do
  xcrun simctl install "$id" "$derived_data/Build/Products/Debug-iphonesimulator/Hivee.app"
done

tag="$(date +%H%M%S)"
step A "first launch, allowing notifications" launch PERMISSION=allow
step B "first launch, declining notifications" launch PERMISSION=deny
step A "makes Hivee's banners stay until tapped" persistent-banners

# Two rooms, one made on each side, with a message each way.
connect A B "Room 1"
step A "says hello in Room 1" send MESSAGE="Hello from A $tag"
step B "receives it" expect MESSAGE="Hello from A $tag"
step B "replies" send MESSAGE="Reply from B $tag"
step A "receives the reply" expect MESSAGE="Reply from B $tag"
step A "goes Home" go-home
step B "goes Home" go-home

connect B A "Room 2"
step B "writes in Room 2" send MESSAGE="Room 2 from B $tag"
step A "receives it" expect MESSAGE="Room 2 from B $tag"
step A "goes Home" go-home
step B "goes Home" go-home

# Cold: A isn't running while B writes in both rooms; starting A catches up.
current="stopping A"
xcrun simctl terminate "$a" "$bundle" 2>/dev/null || true
step B "opens Room 1" open-room NAME="Room 1"
step B "writes while A is closed" send MESSAGE="Cold 1 $tag"
step B "goes Home" go-home
step B "opens Room 2" open-room NAME="Room 2"
step B "writes while A is closed" send MESSAGE="Cold 2 $tag"
step B "goes Home" go-home
step A "starts again" relaunch
step A "shows 1 unread in Room 1" expect-unread NAME="Room 1" COUNT=1
step A "shows 1 unread in Room 2" expect-unread NAME="Room 2" COUNT=1
step A "opens Room 1" open-room NAME="Room 1"
step A "sees the message" expect MESSAGE="Cold 1 $tag"
step A "sees New above it" expect-new
step A "goes Home" go-home
step A "has read Room 1" expect-read NAME="Room 1"

# Warm: A is in the background while B writes; coming back catches up without a restart.
step A "goes to the background" background
step B "opens Room 2" open-room NAME="Room 2"
step B "writes while A is away" send MESSAGE="Warm 2 $tag"
step B "goes Home" go-home
step A "comes back" foreground
step A "shows 2 unread in Room 2" expect-unread NAME="Room 2" COUNT=2
step A "opens Room 2" open-room NAME="Room 2"
step A "sees the message" expect MESSAGE="Warm 2 $tag"
step A "goes Home" go-home

# Notification opens: tapping a notification opens its room, from the background and from closed.
step A "goes to the background" background
step B "opens Room 2" open-room NAME="Room 2"
step B "writes while A is away" send MESSAGE="Push 2 $tag"
step B "goes Home" go-home
notify "Room 2" "Push 2 $tag"
step A "opens Room 2 from its notification" tap-notification NAME="Room 2"
step A "sees the message" expect MESSAGE="Push 2 $tag"
step A "goes Home" go-home
current="stopping A"
xcrun simctl terminate "$a" "$bundle" 2>/dev/null || true
step B "opens Room 1" open-room NAME="Room 1"
step B "writes while A is closed" send MESSAGE="Push 1 $tag"
step B "goes Home" go-home
notify "Room 1" "Push 1 $tag"
step A "starts in Room 1 from its notification" tap-notification NAME="Room 1"
step A "sees the message" expect MESSAGE="Push 1 $tag"
step A "goes Home" go-home

# A deletes Room 1; B sees the other person leave and deletes its side too.
step A "opens Room 1" open-room NAME="Room 1"
step A "deletes Room 1" delete-room
step B "opens Room 1" open-room NAME="Room 1"
step B "sees A left" expect-left
step B "deletes its Room 1" delete-room

# A restart on both must bring back exactly what is left.
step A "restarts" relaunch
step B "restarts" relaunch
step A "still has Room 2" expect-on-home NAME="Room 2"
step A "no longer has Room 1" expect-not-on-home NAME="Room 1"
step B "still has Room 2" expect-on-home NAME="Room 2"
step B "no longer has Room 1" expect-not-on-home NAME="Room 1"
step A "opens Room 2" open-room NAME="Room 2"
step A "still has its history" expect MESSAGE="Warm 2 $tag"
step B "opens Room 2" open-room NAME="Room 2"
step B "still has its history" expect MESSAGE="Warm 2 $tag"
current="done"
