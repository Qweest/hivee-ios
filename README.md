# Hivee iOS

Standalone Hivee app on the unchanged SimpleX engine. First launch creates a random nickname; subsequent launches reuse the engine profile. Home shows saved room bubbles; Add saves a local room bubble. Tapping a room zooms into its chat room, which shows the room's background and name and can delete the room. There is no messaging yet.

## Organization

The [product specification](docs/product/index.md) describes startup/recovery, saved data/privacy, shared appearance/accessibility and Home in product terms: appearance, interactions, animations, expected behavior, background work, and configuration differences.

`Hivee/Application` owns startup and navigation; `RoomNavigation` composes Home and the chat room for both the app and `DemoHomePreview`; its path holds copies of open rooms, so deletion removes and saves the room's data on confirm while the screen keeps its content through the zoom back, and the bubble vanishes afterwards (`RoomBubbleStore.removeRoom` for data, `vanishRoom` for the visual). `Features/Home` contains Models, Layout, Components, Scrolling and Support. `Features/ChatRoom` contains the room screen, its background, and the pure emoji scatter. The shared room avatar is under `Shared/Components`. `Engine/Services/RoomService` owns the saved room list and tracks first engine readiness for the startup cover; adding rooms never waits for the engine. The UI consumes app-owned presentation types.

## Development

Open `hivee-ios.xcodeproj`, select the hivee-ios scheme and an ARM64 iOS simulator. Minimum iOS version is 18.0; other supported platforms remain as in the template; the UIKit UI is iOS-only, with a placeholder on other platforms.

Command-line simulator builds must target a specific simulator or pass `ARCHS=arm64`; the engine has no x86_64 slice, so a generic simulator destination fails to link.

Run isolated tests: `swift test --scratch-path /tmp/hivee-ui-tests`.

Development rules (optimistic updates, previews for every screen and component, native components first, documentation in the same change) are in [AGENTS.md](AGENTS.md).

Previews cover empty/seven/dark forty/accessibility 500-room Home; Add and room bubbles in light, dark, edge-shrunk, pinned and large-text states; room avatars with emoji and photo; the startup cover; the chat room in light, dark, and long-name/large-text states; and the room background in light, dark and landscape. Home previews open rooms with the real navigation, so the zoom transition and deletion can be tried in the canvas. Tune geometry in BubbleMetrics and appearance/springs in BubbleAppearance. Room insertion, removal and culling use HoneycombLayout; deletion pulls one inward chain into the gap. The room background scatter is tuned in EmojiScatter. No reference-checkout paths or external dependencies are required.

Build/test evidence does not prove visual correctness. Check panning, sticky Add and room insertion on iOS; device haptics require a physical device.

## Validation

2026-11-12 (chat room): isolated tests (including room removal and emoji scatter) passed, and warning-free ARM64 simulator Debug and Release builds succeeded. On an iPhone 17 simulator (iOS 26.5): tapping a room zoomed into the chat room; the header showed the glass back button, glass name pill and options button over the blurred emoji background; the menu showed Delete Room, the alert confirmed it, Delete returned to Home and removed the bubble, and the deletion survived a relaunch; the back button zoomed back to Home. A follow-up check in dark appearance showed the sparser background and, in a recorded deletion, the bubble shrinking in place before its neighbors slid into the gap. Not verified: iOS 18 material fallback, Reduce Motion, VoiceOver, the edge-swipe back gesture, rotation, and physical devices.

2026-11-12 (Home only): the isolated tests passed, and warning-free ARM64 simulator Debug and Release builds succeeded after the engine retry, room creation that does not wait for the engine, background saving, and backup exclusion changes. The app was not run on a simulator or device, and previews were not checked in the canvas, so the retry path, haptics, new previews and backup exclusion remain unverified on a device.

2026-10-11 (before the chat room and messaging were removed): Real messaging integration passed 32 isolated tests and warning-free ARM64 simulator Debug/Release builds and an unsigned ARM64 device build. Two booted simulators (iOS 26.4 and iOS 18.6) created/reused profiles, generated and accepted a real invitation through public relays, exchanged text in both directions, and restored rooms/history after process relaunch. The short invitation cold-launched Hivee into a new connected room; reopening it preserved metadata without duplicate rooms. A message sent from the visible composer appeared in history; the composer cleared its draft. Haskell source and the reference checkout were unchanged. Physical-device signing, haptics, offline/error visual paths, notification delivery, and broader background recovery remain unverified. No original SimpleX Swift framework is linked.

Source provenance and retained license are documented in NOTICE.md and LICENSE.

## Messaging engine foundation

Run `./scripts/setup-engine.sh` on an Apple Silicon Mac before building. It installs the checksum-pinned 7.1.0.9 engine (source ffcc2258cc28755ac6e2f5eeea588e6fc9139680) from build 2215204. Device and ARM64 simulator libraries live in ignored `Libraries/`; `setup-manifest.json` records provenance/checksums. No reference checkout is needed. The script supports `--archive` for a verified offline ZIP and backs up replaced libraries. Haskell changes require a matching rebuilt archive.

`Engine/Bridge` owns C bindings and response decoding. `Engine/Runtime` owns encrypted app-private storage, a Keychain key, one controller, and one serial off-main FFI worker. `EngineRuntime` starts/suspends/reactivates with the app lifecycle and publishes typed events for future services; screens never poll the C queue. Previews use isolated demo data and bypass initialization.

Startup initializes encrypted storage, queries the active profile, creates a random nickname only if absent, and starts the engine. Cold startup uses a plain cover until the engine first becomes ready; a startup failure keeps the cover visible without error text. Foreground activation leaves the current UI visible.

Room metadata lives in protected `Application Support/Hivee/rooms.json`; records decode individually, dropping invalid or duplicate ones. An unreadable file is copied aside and never overwritten. Snapshots are encoded on the main actor and written on a serial background queue, in order. The `Application Support/Hivee` folder is excluded from backups (set at launch and on every save, because atomic writes replace the file), matching the engine storage so a restore never returns rooms without their profile. Write failures keep in-memory rooms and retry on the next save or foreground activation. Profile storage remains in the encrypted engine database. `Config/Info.plist` still registers the `hivee://` URL scheme, but the app does not handle any links.

Debug launch argument `--engine-probe` checks idempotent profile startup and database suspend/reopen. Never print database keys.

App Intents metadata extraction is disabled (`LM_SKIP_METADATA_EXTRACTION=YES`) because Hivee currently defines no Siri/Shortcuts intents. Remove this setting when introducing App Intents.

## App Store encryption declaration

`Config/Info.plist` declares `ITSAppUsesNonExemptEncryption = NO` for the current standard-encryption distribution with France excluded. This means exempt from Apple’s documentation-upload requirement, not absence of encryption. Apple’s [documentation table](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption) requires a French declaration for standard non-Apple algorithms only when distributing in France; its [submission guidance](https://developer.apple.com/help/app-store-connect/manage-app-information/determine-and-upload-app-encryption-documentation) instructs apps not requiring documentation to declare the exemption in Info.plist. Reassess before enabling France or changing engine cryptography. This setting does not configure country availability or establish a government export classification; separate reporting obligations may apply.
