# Hivee product behavior

This is the product description of Hivee: what each screen or component looks like, how it responds, how it animates, and what the app does in the background.

The documents describe the product as it is today, including its limits. Ideas not built yet are marked as proposals. The descriptions are not a claim that every device and accessibility setting has been visually tested.

## Features

| Feature | Description |
| --- | --- |
| [Startup and recovery](startup-and-recovery.md) | Opening the app, restoring a session, backgrounding, foreground recovery, and failures |
| [Saved data and privacy](saved-data-and-privacy.md) | What persists, what stays local or is shared, saving failures, data recovery, and backup limits |
| [Appearance and accessibility](appearance-and-accessibility.md) | Shared visual rules, light/dark appearance, larger text, motion, VoiceOver, native interaction, and Liquid Glass |
| [Home](home.md) | Room bubbles, creating rooms, panning, and the floating Add control |
| [Chat room](chat-room.md) | Opening a room with the zoom transition, the room background and header, editing the room's name, emoji and color, the invite link with its QR code and sharing, joining from a link, connecting, the message composer, the room without a composer, ending with “Left the room”, when the other person deletes it, and deleting a room; a proposal for a Notes room |
| [Notifications](notifications.md) | Notifications for new messages with the room and the text, the app icon badge, tapping to open a room, asking for permission when a room first connects, turning them off in Settings, and how they stay out of the way while Hivee is open |
| [Messages](messages.md) | The conversation in a connected room: bubbles, sending, failed messages, the long-press menu (Copy, Retry, Delete), reading and scrolling, the date above each day's first message, and loading history |

The first three documents cover behavior across the whole app. The others cover individual screens.

## Across the app

Hivee is a standalone app. Room appearance belongs to the local user. Tapping a room on Home opens its chat room. A new room shows its one-time invite link as a QR code with a share button; opening someone's link joins their room, and both rooms wait while they connect. Once connected, the two people exchange text messages. The user can delete a room at any time.

Hivee is optimistic. A user action shows its result immediately while related background work finishes. When background work with the messaging engine fails, the app reverts what it showed and explains with an alert. Other failures are handled quietly in the background unless a feature document says otherwise.

Rooms survive an app restart. The messaging engine still starts with the app and keeps the profile.

Hivee is an iPhone and iPad app. Builds for other platforms show only a single line of text saying the app is available on iOS.

The app uses native navigation and controls. Glass is used for controls and supporting surfaces, while room bubbles remain nonglass.

## Related

- [README](../../README.md): setting up and building the project
- [Reference values](../reference.md): the exact colors, lists, sizes and timings behind these descriptions
- [Architecture](../architecture.md): how the code works
