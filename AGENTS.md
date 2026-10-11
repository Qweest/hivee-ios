# Hivee guidelines

Hivee is a standalone app. Do not describe it as a redesign or import code through another checkout. The UI is currently demo-only: keep demo sending in DemoConversationFactory, never as a fallback inside Conversation. Preserve IDs and random room appearance across navigation; all state is session-only.

Use native SwiftUI navigation, controls, toolbar items, system fonts, accessibility and Liquid Glass. Group related glass surfaces in GlassEffectContainer; keep room/message bubbles nonglass. Preserve Reduce Motion, Dynamic Type, dark appearance and touch cancellation. Do not add custom replicas of system controls.

Keep Application for composition, Features/Home and Features/Chat for feature-owned code, and Shared for concretely reused components/support. Keep pure layout independent of views, and draft observation separate from history. Tests live outside the app source root; previews remain Debug-only.

Run the isolated tests described in README and build affected iOS configurations. Report visual/device verification separately. Preserve template deployment and platform settings unless asked to change them.

EngineRuntime owns lifecycle and one receiver; all blocking FFI work belongs to EngineWorker. Never initialize a second controller for a screen. Engine storage is independent of demo rooms. Preserve pinned library checksums; do not log payloads or keys. No profile creation or chat integration yet.
