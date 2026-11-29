# Hivee

A private messenger for iPhone and iPad, without accounts or phone numbers.

Hivee is a native iOS app on the [SimpleX](https://simplex.chat) messaging engine. People connect by sharing a one-time invite link, and each conversation is a separate one-to-one room. The engine is used unchanged except for the notification server it points at.

Hivee is in pre-release testing on TestFlight.

## Features

- One-to-one rooms, joined through a one-time invite link or QR code
- Text, photos, videos, files and voice messages
- Push notifications that show the room and the message
- Room names, emojis and colors kept only on the device
- Native iOS 27 design, with support for Dynamic Type, dark mode, Reduce Motion and VoiceOver

The [product specs](docs/product/index.md) describe every screen in detail, including current limits.

## Privacy

- Messages are end-to-end encrypted by SimpleX, which has no user identifiers, so the relay servers that carry messages can't tell who is talking to whom.
- Hivee has no servers or accounts of its own, apart from a notification server that wakes the app for new messages.
- Room names, emojis and colors stay on the device. Joining a room shares only a random nickname with the other person.

[Saved data and privacy](docs/product/saved-data-and-privacy.md) covers what is stored where, and what happens when saving fails.

## Requirements

- An Apple Silicon Mac. The engine libraries have no Intel simulator slice.
- Xcode 27 with the iOS 27 SDK.
- An iPhone or iPad on iOS 27 or later, or a simulator.

## Getting started

1. Install the engine libraries:

   ```bash
   ./scripts/setup-engine.sh
   ```

   The script downloads the pinned SimpleX engine (about 70 MB), checks its checksum, points it at Hivee's notification server and installs it in the ignored `Libraries/` folder. Libraries it replaces are backed up first. To install from a copy you already have, pass `--archive <zip>`.

2. Open `Hivee.xcodeproj`, choose the **Hivee** scheme and a simulator or device, and run.

Command-line builds for the simulator must target ARM64:

```bash
xcodebuild -project Hivee.xcodeproj -scheme Hivee -configuration Debug -destination 'generic/platform=iOS Simulator' ARCHS=arm64 build
```

## Testing

Logic that doesn't need the app or the engine is tested with Swift Package Manager: Home's honeycomb layout, the emoji catalog, the conversation model, and the engine's message formats.

```bash
swift test --scratch-path /tmp/hivee-ui-tests
```

Every screen and component has Debug-only SwiftUI previews for its states, in dark mode and at large text sizes, using demo data instead of the engine. The demo data lives in `Hivee/Application/DemoHomePreview.swift`. Home's previews use the real navigation with a pretend partner who joins a few seconds after an invite appears, so the whole flow can be tried in the canvas.

### UI tests

[Maestro](https://maestro.dev) flows in `.maestro/` drive the app on a simulator the way a person would: creating a room, chatting, a failed send, renaming and deleting a room. They launch a Debug build with `-demo YES`, which runs the real screens on the same demo data and pretend partner as the previews, without the engine, so each run behaves the same and saves nothing. A flow stops at once if it finds saved rooms on Home, which would mean the real app had launched.

Install Maestro, boot an iPhone simulator, then build, install and run every flow:

```bash
curl -Ls "https://get.maestro.mobile.dev" | bash
```

```bash
scripts/ui-tests.sh
```

`SIMULATOR=<name or UDID>` picks another simulator, and a path runs one flow, for example `scripts/ui-tests.sh .maestro/chat.yaml`. A failing step leaves a screenshot and logs in `~/.maestro/tests`.

### Engine test

`scripts/engine-tests.sh` is the daily end-to-end story against the real engine and SimpleX's public servers. It runs on two simulators of its own, "Hivee Engine Test A" and "B", which it creates on first use, so no other simulator's data is touched. Each run erases both, so it starts as two new users, and builds up state the way real use does:

1. Both apps start with new profiles. A allows notifications, with Hivee's banners set in Settings to stay until tapped, and B declines.
2. A creates Room 1. The script reads the invite link from the QR code on A's screen, B opens it and joins, both name it "Room 1", and a message goes each way.
3. B creates Room 2 the same way, and A joins.
4. A is closed while B writes in both rooms. A starts again and shows one unread on each bubble, and opening Room 1 shows the message with "New" above it and clears its badge.
5. A goes to the background while B writes in Room 2. A comes back and shows two unread there.
6. B writes again, once while A is in the background and once while it is closed. Each time a notification for the room is pushed to A, and tapping it must open that room with the message.
7. A deletes Room 1, B sees "Left the room", and B deletes its side.
8. Both apps restart and must show Room 2 with its history, and no Room 1.

Simulators get no push token from Apple, so nothing registers with Hivee's notification server, and the notification extension never runs. The notifications in step 6 are pushed by the script with `xcrun simctl push`, shaped like the ones the extension shows, so they test opening a room from a notification, not delivery. It stops at the first failing step and takes about 25 minutes. Each run's results go to `.build/test-runs/<date-time>/`: the log, `summary.txt` (PASSED, or the step that failed), and each step's Maestro output, with screenshots of both simulators when a step fails. `KEEP=1` leaves both simulators running afterwards.

```bash
scripts/engine-tests.sh
```

Tests and previews don't cover how the app looks and feels on real devices. UI changes are checked on simulators and devices of several sizes, and haptics only on a physical device.

## Project structure

```
Hivee/
  Application/         app entry, startup cover, navigation, preview demo data
  Features/            Home and ChatRoom, each with Models, Layout, Components and Support
  Shared/              components and motion used by more than one feature
  Engine/              everything that talks to SimpleX: Bridge, Runtime, Services
NotificationService/   notification extension, sharing engine code with the app
Tests/                 Swift package tests (see Package.swift)
Config/                Info.plists and entitlements
.maestro/              UI test flows (Maestro); engine/ holds the two-simulator test
scripts/               engine setup, UI and engine test runners, emoji catalog generator
ci_scripts/            Xcode Cloud setup for releases
docs/                  product specs and reference values
Libraries/             engine libraries installed by setup-engine.sh (not in git)
```

## Documentation

The documentation describes the app rather than the code, in enough detail to rebuild Hivee on another platform.

| Document | What it covers |
| --- | --- |
| [Product specs](docs/product/index.md) | How every screen looks and behaves, in plain language |
| [Reference](docs/reference.md) | Exact values: colors, lists, layout math, timings, the engine contract and its behavior, the saved format, and iOS features with their equivalents elsewhere |
| [AGENTS.md](AGENTS.md) | Working rules for contributors, human or AI |

## Releasing

Releases are built by Xcode Cloud and uploaded to TestFlight. To release, tag a commit on `main` with the version and push the tag:

```bash
git tag v0.5
```

```bash
git push origin v0.5
```

- The tag sets the version: `v0.5` becomes 0.5. A tag in any other form, including a patch number, fails the build before anything is uploaded.
- Xcode Cloud sets the build number.
- Pushes without a tag don't start a build.
- `ci_scripts/ci_post_clone.sh` installs the engine libraries and applies the version after Xcode Cloud clones the repository.

## License

Hivee is licensed under the [GNU Affero General Public License v3](LICENSE). Parts of it are adapted from SimpleX Chat, which uses the same license. [NOTICE.md](NOTICE.md) records where that code came from.
