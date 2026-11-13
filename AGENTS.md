# Hivee guidelines

Hivee is a standalone app. Do not describe it as a redesign or import code through another checkout. The running app uses its own RoomService over the unchanged engine. Room bubbles open a chat room with the native zoom transition; the chat room has no messaging yet, only its background, glass title, its one-time invite link (QR code and share button), a connecting spinner, a composer that sends nothing yet, an empty-room footer once the other person deletes the room, and a menu that deletes the room. A creator's invite is created on its first open; opening a `hivee://invite` link creates a fresh room that joins in the background. Each room saves its connection stage (invited, connecting, ready, left), follows engine events and catches up on every activation; deleting a room deletes its engine invitation or contact, notifying the other side only when ready, and reverts the deletion if the engine refuses. Persist room appearance locally; the engine persists the profile. Keep preview data in DemoHomePreview only.

Use native SwiftUI navigation, controls, toolbar items, system fonts, accessibility and Liquid Glass. Group related glass surfaces in GlassEffectContainer; keep room bubbles nonglass. Preserve Reduce Motion, Dynamic Type, dark appearance and touch cancellation. Do not add custom replicas of system controls.

Keep Application for composition and navigation, Features/Home and Features/ChatRoom for feature-owned code, and Shared for concretely reused components. Keep pure layout independent of views. Tests live outside the app source root; previews remain Debug-only.

Commit directly on `main`; do not create separate branches. Hivee is pre-release: breaking changes, including to saved data formats, are fine and need no migration. Run the isolated tests described in README and build affected iOS configurations. Report visual/device verification separately. Preserve template deployment and platform settings unless asked to change them.

Product behavior is documented by feature in `docs/product/index.md`. Keep these specifications product-manager oriented: explain what the screen/component looks like, its states and interactions, how it animates, expected behavior, and what happens behind the scenes in plain language. Leave out class/API names, source-file inventories, layout formulas, exact engineering tuning, test catalogs, and development history. Update the owning specification in the same change whenever user-visible behavior changes, including copy, persistence, OS differences, or accessibility. Keep existing behavior, proposals, and known mismatches distinct. Add new feature specifications to the index as coverage grows. README remains the setup/build entry point; do not duplicate full behavior specifications there.

EngineRuntime owns lifecycle and one receiver; all blocking FFI work belongs to EngineWorker. Never initialize a second controller for a screen. Engine storage is independent of demo rooms. Preserve pinned library checksums; do not log payloads or keys. EngineWorker creates a random nickname only when no saved active profile exists. Keep one engine receiver; services subscribe to its events. Do not register the SimpleX URL scheme or claim its universal-link domains.


## Folder structure and ownership

```text
hivee-ios/                         # Repository root
├── hivee-ios.xcodeproj/           # Xcode project and build configuration
├── Hivee/                        # App source root
│   ├── Application/              # Entry point, dependency ownership, room navigation, isolated demo root
│   ├── Engine/
│   │   ├── Bridge/               # C bindings, command/response decoding, invite and connection wire, links, room archive decoding
│   │   ├── Runtime/              # Haskell lifecycle, serial worker, database storage and Keychain
│   │   └── Services/             # Saved rooms, their connections and the protected archive they use
│   ├── Features/
│   │   ├── Home/
│   │   │   ├── HomeView.swift    # Home composition
│   │   │   ├── Models/           # Room appearance, observable store, names and fixtures
│   │   │   ├── Layout/           # Pure honeycomb geometry
│   │   │   ├── Components/       # Bubble field and room controls
│   │   │   ├── Scrolling/        # Native two-axis scrolling bridge
│   │   │   └── Support/          # Geometry, appearance and animation tuning
│   │   ├── ChatRoom/
│   │   │   ├── ChatRoomView.swift # Room screen: glass title, invite panel, room menu and delete confirmation
│   │   │   ├── Models/           # Connection state, problems and rooms to open (ChatRoomStore)
│   │   │   ├── Components/       # Room background, invite QR card, message composer, empty-room footer, glass grouping
│   │   │   ├── Layout/           # Pure emoji scatter for the background
│   │   │   └── Support/          # QR code image generation
│   ├── Shared/
│   │   ├── Components/           # Reusable components, such as RoomAvatar and GlassActivityIndicator
│   │   └── Support/              # Shared Motion springs and the Reduce Motion fallback
│   ├── Resources/               # Icon Composer AppIcon.icon and standalone app resources
│   └── Assets.xcassets/          # App-owned assets
├── Config/                       # Info.plist
├── Tests/
│   ├── HomeGeometryTests/        # Pure layout and viewport calculations
│   ├── ChatRoomTests/            # Room background emoji scatter and QR codes
│   └── EngineWireTests/          # Engine response decoding, commands, invites, connections, links and room archives
├── scripts/                      # Checksum-pinned engine library setup
├── docs/product/                 # Product appearance, behavior and background work
├── Libraries/                    # Generated/downloaded engine archives; Git-ignored
├── Package.swift                 # Isolated test targets, independent of engine binaries
├── README.md                     # Setup, lifecycle, limitations and validation
├── AGENTS.md                     # Development rules and folder ownership
├── NOTICE.md                     # Source provenance
└── LICENSE                       # Retained source license
```

Place feature-specific code beside its feature. Move code to Shared only when it is concretely reused. Application composes dependencies; Engine owns engine integration; UI components consume presentation state rather than raw engine payloads. Keep Config, Tests and library setup outside the app source root. Libraries is generated input, not a place for handwritten source.


Startup presentation stays blank until first engine readiness and never returns during foreground activation. Decode room records individually, discarding invalid/duplicate records; an unreadable archive is backed up and never overwritten. Save failures retain in-memory rooms and retry on subsequent saves or foreground activation.

## Product engineering rules

1. **Optimistic updates.** Every user action (sending a message, creating, editing or deleting a room, and so on) updates local state and the UI immediately. Confirmation prompts before destructive actions, such as deleting a room, are fine; the update happens as soon as the user confirms. Engine/API calls and disk writes run in the background, never blocking the main thread. If a remote call fails, revert the local state to what it was before the action. Local persistence failures keep the in-memory state and retry, as described above.
2. **Xcode previews.** Every screen and UI component has Debug-only `#Preview`s covering its meaningful states (empty, populated, loading/failure where applicable, dark appearance, large Dynamic Type). Previews use fixture or demo data and never start the engine.
3. **Native components.** Use system components wherever they fit: SwiftUI `Button`, `alert`/`confirmationDialog`, menus, toolbars, sheets, `sensoryFeedback`, system materials and Liquid Glass. Build a custom component only when no system component can do the job, and never build a lookalike of a system control.
4. **Document everything.** Every change ships with its documentation in the same commit: the owning product specification for user-visible or behind-the-scenes behavior, and README for setup, previews, engineering notes and validation. When existing behavior turns out to be undocumented, document it too.
5. **Shared motion.** New animations use the shared springs in `Shared/Support/Motion.swift` (`Motion.spring` for movement, `Motion.gentle` for fades and subtle changes, each with its Reduce Motion variant), so motion stays consistent. Home's honeycomb keeps its own tuned springs.
