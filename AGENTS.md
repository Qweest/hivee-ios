# Hivee guidelines

Hivee is a standalone iOS app (iOS 27+) on the SimpleX engine, unchanged except for its notification server address. What the app does is specified in `docs/product`, its exact values in `docs/reference.md`, how the code works in `docs/architecture.md`, and setup in README.

## Workflow

- Commit directly on `main`, never on separate branches, and only when asked.
- Run `swift test --scratch-path /tmp/hivee-ui-tests` and build Debug and Release for an ARM64 simulator (`ARCHS=arm64`).
- Report what was checked on a device or simulator separately from tests and builds. Put that report (devices, what was seen or measured, what wasn't checked) in the commit message, not in the repo.
- After finishing a feature or fix, leave the final build of the real app (not a temporary demo build) installed and running on the booted simulators, so it can be tried straight away.
- Hivee is pre-release: breaking changes, including to saved data, need no migration.

## Product rules

1. **Optimistic updates.** Every user action updates the UI at once (after a confirmation, for destructive ones). Engine calls and disk writes run in the background; if a remote call fails, revert. A failed save keeps the in-memory state and retries.
2. **Previews.** Every screen and component has Debug-only `#Preview`s for its states, dark mode and large text, with fixture or demo data and never the engine. Demo data lives in DemoHomePreview.
3. **Native first.** System controls, navigation, fonts, alerts, menus and haptics; no lookalikes of system controls. Keep accessibility labels, Dynamic Type, dark mode, Reduce Motion and touch cancellation working. Review UI with the swiftui-review skill when it is available.
4. **Any screen size.** Lay out by available space, never by device model. Check UI changes on a small and a large iPhone, the iPhone Duo and an iPad, in portrait and landscape, at the largest text size.
5. **Liquid Glass.** Group related glass in one GlassEffectContainer.
6. **Shared motion.** Animations use `Motion.spring` (movement) and `Motion.gentle` (fades) from `Shared/Support/Motion.swift`, with their Reduce Motion variants. Home's honeycomb keeps its own springs. Prefer visual animations (offset, opacity, scale) over animating layout: give a view its space from the first frame and move only its drawing, so nothing around it shifts.

## Documentation

Docs are part of the change: update them in the same commit. Each kind of note has one home:

| Where | What goes in | Update when |
| --- | --- | --- |
| `docs/product/*.md` | How each screen looks and behaves, written for a product manager: appearance, states, interactions, animation, background work in plain terms, current limits. No class names, file paths, API calls or tuning numbers. | Anything user-visible or behind the scenes changes, including existing behavior you notice is missing. |
| `docs/architecture.md` | How the code works now and why: module ownership, engine protocol, data flow, and non-obvious decisions with the alternatives that failed, so nobody retries them. | Structure, engine integration or a hard-won technique changes. |
| `docs/reference.md` | The exact values behind the specs: palette, name and emoji lists, layout math, springs and timings, sizes, the engine contract, the saved format, and what each iOS-only feature does, so the app could be rebuilt on another platform. | Any of those values, lists or formats change in code. |
| `README.md` | The repo's front page: what Hivee is, requirements, setup, tests, previews, layout, release. Keep it short. | Setup, commands, layout or release steps change. Not for features. |
| Commit message | What was checked and measured on which device, and what wasn't checked. | Every commit that ran a check. |

- Docs are descriptions for people, not instructions. Write "X does Y because Z", never "don't do X" or "always do Y". Rules for contributors and agents live only in this file.
- Describe the present. No dated entries, changelogs or "before/after" narratives in any doc; git history keeps those. Keep a rejected alternative only as a one-line reason in `docs/architecture.md`.
- Don't list every preview. The rule above says they exist; the file shows them.

Writing a spec in `docs/product`:

- Cover what applies: appearance, interactions and states (loading, success, failure), animation and how it feels, background work, variations (dark appearance, larger text, Reduce Motion, VoiceOver), and current limits.
- Describe background work in product terms, for example "The app saves the room's name, emoji and color on the device."
- Keep current behavior, proposals and known gaps in separate sections.
- Put a rule that applies app-wide in the index's "Across the app" section, and put accessibility details next to the feature they belong to.
- Give a topic its own document once it's substantial, add it to the index, and link to it instead of repeating it.

## Code ownership

- `Application` composes dependencies and navigation; `Engine` owns all engine integration; feature code stays in its `Features/<Feature>` folder; move to `Shared` only when actually reused.
- Views take presentation state, never raw engine payloads. Pure layout stays independent of views.
- Tests, Config and library setup live outside `Hivee/`; `Libraries` is generated, never hand-written.

## Engine

- EngineRuntime owns the lifecycle and the one engine receiver; services subscribe to its events. Never start a second controller in the app. The notification extension runs its own only while the app's engine is suspended, through EngineHandoff, with its blocking engine calls on its own NotificationEngine actor, and never creates a database key or profile.
- All blocking engine calls in the app run on EngineWorker.
- Keep the pinned library checksums: the downloaded archive's and the patched libraries'. Change the prebuilt libraries only through `scripts/setup-prebuilt-libraries.py`. Never log payloads or keys.
- A random nickname is created only when no saved profile exists.
- Never register the SimpleX URL scheme or claim its universal-link domains.

## Saved data

- Room appearance and connection stages are saved locally; the engine stores the profile and its own data.
- Decode room records one by one, dropping invalid or duplicate ones. An unreadable archive is backed up, never overwritten.
- The startup cover stays until the engine is first ready and never returns on foreground activation.
