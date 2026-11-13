# Hivee guidelines

Hivee is a standalone iOS app (iOS 18+) on the unchanged SimpleX engine. What the app does is specified in `docs/product`; setup, previews and validation are in README.

## Workflow

- Commit directly on `main`, never on separate branches, and only when asked.
- Run `swift test --scratch-path /tmp/hivee-ui-tests` and build Debug and Release for an ARM64 simulator (`ARCHS=arm64`).
- Report what was checked on a device or simulator separately from tests and builds.
- After finishing a feature or fix, leave the final build of the real app (not a temporary demo build) installed and running on the booted simulators, so it can be tried straight away.
- Hivee is pre-release: breaking changes, including to saved data, need no migration.

## Product rules

1. **Optimistic updates.** Every user action updates the UI at once (after a confirmation, for destructive ones). Engine calls and disk writes run in the background; if a remote call fails, revert. A failed save keeps the in-memory state and retries.
2. **Previews.** Every screen and component has Debug-only `#Preview`s for its states, dark mode and large text, with fixture or demo data and never the engine. Demo data lives in DemoHomePreview.
3. **Native first.** System controls, navigation, fonts, alerts, menus and haptics; no lookalikes of system controls. Keep accessibility labels, Dynamic Type, dark mode, Reduce Motion and touch cancellation working. Review UI with the swiftui-review skill when it is available.
4. **Any screen size.** Lay out by available space, never by device model. Check UI changes on a small and a large iPhone, the iPhone Duo and an iPad, in portrait and landscape, at the largest text size.
5. **Liquid Glass.** Group related glass in one GlassEffectContainer. iOS 18 uses frosted materials in the same shapes.
6. **Shared motion.** Animations use `Motion.spring` (movement) and `Motion.gentle` (fades) from `Shared/Support/Motion.swift`, with their Reduce Motion variants. Home's honeycomb keeps its own springs. Prefer visual animations (offset, opacity, scale) over animating layout: give a view its space from the first frame and move only its drawing, so nothing around it shifts.
7. **Document every change** in the same commit: the owning spec in `docs/product` for anything user-visible or behind the scenes, and README for engineering notes, previews and validation. Specs are written for a product manager (looks, states, interactions, animation, behavior), without class names, file lists or tuning numbers. Keep current behavior, proposals and known gaps apart.

## Code ownership

- `Application` composes dependencies and navigation; `Engine` owns all engine integration; feature code stays in its `Features/<Feature>` folder; move to `Shared` only when actually reused.
- Views take presentation state, never raw engine payloads. Pure layout stays independent of views.
- Tests, Config and library setup live outside `Hivee/`; `Libraries` is generated, never hand-written.

## Engine

- EngineRuntime owns the lifecycle and the one engine receiver; services subscribe to its events. Never start a second controller.
- All blocking engine calls run on EngineWorker.
- Keep the pinned library checksums. Never log payloads or keys.
- A random nickname is created only when no saved profile exists.
- Never register the SimpleX URL scheme or claim its universal-link domains.

## Saved data

- Room appearance and connection stages are saved locally; the engine stores the profile and its own data.
- Decode room records one by one, dropping invalid or duplicate ones. An unreadable archive is backed up, never overwritten.
- The startup cover stays until the engine is first ready and never returns on foreground activation.
