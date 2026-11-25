# Architecture

How Hivee's code is organized and why it's built the way it is. For what the app does, read the [product specs](product/index.md). For exact values (colors, names, layout math, timings, the engine contract and the saved format), see the [reference](reference.md). For setup, read the [README](../README.md).

This file describes the code as it is now. Where a decision was hard-won, it also names the alternative that failed and why.

## Overview

```
Application  ── composes ──▶  Features/Home, Features/ChatRoom  ── use ──▶  Shared
     │                                   ▲
     └── owns ──▶  Engine/Services ──────┘  (presentation types only)
                        │
                   Engine/Runtime  ──▶  Engine/Bridge  ──▶  SimpleX C library (Libraries/)
```

- **Application** handles startup, the startup cover and navigation. Hivee declares a single scene (`UIApplicationSupportsMultipleScenes` false, scene-manifest generation off): every window would share one `RoomService`, so one window's close would release moves held for a room open in another. The chat room's zoom is chosen once per visit (`zoomingRoomID`, set in `push`), because branching on Reduce Motion in the destination rebuilt the open room, losing its draft, whenever the setting changed. `push` reads Reduce Motion from `@State` mirrored by `onChange`, not from `@Environment`: it is reached through actions that equatable views keep from when they were first built, and an environment value read through such an older copy of the view can be out of date. `RoomNavigation` composes Home and the chat room for both the app and `DemoHomePreview`. Its path holds copies of open rooms, so a deleted room's screen keeps its content through the zoom back. `RoomBubbleStore.removeRoom` removes the data, and `vanishRoom` removes the bubble afterwards.
- **Features** each live in their own folder, with Models, Layout, Components and Support. Views take app-owned presentation types, never engine payloads.
- **Shared** holds `GlassActivityIndicator` and `Motion`, which more than one feature uses. `RoomAvatar` lives with Home, its only user. `EmojiCatalog` stays in Home's folder although the chat room's emoji picker reads it too: it is one generated data set, tested in Home's package target, which the chat room's package target doesn't depend on.
- **Engine** owns everything that talks to SimpleX (see below).

The Swift package (`Package.swift`) compiles the pure parts of each feature as separate targets, so `swift test` runs without the app or the engine.

## Engine

### Library

`scripts/setup-engine.sh` installs the checksum-pinned SimpleX engine 7.1.0.9 (source `ffcc2258cc28755ac6e2f5eeea588e6fc9139680`, build 2215204) into the ignored `Libraries/` folder. `setup-manifest.json` records where the libraries came from and their checksums. There is no Intel simulator slice. Changing the Haskell engine requires a matching rebuilt archive. No original SimpleX Swift framework is linked.

### Runtime

- `Engine/Bridge` owns the C bindings and decodes responses. The `*Wire` files are pure and tested in `EngineWireTests`.
- `Engine/Runtime` owns encrypted app-private storage with a Keychain key, the one controller, and `EngineWorker`, the one serial background queue where every blocking engine call runs.
- `EngineRuntime` starts, suspends and reactivates the engine with the app lifecycle, and owns the single receiver. It publishes typed events that services subscribe to. Screens never poll the C queue, and nothing starts a second controller.
- **Transfers in the background.** Suspending with `/_app suspend 0` stops an upload or download mid-file (the engine resumes it on `/_app activate`), and a suspend with a grace period lets only the chunk in flight finish before stalling. So `BackgroundTransfers` keeps the engine fully running after the app leaves the screen while `ConversationService.hasPendingTransfers` is true (sends still copying or waiting for the engine, and files the engine reports as uploading, or as accepted or downloading), under a `beginBackgroundTask`, and suspends once it turns false or the task expires. A download accepted before the sender's upload finished counts as pending though it only waits for its link; telling the two apart isn't clear from the engine's statuses, and at worst it holds the background time until iOS ends it. `EngineRuntime.suspendAndWait` returns after the store is closed, so the background task ends only then; it also covers leaving with nothing pending, where the store used to close without background time. Continued processing (`BGContinuedProcessingTask`) for longer transfers was left for later.
- Startup initializes storage, reads the active profile, creates a random nickname only if no profile exists, and starts the engine. The startup cover stays until the engine is first ready (`RoomService.hasStarted`). If startup fails, the cover stays with no error text.
- The Debug launch argument `--engine-probe` checks that profile startup is idempotent and that the database can suspend and reopen.
- Hivee logs no engine payloads or keys.

### Rooms and connections (`RoomService`, `InviteWire`, `ConnectionWire`)

Each saved room may hold a `RoomConnection`: user id, pending connection id, contact id, link, a creator flag, and a stage (`invited`, `connecting`, `ready`, `left`).

- **Creating an invite.** A creator's first open runs `/_connect <userId> incognito=off`. The reply's short link, or the full link as a fallback, is shared as `hivee://invite?link=<base64url engine link>`.
- **Joining.** `onOpenURL` adds a room at once and asks navigation to open it. In the background, `/_connect plan` resolves short links. Hivee refuses its own or already known links, and a link this device already has a room for opens that room. Then `/_connect <userId> incognito=off <full> <short>` must reply `sentConfirmation` or `sentInvitation`. Any failure removes the room and reports a join problem.
- **Reopening an invite you already have** opens the existing room and leaves it alone if it's already open. Popping and pushing the open room left a blank screen.
- **Catch-up.** Events that carry a contact are matched to rooms by connection id or contact id. `contactConnected` counts as ready. `contactConnecting`, `contactConnected`, `contactSndReady` and every engine activation trigger a catch-up through `/_get chats <userId> pcc=on`. The catch-up also runs while any room is ready, so a missed deletion still gets marked.
- **Deleting.**
  - An unused invitation uses `/_delete :<connectionId>`, confirmed by `contactConnectionDeleted`.
  - A ready room uses `/_delete @<contactId> full notify=on`, confirmed by `contactDeleted`.
  - A room that's still connecting or already left uses `notify=off`.
  - If the delete fails, the room is restored.
- **Being deleted by the other person.** The engine sends the deletion message only for a ready, active contact. The receiving engine keeps the contact, marks it `"deleted"`, and emits `contactDeletedByContact`. Hivee then saves the `left` stage. A late `contactConnected` can't undo that.
- Engine work waits up to 10 seconds for the engine to be running.
- `ChatRoomStore` publishes each room's `RoomConnectionState`, background problems (invite, join, delete) and rooms to open. Navigation closes an open room before showing its alert.
- Joining only progresses while the creator's app is in the foreground. With two simulators, the join waits until the creator's app is brought forward.
- Hivee registers only its own `hivee://` scheme. It doesn't register the SimpleX scheme or claim SimpleX's universal-link domains.

### Messages (`MessageWire`, `ConversationService`, `Conversation`)

- **Commands.**
  - Send: `/_send @<contactId> json [...]`. The stored item comes back in the `newChatItems` reply.
  - History: `/_get chat @<contactId> count=200`.
  - Delete: `/_delete item @<contactId> <ids> internal`, which deletes on this device only and is confirmed by `chatItemsDeleted`.
  - Clear: `/_clear chat @<contactId>`, which deletes every message and file on this device in one call, keeps the contact, and is confirmed by `chatCleared`. Every stored id goes into the conversation's deleting set, so reloads and live updates during the call can't bring the messages back. Afterwards the history and unread counts are re-read, because a message that arrives while the call runs may be deleted by the engine yet still be on screen. Deleting the ids one by one with `/_delete item` would need the full history, not just the 200 messages on screen.
  - Mark read: `/_read chat items @<contact> <ids>`.
- **Live updates** come from `newChatItems`, `chatItemsStatusesUpdated` and `chatItemUpdated`, matched to rooms by contact id and profile.
- **Failures.** Only `sndError` (and the deprecated `sndErrorAuth`) count as failed. The engine retries `sndWarning` itself.
- **Unread counts.** Home's counts come from `chatStats.unreadCount` in the `/_get chats` reply. Messages are marked read as they pop into view. The count drops at once, and then the counts are read again.
- **Hidden unread items.** The engine's count includes every received item still `rcvNew`, not only the text messages rooms show (decryption and skipped-message errors, deleted and non-text items). Those can never pop into view, so one would keep its room's badge at 1 for good and put "New" on an already-read message. Each one is marked read when an event brings it, before the counts are re-read so the badge never shows it, and when a room loads its history. Counting only shown messages in Hivee instead would need every room's history loaded for Home, and the engine's count has no filter.
- **Files.** A picked file is copied into the engine's files folder off the main thread (the picker's URL is only readable inside its security scope, and files can be large), into a folder of its own so it keeps its name: the engine names a sent file after the last part of its path, and numbering clashing names made the bubble widen when the stored copy's name replaced the picked one, and gave the other person the numbered name. The engine deletes a file but not its folder, so `EngineStorage.removeEmptyFileFolders` clears empty folders after deletions and at launch, sparing ones made in the last minute, which may be mid-copy. Then all picked files go in one `/_send` with one message each, and the stored items replace the on-screen ones in order. The room has no uploading state: the engine's uploading statuses map to ready, so a sent file looks sent at once like a text message, and only a failure, carried by the message, changes it. Files always go through XFTP file servers in direct chats. A download is requested with `/freceive` as soon as it is tapped, even before the sender's upload has finished: the engine accepts it and downloads when the file's description arrives. `approved_relays=on` lets it use file servers this device doesn't, since the sender picks them. Files are stored unencrypted so the system can open them later. Each local file message records its copy's path once copied, so a send the engine refuses can be retried; without it, Retry could only delete the message. Retrying a failed file copies this device's copy to a new name before deleting the failed message, because deleting a message deletes its file. Deleting a failed message the engine never stored removes the copy itself, since the engine never knew it. Local messages past the number of items the engine stored are marked failed. A stored file whose copy is missing from the files folder maps to `unavailable` when its message is read from the engine: the engine never notices a deleted copy (the item stays `rcvComplete` with its path) and `/freceive` accepts only files never asked for (`RFSNew`), so it can't come back, and auto-download, which asks only for offered files, never retries it. The “Unavailable” (gray) and “Not sent” (red, for a failed send, replacing a red wash from the bottom so the two states read apart) bands are a `band` the list passes to `MessageBubble`, which overlays it clipped to its own shape; `CornerBandLayout`, a custom `Layout`, places it from the measured padded word so it fits any bubble and any text size without measuring the bubble. A band of fixed thickness at a fixed distance let accessibility-size text spill off it. Shown file messages are no longer hidden unread items. Opening uses SwiftUI's `quickLookPreview(_:in:)` with the room's files on this device, so Quick Look can swipe between them; the service resolves each file's URL in the files folder once (looking the folder up creates the engine's folders, so it is cached, but only once found: caching a failed lookup would leave photos unsendable and files unopenable for the whole run). The UIKit `QLPreviewController` would allow zooming out of the bubble, and was left for later.
- **Camera.** The Camera button presents `CameraPicker`, a `UIViewControllerRepresentable` around `UIImagePickerController` with the camera as its source, in a full-screen cover: it is the system's only camera UI for apps (SwiftUI and `PhotosPicker` have none), and a custom AVFoundation camera would imitate a system control. What it returns goes through the same compression and sends as Gallery picks. `ChatRoomView` checks `UIImagePickerController.isSourceTypeAvailable(.camera)` and `AVCaptureDevice.authorizationStatus(for: .video)` first, so a missing camera or turned-off access shows an alert instead of an empty cover; the first-time prompt comes from the picker itself. Nothing is written to the photo library. The iOS 27 simulator shows the camera screen with a gray stand-in picture in photo mode only, and its shutter takes nothing, so capturing and sending can only be checked on a device.
- **Videos.** Video is `FileAttachment.Media.Kind.video`, so it shares the photo bubble, status control, auto-download and launch; its message adds `duration`. `ChatRoomView` loads picked movies through `PickedMovie`, a `Transferable` `FileRepresentation` that copies the library's file before it is taken away, and `VideoCompression` exports it with `AVAssetExportSession` (SimpleX's app uses 640×480; 720p looks sharper on today's screens) and takes its first frame for the preview. The export's time range is set to the source's duration: exported whole, a screen recording measured 22.5 s came out 27 s, its last frame held. The service moves the temporary export into the files folder off the main thread (a retry copies the existing copy instead) and sends with `type: video`. A downloaded video's sharp frame comes from `AVAssetImageGenerator`, falling back to ImageIO. Videos can't stream: XFTP encrypts the file as one stream with a single authentication tag at its end, which is checked before any of it is decrypted, so playback waits for the whole file. Runs of photos and runs of videos from one pick go in separate commands, in order.
- **Voice messages.** A voice message is a file with `FileAttachment.Voice` (its whole-second `duration`) rather than `Media`, since it has no preview or proportions; the wire reads `type: voice` into `EngineMessage.voiceDuration` and sends with `sendVoiceCommand`. The engine sends voice like any file, through XFTP: SMP inline transfer exists only for receiving from old clients, and the waveform isn't part of the protocol, so each side draws it from the file (`VoiceFile.waveform`, cached by URL in `VoiceWaveforms`). Recording matches SimpleX's app (AAC, 16 kHz, mono, 32 kbps, five minutes at most) so voice plays both ways. Sending moves the recording into the files folder before the message appears, as photos are written there: showing it from its temporary file first needed voice-only retry and delete paths for a rename that practically can't fail, and decoded each sent waveform twice under two URLs.
  - **Listening.** `VoiceListener` uses an `AVAudioEngine` input tap rather than `AVAudioRecorder`, which can't report loudness per stretch or leave silence out; samples go through `VoiceSink`, which converts to 16 kHz on the audio thread and feeds `VoiceCapture` under a lock. `VoiceCapture` is a pure value type, so trimming is unit-tested: it discards silence before the first sound as it goes, so memory never holds more than a second of silence before speech, and cuts trailing silence when taken. Sound is a loudness threshold, not speech detection, so ambient recordings can be sent, and iOS's voice processing is off because its noise suppression would flatten them. The five-minute cap counts what would be sent, lead-in included, not what is held: counting trailing silence let a page left open in silence fill up and stop hearing new sound. The listener is one shared object, as there is one microphone: held in the page's `@State`, a new listener with its own engine was built and thrown away every time the bar was rebuilt, on every room update. The tap block is built inside the nonisolated sink, since the module defaults to the main actor and a closure written in a main-actor method would be main-actor isolated while running on the audio thread. The throwing tap of iOS 27 has no Swift overlay; its refined `__installTap(…error: (), block:)` replaces the deprecated non-throwing one. Updates from the audio thread carry a generation that taking or dropping the recording bumps: updates already queued on the main thread from before a send otherwise brought the Send button back for a tenth of a second.
  - **Audio session.** `VoiceSession` owns the one audio session with a single setup for listening and playing, so the two never switch categories under each other. It is activated on first use and kept on until the room closes or is covered or the app goes to the background, because activating is the one slow step: it is when another app's audio is interrupted and the microphone hardware wakes. Activating ahead of time would pause the user's music before they record, and preparing the engine when the room opened (`AVAudioEngine.prepare`) activated the session implicitly, out of `VoiceSession`'s sight, so leaving the room didn't resume the music; for the same reason a never-started engine isn't reset. Session changes and the microphone's start and stop run on a serial queue (`VoiceAudioQueue`): on the main thread they blocked for a moment exactly as the voice page settled or left, and swiping stuttered. Playback starts from a block queued after the activation, so it never begins before the session is on. The engine is paused rather than stopped when the page is left, so coming back restarts it quickly. A system deactivation (iOS 27's `didBecomeInactiveNotification`, only with source `.system`, since the app's own deactivation posts it too) marks the session off, resets the engine and pauses the player, which AVAudioPlayer does silently; listening comes back on `resumptionRecommendationNotification`, which comes after a call but not after the app leaves the screen, and also whenever the page next asks, since waiting for the notification alone left the page deaf after locking the phone.
  - **Page and bubbles.** The footer starts listening once more than half of the voice page is in view, from the scroll geometry; predicting the landing page from the release velocity started it on slow peeks that paging snapped back from, which turned the session on and paused the user's music. The page starts listening from `isShowing` and the scene phase, and again on appearing, since a full-screen cover (Quick Look) makes it disappear and turn everything off. When the other person leaves, the room puts the bar back on the composer, since the bar only sinks out of sight and the page would have kept listening. Files and voice messages share `FileStatusIcon`, which changes its own symbol (an SF Symbols replace between symbols, a fade to and from the spinner); photos and videos keep `MediaStatusButton`. The waveform is one `Canvas` (`VoiceBars`) sized by the space it gets, so the bubble fits at the largest text sizes, and its levels load in the bubble's `.task`: read from the getter, each row measured off screen started a decode, and every finished read re-rendered all voice bubbles through the shared observable cache. `VoicePlayer` is a shared object because bubbles live in hosting controllers inside the collection, which don't inherit the room's environment; bubbles that aren't playing read only which message plays, not its progress.
- **Photos.** `ChatRoomView` loads picked `PhotosPickerItem`s as data and `PhotoCompression` (ImageIO, off the main thread) makes the JPEG and the inline preview; the engine's own `chat_resize_image*` functions, which SimpleX's app uses, aren't exported by the pinned library. The service writes each photo into its own folder synchronously (it is already small), so the message shows sharp at once, and sends them in one `/_send` with `type: image` and the preview as a data URI. Received image items become `EngineMedia` with the decoded preview; the service reads the preview's proportions from its header (`CGImageSourceCopyPropertiesAtIndex`, honouring orientation) so the bubble has its final size before anything downloads. Media is modelled by kind (`FileAttachment.Media.Kind`), each with its own auto-download limit, so video can join with its own; after every load and live update the service asks for any offered media under its kind's limit, each file id only once per run, since a refused request puts the file back to offered and asking again on every event would loop. `PhotoCache` keys decoded photos by engine file id and path, because the engine reuses a deleted received file's name, and a path-only key showed the deleted photo. `MediaContent` insets the photo inside the bubble with corners concentric to the bubble's (`MessageBubble.cornerRadius` less the rim), so the bubble draws its tail and rim itself; filling the whole bubble under the tail made the photo read as pasted on the background. Photos launch with `LaunchSource.Contents.fill`, clipped but not faded. `MediaStatusButton` is one glass circle whose contents swap between the arrow and a spinner; swapping between the download button and a separate `GlassActivityIndicator` cross-faded two glass circles over each other.
- **`Conversation`** is a pure model, tested in `ChatRoomTests`.
  - A message written here gets a local id and keeps it once the engine stores it.
  - Reloading history keeps message identities and anything newer than what was loaded.
  - Removals can be undone.
- **`ConversationService`** loads a room when it becomes ready or left, and reloads open rooms on every activation. It sends, retries and deletes optimistically, and reverts a delete the engine refuses.
- **`MessageActions`** is how the room screen reaches the service, or `DemoHomePreview` in previews. The demo partner replies to every message and fails any message containing "fail", which is handy for seeing failure states.

## Saved data

- Room appearance, connection stages and each room's honeycomb cell live in protected `Application Support/Hivee/rooms.json`. The engine's encrypted database holds the profile and messages.
- Records are decoded one by one, and invalid or duplicate ones are dropped. An unreadable file is copied aside and never overwritten.
- Saves are coalesced to one per turn of the main thread, so a new room's place and its record, or a deletion and the moves it releases, are written once; going to the background writes a queued save at once. Snapshots are encoded on the main actor and written in order on a serial background queue. A failed write keeps the rooms in memory and retries on the next save or foreground activation.
- Edits update the UI at once, but the disk write waits 600 ms (`editSaveDelay`), so typing a name doesn't write once per letter. `saveNow()` flushes a waiting write when the app goes to the background.
- The `Application Support/Hivee` folder is excluded from backups like the engine storage, so a restore never brings back rooms without their profile. The exclusion is set at launch and on every save, because atomic writes replace the file.
- Hivee is pre-release, so saved-data changes need no migration.

## Home

### Layout

- `HoneycombLayout` handles placement, insertion, removal (one inward chain is pulled into the gap) and culling.
- **Moving to the center.** `HoneycombLayout.movingToCenter` is `removing` followed by the private `inserting(_:toward:orInto:keeping:)`, under one `revision`, so only two chains move and the result is saved like any other layout change. The insertion leans toward the room's old direction, may end in the cell the removal emptied, and routes around the room placed just before (`movedRoomID ?? insertedRoomID`) through another ring-1 cell within 60°. `turnOffset` then makes the next `inserting` turn the golden angle on from the landing cell. The move sets `movedRoomIDs`, which `visible` keeps drawn and the field raises above its neighbors, and clears `insertedRoomID` if it was that room, so the bubble travels instead of growing from Add again and Home doesn't pan. `movingToCenter(_ ids:)` applies a batch in order and keeps every mover in `movedRoomIDs`; keeping only the last let earlier movers blink out when they were culled on one side of the change. `RoomBubbleStore.bringToCenter` defers its apply to the end of the main-actor turn, so one engine event's rooms move as one batch (`ConversationService.receive` calls it once per room). `ConversationService` calls `RoomBubbleStore.bringToCenter` for every `newChatItems` event of a room and at each local send. `RoomNavigation` sets `holdsMoves` on push and clears it when the room screen disappears with an empty path, so the zoom back lands on the bubble's old spot before it moves. Bumping on rising unread counts was left out: the first read after launch would move every room with unread messages, in no particular order.
  - Breaking the move's tie with the golden angle sent about a third of moves across the field under Add.
  - Reusing the move's angle (seeded from the `revision` that `removing` had already advanced) let the next new room push the moved room back out about a quarter of the time.
  - Leaning toward the room among the nearest open cells alone still crossed in a tenth of moves once deletions left gaps.
  - Skipping to another target instead of routing around left half of same-side pairs one ring out.
  - Applying held moves when the app goes to the background was rejected: coming back to the still-open room and leaving it would zoom onto the bubble's new spot.
- **Saved cells.** `RoomService.save()` copies `RoomBubbleStore.cellsForSaving` into every record before writing: the layout with shrinking bubbles removed and queued moves applied, so moves held while a room is open survive the app ending before Home is seen. `RoomBubbleStore.onLayoutChange` triggers a save whenever `revision` moves, and when a held move changes the queue, which covers the chain that closes a deleted room's gap after its bubble vanishes. At launch `HoneycombLayout(rooms:savedCells:)` restores them. Rebuilding from creation dates at each launch didn't match the field the session's inserts and removals had built, so rooms jumped around after a relaunch. A restored layout's `revision` starts at the room count and its `turnOffset` at zero, so the side the next room goes to can differ from the previous session; only the cells are kept. It's pure and tested in `HomeGeometryTests`. Geometry is tuned in `BubbleMetrics`, and look and springs in `BubbleAppearance`.
- Edits to a room don't move `revision`. They advance a separate `detailsVersion`, and `BubbleScrollController` refreshes on either one. Moving `revision` on edits sprang every bubble, could shrink the camera bounds, and changed the next insertion angle, which is seeded from `revision` (plus `turnOffset` after a move). Tests guard both.

### Scrolling (`BubbleScrollView`)

- **Safe area.** The usable area comes from the window's safe area (`viewSafeAreaInsetsDidChange`), not SwiftUI's. SwiftUI's also counts the empty navigation bar, about 54 pt at the top. Pinned Add sits the same distance inside the safe area at every edge.
- **`safeAreaRegions = []`** on the field's hosting controller. Without it, the host applies its own safe area and draws every bubble offset from where the scroll math puts it. `MessageCollection`'s hosts do the same.
- **Viewport publishing.** `scrollViewDidScroll` publishes immediately. Deferring it drew pinned Add one frame behind the field, and Add shook. The deferred, coalesced path stays only for calls made during a SwiftUI update (`isUpdating`) and from layout.
- **Culling margin.** `BubbleMetrics.renderMargin` is 200: the most a single change pushes a neighbor is √3 cells (a move next to Add), which needs 194.5 at the worst camera position. `RenderMarginTests` sweeps cameras for every add, delete and move in a 100-room field on four screens, and fails at 190. Batches can't be covered by a margin (three moves need over 310), which is why every mover is kept instead. 292 rendered 18–29% more bubbles at 500 rooms for no single-change benefit.
- **Resize with a room open.** `updateGeometry` centers the open room's cell (`transitionRoomID`, clamped) instead of the old world center, so a rotation, fold or window resize while a room is open leaves its bubble on screen for the zoom back. `RoomNavigation` clears `transitionRoomID` in `screenGone` once the path is empty.
- **Focus requests.** `focusRoomID` glides the camera to a room once per request; `RoomNavigation` sets it for a link's room before opening it, so an existing room's bubble is on screen when it zooms.
- **Rooms rotor.** A `UIAccessibilityCustomRotor` on the controller's view, since edge bubbles are hidden from VoiceOver. Each step centers the room without animation, publishes the viewport at once, forces the host's layout, then finds the bubble's accessibility node by its `room-<id>` identifier. SwiftUI's nodes answer `accessibilityIdentifier` without declaring `UIAccessibilityIdentification`, so the lookup reads it by key; a protocol cast finds nothing. A SwiftUI `accessibilityRotor` can't target elements in the nested `UIHostingController`.
- **Camera clamp.** When the layout changes without a resize, for example after a deletion, the offset first stays on the same world point and then moves with `setContentOffset(_:animated: true)`. A drag interrupts it natively. A `CADisplayLink` stepping a spring looked slightly nicer but took about 50 more lines. The first layout, rotation, resizes and Reduce Motion stay instant.
- **Performance.** `RoomBubble` and `EmergingRoomBubble` are `Equatable` on what they show and used with `.equatable()`, so their bodies only run for bubbles coming into view.
  - Their actions are left out of equality, and so is the new room's travel offset, which is read only for its first frame; it changes with every scroll frame while that room is the newest, and comparing it rebuilt the bubble each time.
  - Edge scale, fade, hit testing and position are applied outside the equatable wrapper, from one `BubbleMetrics.presentation` per bubble that works out the distance from the middle once.
  - The controller rebuilds the field's content only when `BubbleScrollView.ContentKey` changes (layout and details versions, open room, shrinking rooms, unread counts, intro, Reduce Motion, editing). Scrolling and resizing only publish the viewport; reassigning the content on every resize drew each frame of a live window resize twice.
  - `HomeView` is `Equatable` on what it shows and used with `.equatable()` in `RoomNavigation`, so the chat store's frequent changes skip Home unless unread counts or the open room change; its own store still updates it.
  - Home's own math profiled under 0.5%, so it isn't the bottleneck. The rest is SwiftUI moving about 90 bubbles; going further would mean drawing the field in Core Animation.
- **Editing.** `HomeView` owns `isEditing`; it reaches the bubbles through `ContentKey`, so the field is rebuilt once when editing starts or ends, not per frame. A `UILongPressGestureRecognizer` on the scroll view starts it, when there is at least one room. It recognizes simultaneously with everything (its delegate says so), because the bubbles' SwiftUI button gestures otherwise keep it from ever beginning. Recognizing doesn't stop the SwiftUI button from firing when the finger lifts, in either order with the press ending, so the controller ignores the field's taps from the press beginning until 0.15 s after it ends. While editing, `EmergingRoomBubble` turns off hit testing on the bubble itself, so a touch anywhere falls through to one clear tap layer behind the field that ends editing. Controls meant for editing sit in its overlay, which keeps hit testing, so a new kind of item ends editing on a tap without code of its own, and only what is in the overlay acts while editing. VoiceOver ignores hit testing, so the field's item action also ends editing while it is on. Wrapping each item's action in Home instead needed the same wrapper on every new kind of item.
- **Badges show and hide in place.** `RimBadge` takes `isShown` and scales itself between 0 and 1 around its own center; the unread badge and each room's delete button are always there. Adding and removing them with SwiftUI transitions failed inside the UIKit-rebuilt field: removals jumped in one frame, insertions animated only sometimes (never when the hold started on a room), and the delete button, offset onto the rim inside the transition, grew out of the bubble's center. A property animation on a view that stays, like the bubble's own deletion shrink, runs every time.
- **Delete button tap area.** It is the visible badge only. A 48 pt area reached into the gaps between bubbles, so a tap meant to end editing could delete a room that never connected, which goes without asking.
- **Deleting from Home.** The delete button calls `RoomNavigation.deleteFromHome`, which applies `RoomConnectionState.asksBeforeDeleting`, the same rule as the room menu, and the shared `roomDeletionAlert`; then the room's data is deleted and `vanishRoom` shrinks its bubble at once, since there is no zoom back to wait for.
- **Pressing a bubble.** `BubblePressStyle`, a `ButtonStyle`, scales the whole label and passes `isPressed` down in the environment (`isBubblePressed`), where `BubblePressShade` darkens the avatar under the unread badge. Darkening the label from the style would also darken the badge, and moving the badge outside the button would leave it in place while the bubble shrank.
- **Wobble.** `BubbleWobble` drives each room bubble from a `TimelineView(.animation)` paused outside editing, with a rotation and offset computed per frame from the time since editing started; only settling back to rest animates. The start time is nil until the update after wobbling begins, so the first frame is drawn at rest; a start time kept from when the bubble appeared drew one frame at full tilt. It sits inside the equatable `EmergingRoomBubble`, outside `RoomBubble`, so frames don't rebuild the bubble.
- **Moves while editing.** `HomeView` sets `RoomBubbleStore.holdsMovesWhileEditing`, a second hold beside the open room's `holdsMoves`, so rooms with new activity queue until editing ends and a delete button can't move under a tap.
- **Scroll ticks.** A selection haptic plays when the cell nearest the screen's center changes. It plays only while dragging or decelerating, at most once every 40 ms.

### Intro

The intro plays once per launch, when the startup cover lifts (`RoomNavigation.isHomeRevealed`). A room a link asks to open waits in `RoomNavigation.pendingOpenID` until the cover has lifted and `HomeIntro.length` has passed, driven by a `.task(id:)` on the pending room and `isHomeRevealed`; opening on a fixed delay pushed the room under the cover on a cold launch, and Home's own `.task(id:)` doesn't start while a pushed room covers it, so the first close zoomed into a bubble still at 1% scale. `AppRootView` hides RoomNavigation from accessibility and disables it while the cover is up; both reach the UIKit-hosted bubbles. Bubbles pop in ring by ring (`HoneycombCell.ringFromCenter`) on `BubbleAppearance.insertionSpring`. With Reduce Motion, the field fades in instead.

## Room appearance

- **Colors.** `BubbleAppearance.palette` has 12 hand-picked colors, each with a light and a dark value. They replaced a single hue formula, which made every room either washed out or muddy.
  - `Room.paletteCount` repeats the palette size, because the model target can't see `BubbleAppearance`. An assertion and `RoomPaletteTests` keep the two in sync.
  - `paletteIndex(_:)` maps any saved number into range.
- **Gradients.** `gradient(index:dark:)` fills avatars, the room background and the edit sheet. `color(index:dark:)` stays solid, because the zoom transition's source only accepts a `Color`.
- **Emoji catalog.** `EmojiCatalog.swift` is generated by `scripts/generate-emoji-catalog.py` from Unicode's `emoji-test.txt`.
  - It stores one string per subgroup to keep compile times low.
  - Updating it means running the script on a newer list, then confirming that iOS draws that emoji version.
  - New rooms draw from `EmojiCatalog.forNewRooms`. `Room.fixtureEmojis` is a fixed set for fixtures.
- **Room background scatter (`EmojiScatter`).**
  - Three size tiers (40, 56 and 84 pt, weighted toward small), tilts within ±40°, and about one emoji per 140×140 pt.
  - Best-candidate placement: 40 random candidates per emoji, largest emoji first, keeping the candidate with the widest gap to its neighbors.
  - Rejection sampling with continuous sizes left clumps, overlaps and empty patches.
  - Tests check for no overlaps and a maximum gap over many seeds. Counting centers per region doesn't work as a test, because a big emoji can cover a region while its center sits in the next one.
  - `RoomBackground` is `Equatable` on id, emoji and color, so renaming a room doesn't redraw it.
  - Depth: one `Canvas` with a `drawLayer` per size tier, farthest first, each with its own blur filter and opacity (small: most blur and faintest; large: least blur and strongest). The emoji is resolved once per tier at that size, rather than scaled, so large ones stay crisp. The tiers come from `EmojiScatter.sizeTiers`. The blur passes run in the render server; the app's own drawing of the background profiled at a few milliseconds per open, the same as the single-blur version.
  - Connected rooms get one more blur (`connectedBlur`) over the whole emoji canvas, not the color, animated with `Motion.gentle` on `isConnected`. It is a view blur on the finished canvas, so the emoji layers are not redrawn. Gaussian blurs combine by root sum of squares, so each tier softens a little and the depth stays. Softening only the near tier was tried; it needed two canvases cross-fading, since a blur inside a `Canvas` can't animate.
  - Connected rooms also scale the emoji canvas to `connectedScale`, in the same animation. The canvas is drawn at the screen size divided by that scale and centered, so scaled down it fills the screen exactly; the scale is a transform, so the emoji are drawn once either way. Scaling depths by different amounts, for a parallax pull-back, would redraw the canvas every frame.
- **QR codes.** `QRCodeImage` uses Core Image with medium error correction, drawn black on white.

## Room edit sheet

- **Zoom source.** The sheet zooms from the pill view inside the toolbar item. A `.principal` `ToolbarItem` can't be found as a `matchedTransitionSource`.
- **Height.** Plain `.medium`/`.large` detents, with a scrolling form. Measured `.height` detents grew late or added complexity. An opening panel scrolls into view with `Motion.spring` instead.
- **One panel at a time** (emoji or colors). Opening one ends text editing, and typing closes the open panel.
- **Name cap.** `RowTextField`'s delegate refuses the change before it happens.
  - Trimming in `onChange` drew the extra letters for a frame.
  - Trimming in the binding stopped capping, because SwiftUI never pushed back a value equal to the stored one.
  - Marked text is allowed through and trimmed when it's committed.
- **Placeholder.** `RowTextField` insets only `textRect`. UIKit places the placeholder from it, so also overriding `placeholderRect` inset it twice. The opening name is kept in `@State` as the fallback for an emptied field.
- **Rows.**
  - They use the form's default button style. `.plain` loses the press highlight.
  - `.tint(.primary)` stops the titles from turning the accent color.
  - Values use `@ScaledMetric` and move under the title at accessibility sizes.
- **Color grid.** `ViewThatFits` over 12, 6, 4 or 3 colors per line. The selection ring is drawn inside the swatch. Every swatch has a faint outline, so the room's own color doesn't vanish against the sheet.

## Emoji picker

- **One grid.** The picker is a single `LazyHGrid` of identical columns. Each category is padded to whole columns plus a blank one, so a category starts at its column times the column width. The layout is pure (`EmojiCatalog.pickerGrid`) and tested.
  - Per-category grids in a `LazyHStack` landed off target, because the stack estimates unbuilt sections from built ones.
- **Scrolling by offset.** `scrollTo(id)` ignores cells that aren't built yet, and `scrollPosition(id:)` overrode the opening scroll. `ScrollPosition.scrollTo(x:)` already counts the content margin.
- **Category bar.** A tapped category shows at once, and scroll-driven updates are ignored until scrolling goes idle or the user drags.
- **Stale closures.** An `.equatable()` view keeps the closures it was first built with. `EmojiCells` calls through a `PickAction` holder that the picker refreshes, otherwise it could write an old room back. The same applies to any equatable view that holds actions.

## Chat room

### Conversation list (`MessageCollection`)

The conversation is a UIKit `UICollectionView` in a `UIViewControllerRepresentable`.

- **Why not SwiftUI.** A SwiftUI `ScrollView` couldn't follow a keyboard dragged away interactively, sometimes skipped the scroll animation, and jumped when deleting at the end. A `List` opened short of the end and couldn't scroll to offsets.
- **Bottom bar.** It's a `UIHostingController` pinned to `view.keyboardLayoutGuide`, so it follows the keyboard every frame, including interactive dismissal.
  - The list's insets track the bar. At the end, the list stays at the end. Elsewhere, the content moves with the bar.
  - During an animated scroll to the end, a bar change re-aims it with `setContentOffset(_:animated:)`, because setting the offset directly cancelled the scroll.
  - `automaticallyAdjustsScrollIndicatorInsets` is off, since the insets already include the safe area.
  - The bar's host has no safe areas of its own (they moved it while the keyboard came and went), so the controller hands it the side ones as `barSideInsets`, and each footer page pads its controls by them. This keeps them clear of the iPhone Duo's status bar column, which sits at the side of the screen in portrait.
- **Side safe areas.** `MessageStackLayout` sizes rows with the controller's safe area, not the collection view's. While rotating, the collection view's catches up a pass later: rows measured with it came out at the old width, and the conversation's height changed after the list had been kept at its end, leaving the newest message under the bar. When the safe area changes, a list at its end is put back at its end.
- **Row heights.** `MessageStackLayout` stacks rows at heights measured once per message, text, spacing, width and text size, using an off-screen sizing host.
  - Self-sizing cells re-estimated rows during updates. The offset jumped, gaps appeared and reused rows drew at the wrong height.
  - The sizer never sees SwiftUI's text size, so `dynamicTypeSize` is injected and rows re-measure when it changes.
- **Updates.** A diffable data source keyed by message id. A row is reconfigured when it changes, or when the row above it changes (that affects its spacing and tail). Only removals animate.
- **Deleting.** It starts 0.35 s after the menu action, roughly the menu's closing time. Otherwise the slide plays hidden under the menu's preview. A snapshot slides and shrinks to the edge while the real row is removed.
- **Clearing.** `MessageCollection` doesn't know about clearing: when one update removes every message it had, it sweeps the rows on screen out before applying it. Each gets the delete snapshot, bottom row first with a 0.03 s stagger, and the day and “New” pills fade. These snapshots go in the controller's view just under the bar, not in the scroll view like a single delete's: emptying the list snaps the content offset back to the top, which would drag snapshots inside the scroll view with it. Snapshots are taken without a screen update (`afterScreenUpdates: false`), since the rows are already drawn, so a screenful costs about one frame on the main thread. A row already hidden by a single delete is skipped, so deleting the last message still uses the delete path.
- **Scrolling to new messages.** The list opens at the end before the first frame. A just-sent message always scrolls to the end. An arriving one does only when the list is within 80 pt of the end. The list follows `Conversation.newMessageCount`, which history loads never raise.
- **Pop-in.** Only live arrivals pop in (`ChatMessage.arrivedLive`), and only the first time their row is set up. A retried message's copy borrows the same waiting-and-reveal path, mirrored to the right, since it has no `LaunchSource`: `MessageCollection` slides the failed row out with the delete picture and marks the next local outgoing message not in a `SendLaunch` as waiting. It is never reported as seen, which only concerns the other person's messages.
  - Messages present at the first real update count as seen. An empty stand-in applied in `viewDidLoad` made stored messages pop in again.
  - Waiting rows reveal as their top rises above the bar, 40 ms apart.
  - The bubble draws itself offset and scaled from 0.4 and springs into place. With Reduce Motion it only fades.
- **Which messages are unread.** Each message carries the engine's own status (`ChatMessage.isUnread`, from `rcvNew`), and the list waits on exactly those, with "New" above the first. Counting back from the newest message by the room's unread count put "New" on the wrong message and never marked an older unread item read, so one left unread (a file further up, say) kept the badge at 1 for good. Seen messages are also marked read in the room's cached conversation, so a later visit doesn't treat them as new before its history reloads.
- **Dates.** `MessageDay.label` asks the relative formatter about the real today and yesterday. Rows regroup on day-change and time-change notifications.
- **"Left the room".** It's a row appended while the room is `left`. Leaving is always the last event.
- **Bubble width.** Capped at 520 pt (`ReadableWidth.max`, which also caps the footer pages' controls) by a small `Layout`. A `maxWidth` frame stretches short bubbles.
- **Connection panel.** The invite or spinner sits in its own `ScrollView` over the conversation, so it can cross-fade out when the room connects. It fills the scroll view's height with `containerRelativeFrame(.vertical)` and its width with a flexible frame. Taking the width from `containerRelativeFrame` too made the whole pushed room wider than the screen whenever a side safe area applied (the iPhone Duo's status bar column): its first layout saw the full screen width, and each pass only halved the overshoot, so the room settled about 21 pt past the left edge.

### Footer and composer

- **The footer is never removed.** Once a room connects, the footer always holds the composer and keeps its height. Showing and hiding only move its drawing (`BarAway`): it scales to 0.4 about its bottom center and slides past the screen's bottom edge together, in one animation. The scale is applied before the offset so the slide distance isn't scaled, and the edge is measured in window coordinates. While it's away it takes no touches and is hidden from VoiceOver.
  - Mounting and unmounting the bar failed: removal transitions never played in its hosting view, and the conversation jumped by the bar's height.
- **Modes.** `FooterPages` is a horizontal `ScrollView` with `.paging` and one `containerRelativeFrame` page per `FooterMode`. Horizontal drags over the text view and send button page the bar, since the text view only scrolls vertically. The opening page needs `defaultScrollAnchor(.center, for: .initialOffset)`; the `scrollPosition` binding alone left the first layout on the first page. The page dots are a `UIPageControl` whose value change sets the mode, sized to its intrinsic width through `sizeThatFits` (stretched across the overlay, the whole 26-point strip under the bar changed pages), with its own accessibility off; the SwiftUI wrapper around it is the VoiceOver element and adjusts the mode. Vertical padding sits inside the scroll content, so the glass's edges aren't clipped. A touch during a programmatic page change stops it on the nearest page without updating the position binding, so when scrolling goes idle the mode is set from the scroll offset. A new width (rotation, the iPhone Duo opening or closing) resizes the pages but keeps the old offset, leaving the bar between two pages, so a width change scrolls back to the current page through a `ScrollViewReader`, without animation.
- **Text view.** `ComposerTextView` is a `UITextView`, not a `TextField`, because `TextField` has no inner content inset.
  - Padding clipped its scrolling, and wrapping it in a `ScrollView` left selection handles showing outside the field.
  - It grows up to five lines of body text, then scrolls.
  - It decides whether to scroll only from the width it's actually given, because the host also measures it at a huge width, and toggling scrolling then reset the scroll position.
- **Clearing.** Clearing inside `updateUIView` first delivers any pending keystrokes, which then reach the binding after the update. Sending clears inside `withAnimation(Motion.spring)`, so the field, the bar and the list inset shrink together.
- **Send button.**
  - The field and the button share a `GlassEffectContainer` with `glassEffectID`s, so the button's glass morphs out of the field's.
  - It has no insertion transition: a scale on top of the morph grew it from its corner. It fades on removal, so the glass has something to merge back into.
  - Send ignores taps when there's nothing to send.
  - A field holding only whitespace empties itself on blur.
- **Send animation.** Every control a message can be sent from reports a `LaunchSource`: its frame, corner radius, and how the contents arrive. The composer reports `.aligned(insets:)` with its text insets, since the typed text is already visible there; the Files button reports `.fadeIn`, with half its height as the corner radius (capsule or circle). The message actions return the ids of the messages they add, and `ChatRoomView.launch` holds them with the source briefly in `SendLaunch`, unless Reduce Motion is on. The list matches rows by id, not by text, and delays each of several messages from one send by the pop-in stagger. The bubble doesn't know which control it came from.
  - The new bubble measures its own frame for 0.05 s, because the list settles a new row over a frame or two.
  - Each measurement subtracts the offset already applied and ignores changes under half a point. Without that, the main thread spun.
  - The bubble draws itself on the source at its size and shape and then lets go: y on `Motion.spring`, and x, size and shape on `Motion.gentle`. One spring for both axes overshot past the screen edge. Aligned text starts at least as tall as itself and travels lined up with the field's text. Faded-in contents start at exactly the source's size, smaller than the bubble, so they are masked by the growing shape and fade in on the same `Motion.gentle`; option two (scaling the whole bubble up from the button) made text visibly grow, and option three (cross-fading from the button's own label) left a copy of a button that stays in place.
- **Tail.** `BubbleShape` builds the tail as a true `Path.union` with the rounded rectangle, because mirroring reverses the hook's winding.
- **Share button.** A `ShareLink` with `.glassProminent`. The `AccentColor` asset is empty, so it's system blue.

## Motion

`Shared/Support/Motion.swift` defines:

- `spring`: 0.4 s with 0.3 bounce
- `gentle`: 0.35 s with no bounce
- `reduced`: a 0.2 s fade for Reduce Motion

Home's honeycomb keeps its own springs in `BubbleAppearance`.

## Build settings

- The deployment target is iOS 27.0, so there are no fallbacks for older versions.
- `LM_SKIP_METADATA_EXTRACTION=YES` turns off App Intents metadata extraction, because Hivee defines no intents. It becomes unnecessary once Hivee has App Intents.

## Checking UI changes

- **Frame by frame.** Record with `xcrun simctl io <device> recordVideo` and locate an element in each frame. This is how jitter, jumps and animation start points are measured.
- **Slow motion.** Temporarily set the shared spring to 2–6 s to read morphs and transitions, then restore it.
- **Profiling.** Use temporary body-evaluation counters plus an `xctrace` Time Profiler recording of a scripted scroll, and watch the AttributeGraph share.
- **States the engine can't produce on demand** (failed sends, Retry, leaving): use a temporary Debug-only screen that cycles through them.
- **Simulator limits.**
  - No haptics.
  - A press highlight can't be screenshotted.
  - Rapid typed keystrokes get dropped, so paste long text instead.
  - A hardware keyboard means no software keyboard.
  - Reduce Motion can't be forced in previews; only the system setting turns it on.

## Not yet verified

- **Home:** landscape and iPad for pinned Add, the camera clamp with two or more rooms, Reduce Motion for the intro and the camera move, scroll performance on a device.
- **Chat room:**
  - VoiceOver and Reduce Motion
  - iPad, landscape and the largest text for unread and pop-in
  - More unread messages than the 200 loaded
  - A failed read, and a real engine send failure with Retry
  - Catching up after the background, including a deletion while backgrounded
  - Crossing midnight or changing time zones
- **Engine:** the join failure alert, cold launch from a link, link creation failing and delete revert while offline, scanning the QR code with another device.
- **Saved data:** backup exclusion and the save retry on a device.
- **Release:** an actual TestFlight upload and its processing.
