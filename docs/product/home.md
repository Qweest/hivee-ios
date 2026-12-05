# Home

Home is the app's room overview. It presents rooms as a field of circular bubbles that users can explore in any direction. The Add button sits at the center of that field and stays reachable when the user pans away.

## Appearance

Each room is represented by its emoji on a circle filled with a gentle gradient of its color. Room names are not displayed beneath the bubbles. A room with unread messages shows a count badge (see [Unread messages](#unread-messages)); there are no message previews on Home.

The background follows the system's light or dark appearance. Room colors are soft tints in light appearance and deep shades of the same colors in dark appearance (see [Appearance and accessibility](appearance-and-accessibility.md)). Room bubbles are solid surfaces, not glass.

Add is a circular Liquid Glass control with a plus symbol.

## Empty and populated Home

An empty Home shows only Add, centered on the screen. There is no onboarding message, sample room, or empty-state illustration.

As rooms are added, they form a compact honeycomb around Add.

Rooms close to the center appear at full size. Rooms toward the edges become smaller and more transparent, and the spacing compresses so the field feels continuous. Very small outer rooms are not tappable until the user brings them closer to the center.

### When Home first appears

Each time Hivee starts, Home appears with a ripple once the startup cover lifts: Add pops in first, then the rooms around it, ring by ring outward. Each bubble grows in place from nothing with a slight springy overshoot; it does not travel or fade. Each ring starts a few hundredths of a second after the one inside it, so the whole field settles in about half a second. Rooms panned into view afterwards simply appear. It does not play again when returning from a room, only on the next start. An empty Home pops in Add alone.

## Creating a room

When the user taps Add:

1. A new room bubble emerges from Add. When Add is centered, the bubble grows outward from the center of the field. If Add is pinned near an edge, the new bubble emerges from that displayed position instead.
2. The bubble starts small and grows into place with a spring animation. Nearby rooms shift outward to make space; the whole collection does not reshuffle.
3. Home pans to bring the new room into view.
4. Home stays open.

The new room receives a random local name, emoji, and one of the twelve room colors. Names come from a built-in word list, such as “Misty Speakeasy”, and a new room never reuses a name already on Home until every combination has been used. The emoji is picked at random from over 800: animals and plants, food and drink, places, transport and weather, activities, and everyday objects, plus a few cheerful faces, hearts and waving or clapping hands in the default yellow. Faces and people in general, symbols and flags are not handed out (many faces are moods a new room should not start with, and people carry a skin tone, gender or job the app should not choose for someone), nor are weapons, death and illness, pests, bathroom items, clock faces and a few gloomy or double-meaning ones. Any emoji can still be chosen in the room's settings. Emojis and colors can repeat. There is no naming or appearance-selection step during creation; the name, emoji and color can be changed later from the room (see [Editing the room](chat-room.md#editing-the-room)), and its bubble changes with it. Repeated completed taps create separate rooms, in the order they were tapped.

### Behind the scenes

The app creates and saves only the local room bubble. The room appears immediately; saving its details to the device finishes in the background a moment later, so the animation never waits for storage. Room creation does not wait for the messaging engine, so Add works even while the engine is reconnecting or unavailable. If saving the room's local details fails, the room remains available in the current session and the app tries saving again later.

## Exploring the field

The user can pan horizontally, vertically, or diagonally with native scrolling, inertia, and bounce. While the user scrolls, including the coast after letting go, each time a different bubble (a room or Add) becomes the one nearest the middle of the screen there is a light tick, like the detents of Apple Watch's Digital Crown or a picker wheel on iPhone. A hard fling ticks no faster than about 25 times a second, so it taps rather than buzzes. Home moving by itself, to bring a new room into view or after rotation, does not tick. There are no visible scroll bars or pinch-to-zoom controls. The changing bubble sizes are a visual response to their position on screen, not a user-controlled zoom level.

The scrollable area grows with the collection. Even outer rooms can be brought into the central, full-size area. An empty or small collection can still bounce, without opening a large area of blank space.

Starting a drag on Add pans the field and cancels the tap, so it never creates a room by accident.

### Add while panning

When the center of the field moves toward or beyond the visible area, Add follows the nearest safe edge and becomes a smaller floating circle. It stays fully visible and tappable, a small gap inside the screen's own safe edges: just below the status bar at the top (Home's navigation bar is empty, so Add does not wait below it), above the home indicator at the bottom with the same gap as at the top, and clear of rounded corners and the sides.

Its pinned position depends on where the center of the field is relative to the screen. It can sit along a side, top, bottom, or corner; it is not permanently attached to one bottom corner.

Panning back toward the field's center lets Add return smoothly to its ordinary position and size. It is one control moving between these positions, not two independent Add buttons.

## Tapping a room

When a finger lands on a room, its bubble springs a little smaller and slightly darker, like an icon on the Home Screen; its unread badge shrinks with it but keeps its color. Lifting the finger springs it back, and so does scrolling away, which cancels the tap. Both ways use the app's usual spring, with a slight bounce. With Reduce Motion the bubble only darkens. Add has its glass's own press response instead.

Tapping a room opens its [chat room](chat-room.md), which zooms out of the tapped bubble. Returning to Home zooms the room back into the same bubble, which stays in place while the room is open. Opening a room has no haptic; only Add has a soft haptic on supported devices. Cancelling a tap on a room or Add by scrolling does nothing.

## Editing rooms

When there is at least one room, holding a room, Add or the empty field for half a second starts editing, with a firm haptic tap, as on the iPhone Home Screen. Every room bubble starts to wobble: a quick tilt back and forth with a slight drift around its place, each bubble at its own pace and timing, so the whole field moves together but never in step. Each room always wobbles the same way. The wobble grows from stillness over a fraction of a second, and when editing ends every bubble settles gently back to rest. Add does not wobble, since it is not a room. The room being held does not open when the finger lifts, and moving the finger before the half second scrolls the field instead.

Each room bubble shows a delete button while editing: the same small badge as the unread count, in gray with a white minus, like the Home Screen's, on the rim above the bubble's upper-left side, opposite the unread badge. The buttons pop in from nothing with the wobble and shrink back into nothing when editing ends, the same way the unread badge appears and leaves (with Reduce Motion they fade). The button wobbles with its bubble. Add has none. Tapping it deletes the room by the same rule as the room menu: a room with a conversation (connected, or one the other person has left) first asks “Delete “Room name”?” with **Cancel** and **Delete**; a room that never connected goes at once. The bubble then shrinks away in place and its neighbors close the gap, as described in [Deleting a room](#deleting-a-room), and editing goes on, so several rooms can be deleted in a row. Deleting the last room ends editing.

A tap anywhere else ends editing: on empty space, a room or Add. While editing, rooms and Add take no taps of their own, so a tap on a room does not open it and a tap on Add does not add one; only the delete buttons work. The field still scrolls, and bubbles keep wobbling as they come into view. Rooms with new messages wait to move toward the center until editing ends, so a delete button never slides away under the finger. A room that opens by itself, such as one from an invite link, ends editing.

## Unread messages

A room with messages from the other person that have not been read on this device shows a badge on its bubble: the number of unread messages in white in a small red circle, the system's notification-badge red, on the bubble's rim at its upper right, a little above the trailing side so it sits in the gap between the neighbors to the right and upper right rather than over either, ringed with the background color like an app icon badge. Counts above 99 show as “99+”, which stretches the circle into a short pill. The badge pops in with the shared spring when the first unread message arrives, and the number rolls to its new value as more arrive. It shrinks and pans with its bubble near the edges.

A message counts as read once it has been seen in the room: when it pops into view there. The badge goes down by one for each message seen, so leaving the room halfway through leaves the rest on the badge, and the room opens at the first of those next time. Messages that arrive while the room is open count as unread until they come into view too. Your own messages never count, and neither does anything a room does not show, such as a message that could not be decrypted: since nobody could ever see it, it is marked read as soon as it arrives, so the badge only ever counts messages you can read. See [Reading and scrolling](messages.md#reading-and-scrolling).

### Behind the scenes

The messaging engine keeps the unread counts, so they survive restarting the app; Hivee reads them whenever it becomes active and again each time a message arrives for a room that is not open. Each message seen lowers its room's count at once and tells the engine that message is read in the background; the counts are then read again. A message seen here that the engine has not yet marked read is left out of the count, so the badge never goes back up for something you have seen; the engine is told again with the room's next message seen and each time the room loads. Anything received that rooms do not show is marked read in the background as it arrives, before the counts are read again, and again whenever a room loads its messages, in case it arrived while Hivee was not listening. Counts are kept per device: reading on another device does not clear them here.

## Active rooms move to the center

A room with a new message, received or sent, moves next to Add, so the rooms in use gather around the center and quiet ones drift outward. The bubble springs from its old spot to its new one, above its neighbors. It takes the place next to Add on its own side of the field, so it doesn't fly across the field or pass under Add. The room that moved or was added just before keeps its place next to Add when a neighboring place will do, and a room added right afterwards goes to another side, so it doesn't push the active room straight back out. Only two short chains of neighbors shift with it: one slides inward to close the gap it left, the other slides outward to make room next to Add. The rest of the field stays put, and Home does not pan. A room already next to Add stays where it is.

While a room is open, these moves wait. Returning to Home zooms the room back into its bubble where it was, and then any room that had new messages meanwhile, including the one just left, springs toward the center at the same time, every one of them travelling from where it was; they settle side by side next to Add, and with three or more on one side the earliest can end one step further out. Messages for several rooms that arrive together move those rooms together the same way. If a deleted room's bubble is shrinking at that moment, the moves follow once it has gone. With Reduce Motion, bubbles move with the brief, gentler transition instead of springs.

The app saves where rooms will be once their waiting moves have played, so if Hivee is closed while a room is open, the rooms with new messages are next to Add when it starts again.

Rooms with messages that arrived while Hivee was in the background, read by its notifications, move next to Add as Hivee comes back, once it has the new unread counts. Rooms with messages that arrived while Hivee was closed move when the messaging engine delivers those messages after the next start. A message the other person edits, a delivery status changing or a download finishing does not move a room.

## Rooms from invite links

Opening an invite link adds a room the same way Add does: a new bubble with a fresh random name, emoji and color pops out of Add and Home settles on it. A moment later the room zooms open out of the new bubble. When the link launched Hivee, the room waits until the startup cover has lifted and Home's ripple has played: its bubble pops in with the rest of the field, Home glides to it, and then it zooms open. A link to a room the device already has glides Home to that room's bubble before it opens. If joining fails after the room has opened, the room zooms back and its bubble shrinks away like a deleted room; if it fails before the room has opened, the bubble shrinks away and the alert appears. See [Joining from a link](chat-room.md#joining-from-a-link).

## Deleting a room

Rooms are deleted from their chat room's menu or from their delete button while [editing](#editing-rooms), after a confirmation once the room has a conversation. The room is deleted and saved the moment the user deletes it. From the room menu, its bubble stays on Home only as the landing spot of the zoom back, and deletion plays once Home reappears; from Home, it plays at once. Deletion plays in two beats. First the deleted bubble shrinks into its own center and fades out, in place, while the rest of the field stays still. Then one chain of neighboring rooms slides one step inward to close the gap; the rest of the field stays in place. If no room lies further out than the deleted one, the gap stays open until the next new room fills it. When the remaining field is too small to keep the view where it was (for example, deleting the only room, which leaves Add on its own), the view scrolls smoothly back over the field, bringing Add to the middle and growing it smoothly as it arrives, instead of jumping there. With Reduce Motion, the bubble fades out without shrinking and the neighbors move with a brief, gentler transition instead of springs.

Tapping the status bar does not move Home.

Rotation and window-size changes aim to preserve the part of the field the user was viewing, within the available scroll area. When the size changes while a room is open (turning the device, folding or unfolding it, resizing a window), Home centers that room's bubble instead, so the room closes back into a bubble on screen.

## Behind the scenes: restoration and availability

Saved rooms return after restarting the app. Their names, emojis and colors are local data. The app also saves where each bubble sits, each time rooms are added, removed, move to close a gap or move next to Add, so Home opens with every room exactly where the user left it. The user's last scroll position is not saved: Home always opens on Add.

A room without a usable saved place (for example one whose place is missing, clashes with another room or lies further out than the field could reach) takes the nearest free spot instead, newest rooms first. With no saved places at all, the field is built as a compact honeycomb with the newest rooms closest to Add and older rooms further out.

At cold startup, a blank cover remains until the messaging engine first becomes ready. Home cannot be used through that cover, by touch, VoiceOver, Voice Control or a keyboard. If the engine later becomes unavailable, the startup cover does not return and Home stays fully usable: panning and adding rooms keep working.

If individual saved room records are damaged or duplicated, the app keeps the valid ones and discards the rest.

## Appearance and accessibility variations

- **Dark appearance:** the background and room palette adapt.
- **Larger text:** room circles, emojis, and the plus symbol keep their sizes. Unread badges grow with the text size up to a limit, so they stay inside the bubble's corner. There are no visible room-name labels to enlarge on Home.
- **VoiceOver:** each room is a button identified by its name and emoji, followed by its unread count (“3 unread messages”) when it has one, with the hint “Opens the room”; Add is identified as “Add room”, with the hint “Adds a room”. Each room also offers the action “Edit Rooms”, which starts editing in place of holding. While editing, each room's delete button reads “Delete “Room name””, and rooms and Add have the hint “Ends editing”, which is what activating them does. Rooms too far toward the edge to interact with are also excluded from accessibility until brought closer. The “Rooms” rotor reaches every room, ring by ring outward from Add and clockwise from the top within each ring; choosing one brings its bubble to the middle of the screen and moves VoiceOver to it.
- **Reduce Motion:** the field fades in at once when Home first appears, without the ripple; new rooms appear without travelling or springing out of Add; automatic panning is immediate; rooms open with the standard navigation instead of zooming out of their bubble (turning Reduce Motion on or off while a room is open takes effect from the next room opened, so the open room keeps its draft and anything it has open); unread badges fade in and out instead of springing; while editing, bubbles stay still and the delete buttons fade in and out. The field still responds spatially to manual scrolling, including edge shrinking and sticky Add.

## Current limits

A room can move toward the center while the user is scrolling, if a message arrives just then. Home has no search, manual sorting, drag-to-reorder, room context menu, or appearance editor. A room's name, emoji and color are changed only from inside the chat room; there is no photo selection, and editing can delete rooms but not rearrange them, and there is no way to delete several rooms at once.
