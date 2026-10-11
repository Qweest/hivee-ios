# Hivee iOS

Standalone Hivee UI prototype. Launches directly into an empty honeycomb; Add creates session-only rooms. The first room contains deterministic sample messages; later rooms start empty. Sending is an explicitly injected local demo operation. All data resets when the process relaunches. The app now initializes an independent messaging engine database, but demo UI remains disconnected: no profile creation, real invitation, or notification integration yet.

## Organization

`hivee-ios/Application` owns startup and navigation. `Features/Home` contains Models, Layout, Components, Scrolling and Support. `Features/Chat` owns conversation models, screens and components. Shared avatar and demo dependencies are under `Shared/Components` and `Shared/Support`. Invitation states are preview-only and use presentation types without engine identities.

## Development

Open `hivee-ios.xcodeproj`, select the hivee-ios scheme and an ARM64 iOS simulator. Minimum iOS version is 18.0; other supported platforms remain as in the template; the UIKit UI is iOS-only, with a placeholder on other platforms.

Run isolated tests: `swift test --scratch-path /tmp/hivee-ui-tests`.

Previews cover empty/seven/dark forty/accessibility 500-room Home, light/dark/empty/accessibility Chat and invitation states. Tune geometry in BubbleMetrics, appearance/springs in BubbleAppearance, and message flight in MessageSendAnimation. Room insertion and culling use HoneycombLayout. No reference-checkout paths or external dependencies are required.

Build/test evidence does not prove visual correctness. Check panning, sticky Add, native zoom/back, keyboard/composer, and send flight on iOS; device haptics require a physical device.

## Validation

2026-10-11: UI transfer passed 18 isolated tests. Minimum iOS target was subsequently lowered to 18.0. Engine foundation passed 24 total tests; simulator-signed ARM64 Debug, simulator Release, and unsigned ARM64 device builds passed. On iPhone 17 Pro / iOS 26.4, Home remained visible and the engine probe passed fresh initialization, repeated startup, database suspend/reopen, and process relaunch. No profile was created. Network messaging/event reception with a profile, real scene-background recovery, physical-device execution, and device signing remain unverified. No SimpleX Swift framework is linked; Haskell archives are linked directly.

Source provenance and retained license are documented in NOTICE.md and LICENSE.

## Messaging engine foundation

Run `./scripts/setup-engine.sh` on an Apple Silicon Mac before building. It installs the checksum-pinned 7.1.0.9 engine (source ffcc2258cc28755ac6e2f5eeea588e6fc9139680) from build 2215204. Device and ARM64 simulator libraries live in ignored `Libraries/`; `setup-manifest.json` records provenance/checksums. No reference checkout is needed. The script supports `--archive` for a verified offline ZIP and backs up replaced libraries. Haskell changes require a matching rebuilt archive.

`Engine/Bridge` owns C bindings and response decoding. `Engine/Runtime` owns encrypted app-private storage, a Keychain key, one controller, and one serial off-main FFI worker. `EngineRuntime` starts/suspends/reactivates with the app lifecycle and publishes typed events for future services. Screens still use their isolated demo dependency. Previews bypass initialization.

Successful startup with no profile is `initialized(nil)`. The engine cannot start its messaging loop until a profile exists; this step deliberately creates none. Future profile creation must activate the runtime afterward. Background notification extensions and delivery remain deferred. Runtime errors are published as failed state and logged without payloads or keys; retryStartup is available for future startup UI.

For a Debug runtime proof, launch with `--engine-probe`. The log marker `HIVEE_ENGINE_PROBE_OK` confirms idempotent initialization, active-profile query, and store suspension/reopening without creating a profile. This is not a delivery test.

App Intents metadata extraction is disabled (`LM_SKIP_METADATA_EXTRACTION=YES`) because Hivee currently defines no Siri/Shortcuts intents. Remove this setting when introducing App Intents.
