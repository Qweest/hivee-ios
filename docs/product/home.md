# Home

Home is the app's room overview. It presents rooms as a field of circular bubbles that users can explore in any direction. The Add button sits at the center of that field and stays reachable when the user pans away.

## Appearance

Each room is represented by an emoji on a soft colored circle, or by a circular photo when the room has one. Room names are not displayed beneath the bubbles. Rooms with unread incoming messages show a small red count badge at the upper-right edge, capped visually at **99+**. There are no message previews or connection badges on Home.

The background follows the system's light or dark appearance. Room colors become darker in dark appearance, while photos retain their own colors. Room bubbles are solid surfaces, not glass.

Add is a circular control with a plus symbol. It uses Liquid Glass on newer iOS versions and a material surface on older supported versions.

## Empty and populated Home

An empty Home shows only Add, centered on the screen. There is no onboarding message, sample room, or empty-state illustration.

As rooms are added, they form a compact honeycomb around Add. The field is not sorted by recent message activity: receiving a message does not move a room to the front.

Rooms close to the center appear at full size. Rooms toward the edges become smaller and more transparent, and the spacing compresses so the field feels continuous. Very small outer rooms are not tappable until the user brings them closer to the center.

## Creating a room

When the user taps Add:

1. A new room bubble emerges from Add. When Add is centered, the bubble grows outward from the center of the field. If Add is pinned near an edge, the new bubble emerges from that displayed position instead.
2. The bubble starts small and grows into place with a spring animation. Nearby rooms shift outward to make space; the whole collection does not reshuffle.
3. Home pans to bring the new room into view.
4. Home stays open. The user taps the new bubble to enter the room.

The new room receives a random local name, emoji, and color. There is no naming or appearance-selection step during creation. Repeated completed taps create separate rooms.

### Behind the scenes

The app creates and saves only the local room bubble. It does not create an engine invitation until the user opens that bubble for the first time. Creating the bubble does not mean another person is already connected.

On first opening, the [chat room](chat-room.md) shows loading while the engine prepares its one-time invitation. Later opens reuse the saved invitation or connection. A preparation failure leaves that room loading; Home does not show a separate error badge.

Room creation requires the messaging engine to be ready. If saving the room's local details fails, the room remains available in the current session and the app tries saving again later.

## Exploring the field

The user can pan horizontally, vertically, or diagonally with native scrolling, inertia, and bounce. There are no visible scroll bars or pinch-to-zoom controls. The changing bubble sizes are a visual response to their position on screen, not a user-controlled zoom level.

The scrollable area grows with the collection. Even outer rooms can be brought into the central, full-size area. An empty or small collection can still bounce, without opening a large area of blank space.

Starting a drag on a room or Add should pan the field and cancel the tap. It should not create or open a room accidentally.

### Add while panning

When the center of the field moves toward or beyond the visible area, Add follows the nearest safe edge and becomes a smaller floating circle. It stays fully visible and tappable, with clearance from the navigation area and home indicator.

Its pinned position depends on where the center of the field is relative to the screen. It can sit along a side, top, bottom, or corner; it is not permanently attached to one bottom corner.

Panning back toward the field's center lets Add return smoothly to its ordinary position and size. It is one control moving between these positions, not two independent Add buttons.

## Opening and returning from a room

### Unread messages

Badges count incoming unread messages; sending a message does not increase the count. In an open room, the count decreases as individual unread messages enter view after saved history has loaded. Messages that have not appeared on screen stay unread, even when other messages in the room have been read. The badge disappears when no unread messages remain. Incoming messages and unread-count changes do not reorder or recenter the hive.

Unread state is stored by the messaging engine and restored after restarting the app. Counts refresh as incoming messages arrive and when the app returns to the foreground. Repeated events do not add duplicate unread counts. Decreases are reflected immediately and saved to the engine in batches. If saving fails, the affected count returns silently; it can be retried when those messages are viewed again.

The badge is part of the room button, not a separate action. It sits over the upper-right rim without being clipped to the room circle, and scales and fades with its bubble. Larger text grows the badge label and wrapper, and VoiceOver announces the full unread count even when the visible badge says **99+**.

### Navigation

Tapping a room opens it with native navigation, using a zoom transition from that bubble. A room can be opened before its partner connects; its contents reflect the current invitation or conversation state.

Tapping a room or Add produces a soft haptic on supported devices. Cancelling a tap by scrolling should not trigger that completed-tap response.

Native back navigation returns to Home. Returning does not intentionally recenter the field. Rotation and window-size changes aim to preserve the part of the field the user was viewing, within the available scroll area.

If an interrupted back gesture leaves Home visible with a room still recorded as open, tapping a room clears that stale navigation state and opens the selected room instead of ignoring the tap.

## Behind the scenes: restoration and availability

Saved rooms return after restarting the app. Their names, emojis, photos, colors, and connection mappings are local data. Exact bubble positions and the user's last scroll position are not saved, so the field can be arranged differently after relaunch.

At cold startup, a blank cover remains until the messaging engine first becomes ready. Home cannot be used through that cover. If the engine later becomes unavailable, the startup cover does not return, but Home's touch interactions are unavailable until readiness returns.

If room metadata is damaged, the app can recover existing contacts from the messaging engine with fresh local room appearance. Losing appearance metadata must not delete conversation history.

## Appearance and accessibility variations

- **Dark appearance:** the background and room palette adapt; photos remain unchanged.
- **Larger text:** room circles, emojis, and the plus symbol keep their sizes. There are no visible room-name labels to enlarge on Home.
- **VoiceOver:** each room is identified by its name and emoji, and Add is identified as “Add room.” Rooms too far toward the edge to interact with are also excluded from accessibility until brought closer.
- **Reduce Motion:** new rooms appear without travelling or springing out of Add; automatic panning is immediate, and the room-opening zoom is omitted. The field still responds spatially to manual scrolling, including edge shrinking and sticky Add.
- **Older iOS:** Add uses a material surface in place of Liquid Glass; the room field and native scrolling remain available.

## Current limits and known mismatch

Home has no search, manual sorting, drag-to-reorder, room context menu, or appearance editor. There is no visible rename, photo-selection, or delete action here. Rooms can be deleted from the menu inside the [chat room](chat-room.md).

The current VoiceOver hint for Add still says “Adds a mock room.” That wording is stale: the live action creates a real local room; opening it prepares a real invitation. Correcting the hint is separate from documenting the behavior.
