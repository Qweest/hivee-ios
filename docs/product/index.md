# Hivee product behavior

This is the product description of Hivee: what each screen or component looks like, how it responds, how it animates, and what the app does in the background.

The documents describe the current product, including its limitations. New ideas and proposed changes should be clearly separated from existing behavior. These descriptions are not a claim that every device and accessibility configuration has been visually tested.

## Features

| Feature | Description |
| --- | --- |
| [Startup and recovery](startup-and-recovery.md) | Opening the app, restoring a session, backgrounding, foreground recovery, and failures |
| [Saved data and privacy](saved-data-and-privacy.md) | What persists, what stays local or is shared, saving failures, data recovery, and backup limits |
| [Appearance and accessibility](appearance-and-accessibility.md) | Shared visual rules, light/dark appearance, larger text, motion, VoiceOver, native interaction, and older-iOS surfaces |
| [Home](home.md) | Room bubbles, creating rooms, panning, and the floating Add control |
| [Chat room](chat-room.md) | Opening a room with the zoom transition, the room background and header, editing the room's name, emoji and color, the invite link with its QR code and sharing, joining from a link, connecting, the message composer, the room without a composer, ending with “Left the room”, when the other person deletes it, and deleting a room; a proposal for a Notes room |
| [Messages](messages.md) | The conversation in a connected room: bubbles, sending, failed messages, the long-press menu (Copy, Retry, Delete), reading and scrolling, the date above each day's first message, and loading history |

Shared documents describe behavior across the app. Feature documents describe how those rules apply to individual screens and components. Extend this set as the product grows, keeping proposed features separate from the current experience.

## What each document explains

- **Appearance:** what is visible, how the elements relate, and the important visual variations.
- **Interactions and states:** what a user can do, the response, and what changes during loading, success, and failure.
- **Animation:** what moves, fades, grows, or changes shape, and how the transition should feel.
- **Behind the scenes:** the work that makes the interaction happen, such as saving a room.
- **Variations:** differences for dark appearance, larger text and Reduce Motion.
- **Current limits:** behavior that is not available yet, or a known mismatch that needs a separate fix.

Describe background work in product terms. For example: “The app saves the new room's name, emoji and color on the device.” Code structure, API names, layout formulas, and test inventories belong in engineering documentation.

## Shared expectations

Hivee is a standalone app. Room appearance belongs to the local user. Tapping a room on Home opens its chat room. A new room shows its one-time invite link as a QR code with a share button; opening someone's link joins their room, and both rooms wait while they connect. Once connected, the two people exchange text messages. The user can delete a room at any time.

Hivee is optimistic. A user action shows its result immediately while related background work finishes. When background work with the messaging engine fails, the app reverts what it showed and explains with an alert. Other failures are handled quietly in the background unless a feature document says otherwise.

Rooms survive an app restart. The messaging engine still starts with the app and keeps the profile.

Hivee is an iPhone and iPad app. Builds for other platforms show only a single line of text saying the app is available on iOS.

The app uses native navigation and controls. Glass is used for controls and supporting surfaces, while room bubbles remain nonglass. On older supported iOS versions, material or solid-color surfaces replace Liquid Glass.

Accessibility behavior belongs alongside the feature description. Explain meaningful differences such as removing a travel animation with Reduce Motion, rather than listing implementation settings.

## Keeping this useful

Update the relevant feature document whenever its appearance or behavior changes. Keep the description complete enough to understand the experience without reading code, but leave out implementation details and development history.

Keep setup and build instructions in the [README](../../README.md) and development rules in [AGENTS.md](../../AGENTS.md). Split a topic into a separate feature document when it becomes substantial, and link to it rather than repeating the same description.
