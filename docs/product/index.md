# Hivee product behavior

This is the product description of Hivee: what each screen or component looks like, how it responds, how it animates, and what the app does in the background.

The documents describe the current product, including its limitations. New ideas and proposed changes should be clearly separated from existing behavior. These descriptions are not a claim that every device and accessibility configuration has been visually tested.

## Features

| Feature | Description |
| --- | --- |
| [Startup and recovery](startup-and-recovery.md) | Opening the app, restoring a session, backgrounding, foreground recovery, invitation routing, and failures |
| [Saved data and privacy](saved-data-and-privacy.md) | What persists, what stays local or is shared, saving failures, data recovery, and backup limits |
| [Appearance and accessibility](appearance-and-accessibility.md) | Shared visual rules, light/dark appearance, larger text, motion, VoiceOver, native interaction, and older-iOS surfaces |
| [Home](home.md) | Room bubbles, creating and opening rooms, panning, and the floating Add control |
| [Chat room](chat-room.md) | Room appearance, invitation preparation, sharing, joining, connected and failure states |
| [Messages](messages.md) | Message bubbles, conversation history, scrolling, copying, and the send animation |
| [Composer](composer.md) | Writing a message, drafts, the send button, sending, and errors |

Shared documents describe behavior across the app. Feature documents describe how those rules apply to individual screens and components. Extend this set as the product grows, keeping proposed features separate from the current experience.

## What each document explains

- **Appearance:** what is visible, how the elements relate, and the important visual variations.
- **Interactions and states:** what a user can do, the response, and what changes during loading, success, and failure.
- **Animation:** what moves, fades, grows, or changes shape, and how the transition should feel.
- **Behind the scenes:** the work that makes the interaction happen, such as preparing an invitation, sending a message, or saving a room.
- **Variations:** differences for dark appearance, larger text, Reduce Motion, and older iOS versions.
- **Current limits:** behavior that is not available yet, or a known mismatch that needs a separate fix.

Describe background work in product terms. For example: “The app asks the messaging engine to prepare a one-time invitation and saves it with the room.” Code structure, API names, layout formulas, and test inventories belong in engineering documentation.

## Shared expectations

Hivee is a standalone messaging app. Room appearance belongs to the local user. A partner does not automatically receive the same room name, emoji, photo, or color.

Rooms and their connections survive an app restart. The messaging engine stores the profile and conversation history. Unsent drafts remain only for the current app session.

The app uses native navigation and controls. Glass is used for controls and supporting surfaces, while room and message bubbles remain nonglass. On older supported iOS versions, material or solid-color surfaces replace Liquid Glass.

Accessibility behavior belongs alongside the feature description. Explain meaningful differences such as removing a travel animation with Reduce Motion, rather than listing implementation settings.

## Keeping this useful

Update the relevant feature document whenever its appearance or behavior changes. Keep the description complete enough to understand the experience without reading code, but leave out implementation details and development history.

Keep setup and build instructions in the [README](../../README.md) and development rules in [AGENTS.md](../../AGENTS.md). Split a topic into a separate feature document when it becomes substantial, and link to it rather than repeating the same description.
