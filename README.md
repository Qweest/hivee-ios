# Hivee iOS

Standalone Hivee messaging client using the unchanged SimpleX engine and its preset public relays. First launch creates a random nickname; subsequent launches reuse the engine profile. Home restores saved room bubbles. Add saves a local room bubble; its first opening creates a real one-time invitation. Opening the room shows preparation, QR/share, joining, then the composer once connected. Text sends/receives through the engine; engine history and Hivee room appearance survive relaunch. Drafts remain session-only. Demo conversations are isolated to previews.

## Organization

The [product specification](docs/product/index.md) describes startup/recovery, saved data/privacy, shared appearance/accessibility, Home, chat room states, messages/history, and the composer in product terms: appearance, interactions, animations, expected behavior, background work, and configuration differences.

`Hivee/Application` owns startup and navigation. `Features/Home` contains Models, Layout, Components, Scrolling and Support. `Features/Chat` owns conversation models, screens and components. Shared avatar and demo dependencies are under `Shared/Components` and `Shared/Support`. `Engine/Services/MessagingService` owns room/connection mapping, validated incoming links, real sender injection and history loading. The UI consumes app-owned presentation types.

## Development

Open `hivee-ios.xcodeproj`, select the hivee-ios scheme and an ARM64 iOS simulator. Minimum iOS version is 18.0; other supported platforms remain as in the template; the UIKit UI is iOS-only, with a placeholder on other platforms.

Command-line simulator builds must target a specific simulator or pass `ARCHS=arm64`; the engine has no x86_64 slice, so a generic simulator destination fails to link.

Run isolated tests: `swift test --scratch-path /tmp/hivee-ui-tests`.

Previews cover empty/seven/dark forty/accessibility 500-room Home, light/dark/empty/accessibility Chat and invitation states. Tune geometry in BubbleMetrics, appearance/springs in BubbleAppearance, and message flight in MessageSendAnimation. Room insertion and culling use HoneycombLayout. No reference-checkout paths or external dependencies are required.

Build/test evidence does not prove visual correctness. Check panning, sticky Add, native zoom/back, keyboard/composer, and send flight on iOS; device haptics require a physical device.

## Validation

2026-10-11: Real messaging integration passed 32 isolated tests and warning-free ARM64 simulator Debug/Release builds and an unsigned ARM64 device build. Two booted simulators (iOS 26.4 and iOS 18.6) created/reused profiles, generated and accepted a real invitation through public relays, exchanged text in both directions, and restored rooms/history after process relaunch. The short invitation cold-launched Hivee into a new connected room; reopening it preserved metadata without duplicate rooms. A message sent from the visible composer appeared in history; the composer cleared its draft. Haskell source and the reference checkout were unchanged. Physical-device signing, haptics, offline/error visual paths, notification delivery, and broader background recovery remain unverified. No original SimpleX Swift framework is linked.

Source provenance and retained license are documented in NOTICE.md and LICENSE.

## Messaging engine foundation

Run `./scripts/setup-engine.sh` on an Apple Silicon Mac before building. It installs the checksum-pinned 7.1.0.9 engine (source ffcc2258cc28755ac6e2f5eeea588e6fc9139680) from build 2215204. Device and ARM64 simulator libraries live in ignored `Libraries/`; `setup-manifest.json` records provenance/checksums. No reference checkout is needed. The script supports `--archive` for a verified offline ZIP and backs up replaced libraries. Haskell changes require a matching rebuilt archive.

`Engine/Bridge` owns C bindings and response decoding. `Engine/Runtime` owns encrypted app-private storage, a Keychain key, one controller, and one serial off-main FFI worker. `EngineRuntime` starts/suspends/reactivates with the app lifecycle and publishes typed events for future services. One receiver distributes events to MessagingService; screens never poll the C queue. Previews use isolated demo data and bypass initialization.

Startup initializes encrypted storage, queries the active profile, creates a random nickname only if absent, and starts messaging. Cold startup uses a plain cover until the engine first becomes ready; a startup failure keeps the cover visible without error text. Foreground activation leaves the current UI visible. Invitation creation failures keep a centered glass-wrapped spinner with no retry action; joining uses the same spinner and shows a generic OK-only alert on failure. QR preparation uses a cached blurred QR placeholder that becomes sharp when the real image is ready. Failed sends preserve drafts and retain their existing alert. Room appearance records decode individually, dropping invalid or duplicate records; engine contacts restore missing rooms with fresh local appearance. Unreadable metadata resets the local appearance archive, without deleting engine contacts or messages. Write failures keep in-memory rooms and retry on the next save or foreground activation. History failures keep existing messages, show no alert, and allow another fetch when the chat is reopened. Invalid invitations use the same generic joining alert. Suspension stops reception before closing storage; foreground activation reconciles contacts and reloads open conversation history.

Room metadata lives in protected `Application Support/Hivee/rooms.json`. Message/profile storage remains in the encrypted engine database. Messages carry engine item time and local storage/receive time, ordered by item time and ID. History currently loads the newest 1,000 items; older-history pagination is deferred. Room name/emoji/photo/color remain local and are not exchanged with the partner.

Invitations share as `hivee://invite?link=<Base64-encoded engine short invitation>`, without an embedded readable HTTPS URL. The engine resolves the short invitation into its full connection details before joining. Short links avoid iOS truncating long launch URLs; full links are retained in the saved connection mapping. Hivee must already be installed; there is no browser landing page or universal-link domain yet. Cold-start links queue until the runtime is ready. Repeated invitations reuse their mapped room. Only one-time direct-chat invitation links are accepted in this milestone, not contact addresses or group links.

Background push notifications, day separators, timestamp-reveal gestures, shared appearance, attachments and read/delivery UI remain deferred.

Debug launch arguments support opt-in smoke tests: `--engine-probe` checks idempotent profile startup and database suspend/reopen; `--messaging-host` creates an invitation and writes its wrapper to protected `Documents/integration-invitation.txt`; copy that file into a second simulator’s app Documents and launch it with `--messaging-peer`. Both sides exchange known test text through the public relays and print stage-only success markers. Relaunch each with `--messaging-restore` to verify saved history. These probes use the real app service, create persistent test rooms, and are excluded from Release. Never print invitation contents or database keys.

App Intents metadata extraction is disabled (`LM_SKIP_METADATA_EXTRACTION=YES`) because Hivee currently defines no Siri/Shortcuts intents. Remove this setting when introducing App Intents.

## App Store encryption declaration

`Config/Info.plist` declares `ITSAppUsesNonExemptEncryption = NO` for the current standard-encryption distribution with France excluded. This means exempt from Apple’s documentation-upload requirement, not absence of encryption. Apple’s [documentation table](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption) requires a French declaration for standard non-Apple algorithms only when distributing in France; its [submission guidance](https://developer.apple.com/help/app-store-connect/manage-app-information/determine-and-upload-app-encryption-documentation) instructs apps not requiring documentation to declare the exemption in Info.plist. Reassess before enabling France or changing engine cryptography. This setting does not configure country availability or establish a government export classification; separate reporting obligations may apply.
