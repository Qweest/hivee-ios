# Hivee guidelines

Hivee is a standalone app. Do not describe it as a redesign or import code through another checkout. The running app uses its own MessagingService over the unchanged engine. Keep demo sending in DemoConversationFactory and DemoHomePreview only, never as a fallback inside Conversation. Persist room appearance and connection mappings; the engine persists profiles and messages. Drafts remain session-only.

Use native SwiftUI navigation, controls, toolbar items, system fonts, accessibility and Liquid Glass. Group related glass surfaces in GlassEffectContainer; keep room/message bubbles nonglass. Preserve Reduce Motion, Dynamic Type, dark appearance and touch cancellation. Do not add custom replicas of system controls.

Keep Application for composition, Features/Home and Features/Chat for feature-owned code, and Shared for concretely reused components/support. Keep pure layout independent of views, and draft observation separate from history. Tests live outside the app source root; previews remain Debug-only.

Run the isolated tests described in README and build affected iOS configurations. Report visual/device verification separately. Preserve template deployment and platform settings unless asked to change them.

Product behavior is documented by feature in `docs/product/index.md`. Keep these specifications product-manager oriented: explain what the screen/component looks like, its states and interactions, how it animates, expected behavior, and what happens behind the scenes in plain language. Leave out class/API names, source-file inventories, layout formulas, exact engineering tuning, test catalogs, and development history. Update the owning specification in the same change whenever user-visible behavior changes, including copy, persistence, OS differences, or accessibility. Keep existing behavior, proposals, and known mismatches distinct. Add new feature specifications to the index as coverage grows. README remains the setup/build entry point; do not duplicate full behavior specifications there.

EngineRuntime owns lifecycle and one receiver; all blocking FFI work belongs to EngineWorker. Never initialize a second controller for a screen. Engine storage is independent of demo rooms. Preserve pinned library checksums; do not log payloads or keys. EngineWorker creates a random nickname only when no saved active profile exists. MessagingService maps invitations/contacts to rooms and injects real sending. Keep one engine receiver; services subscribe to its events. Share engine short one-time invitations inside validated hivee://invite wrappers, resolving them through the engine before connecting. Retain full links in the connection mapping. Do not register the SimpleX URL scheme or claim its universal-link domains. Preserve date ordering and deduplicate messages by engine item identity.


## Folder structure and ownership

```text
hivee-ios/                         # Repository root
├── hivee-ios.xcodeproj/           # Xcode project and build configuration
├── Hivee/                        # App source root
│   ├── Application/              # Entry point, dependency ownership, navigation, isolated demo root
│   ├── Engine/
│   │   ├── Bridge/               # C bindings, command/response decoding, invitation URL validation
│   │   ├── Runtime/              # Haskell lifecycle, serial worker, database storage and Keychain
│   │   └── Services/             # Room/connection mapping, history, sending; Debug-only smoke probe
│   ├── Features/
│   │   ├── Home/
│   │   │   ├── HomeView.swift    # Home composition
│   │   │   ├── Models/           # Room appearance, observable store, names and fixtures
│   │   │   ├── Layout/           # Pure honeycomb geometry
│   │   │   ├── Components/       # Bubble field and room controls
│   │   │   ├── Scrolling/        # Native two-axis scrolling bridge
│   │   │   └── Support/          # Geometry, appearance and animation tuning
│   │   └── Chat/
│   │       ├── ChatView.swift    # Chat composition and native toolbar
│   │       ├── Models/           # Conversation, draft, messages and invitation presentation
│   │       └── Components/       # History, bubbles, composer, input, send animation and QR/share
│   ├── Shared/
│   │   ├── Components/           # Components reused across features, such as RoomAvatar
│   │   └── Support/              # Reused support; isolated preview/demo conversation factory
│   ├── Resources/               # Icon Composer AppIcon.icon and standalone app resources
│   └── Assets.xcassets/          # App-owned assets
├── Config/                       # Info.plist, including Hivee invitation URL registration
├── Tests/
│   ├── HomeGeometryTests/        # Pure layout and viewport calculations
│   ├── ConversationTests/        # Draft/send behavior, merging and timestamp ordering
│   └── EngineWireTests/          # Engine response decoding, commands and invitation links
├── scripts/                      # Checksum-pinned engine library setup
├── docs/product/                 # Product appearance, behavior and background work
├── Libraries/                    # Generated/downloaded engine archives; Git-ignored
├── Package.swift                 # Isolated test targets, independent of engine binaries
├── README.md                     # Setup, lifecycle, limitations and validation
├── AGENTS.md                     # Development rules and folder ownership
├── NOTICE.md                     # Source provenance
└── LICENSE                       # Retained source license
```

Place feature-specific code beside its feature. Move code to Shared only when it is concretely reused. Application composes dependencies; Engine owns messaging integration; UI components consume presentation state rather than raw engine payloads. Keep Config, Tests and library setup outside the app source root. Libraries is generated input, not a place for handwritten source.


Startup presentation stays blank until first engine readiness and never returns during foreground activation. Invitation creation/joining use a simple glass spinner (material fallback before iOS 26); creation failures keep loading, while joining failures show a generic OK-only alert. No invitation retry UI or automatic submission retries in this milestone. QR preparation uses a blurred cached placeholder. History errors remain silent and retry when the chat reopens. Decode appearance records individually, discarding invalid/duplicate records and recovering contacts from the engine; never delete engine history because metadata failed. Save failures retain in-memory metadata and retry on subsequent saves or foreground activation. Sending behavior is unchanged.
