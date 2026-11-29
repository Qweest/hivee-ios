# Hivee

Hivee is a private messenger for iPhone and iPad (iOS 27+) built on the SimpleX engine, which it uses unchanged except for the notification server. Setup and commands are in the README.

## Rules

1. **Pre-release.** Breaking changes, including to saved data, need no migration.
2. **Optimistic updates.** A user action updates the UI at once (after confirmation, if destructive). Engine calls and disk writes run in the background. A failed engine call reverts and tells the user; a failed save keeps the in-memory state and retries.
3. **Previews.** Debug-only, using fixtures or `DemoHomePreview`, never the engine. A screen has one `#Preview` per state, listed in its `…PreviewState` enum; a component gets one gallery view only for states no screen preview shows, such as system settings (permissions, Reduce Motion), timing (receiving, downloading), extremes, or alternatives side by side. Each also has one `Dark, large text` preview (`traits: .darkLargeText()`); other variants come from the canvas. Every screen state and gallery is reachable from `PreviewCatalog`. In each file the lightest preview comes first and stress cases last. Fixtures that take work to make are made once and reused.
4. **Native first.** Use system controls, navigation, alerts, menus, fonts and haptics rather than lookalikes. Lay out by available space, never by device model. Dynamic Type, dark mode, Reduce Motion and VoiceOver keep working. Animations use `Motion` (`Shared/Support/Motion.swift`); Home's honeycomb keeps its own springs.
5. **Reuse before writing.** Look for an existing component, style or helper first. Code used by one feature lives in that feature's folder; once a second feature needs it, move it to `Shared` and use it from both. A pattern that repeats (a glass button, a formatter) becomes one shared piece.
6. **Engine.**
   - Everything that talks to the engine lives in `Engine`. Views get presentation types, never engine payloads.
   - `EngineRuntime` owns the lifecycle and the single receiver; services subscribe to its events. The app never starts a second controller. The notification extension runs its own only while the app's engine is suspended, and never creates a database key or profile.
   - Blocking engine calls in the app run on `EngineWorker`.
   - The prebuilt libraries change only through `scripts/setup-prebuilt-libraries.py`, keeping their pinned checksums.
   - Never log message payloads or keys. Never register the SimpleX URL scheme or claim its link domains.
7. **Saved data.** Room records decode one by one, dropping invalid or duplicate ones. An unreadable file is backed up, never overwritten.
8. **Checks.** For code changes, run `swift test --scratch-path /tmp/hivee-tests` and build Debug and Release for an ARM64 simulator (`ARCHS=arm64`). Say in the commit message what was checked on a simulator or device and what wasn't.

## Documentation

`docs/` describes the app, not the code: what each screen shows, how it behaves and animates, what it does in the background, and the exact values behind it. Someone on another platform should be able to rebuild the same app, with the same features, looks and behavior, from `docs/` alone.

- `docs/product/` describes screens and features in plain language: appearance, states, interactions, animation, background work, accessibility and current limits. No code names, file paths or framework APIs.
- `docs/reference.md` holds the exact values: colors, lists, sizes, timings, the engine contract and how the engine behaves, the saved format, and a table mapping each iOS feature Hivee relies on to what it does and its equivalent elsewhere.
- Update the docs in the same commit as any change to what the app shows, does or stores. Describe the app as it is now: no history, dates or changelogs.
- Explain non-obvious code with a short comment next to it, not in `docs/`.
