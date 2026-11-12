# Chat room

The chat room is the screen a room opens into from Home. It gives each room its own space, dressed in the room's color and emoji. There is no messaging yet: the room shows its identity and lets the user delete it.

## Opening a room

Tapping a room bubble on Home opens its chat room. The room grows out of the tapped bubble with the system's zoom transition, filling the screen. Going back reverses it: the room shrinks back into the same bubble on Home.

Going back works with the back button or the system's back gestures, and follows the same zoom back into the bubble.

Rooms that are too small and faded at the edge of Home cannot be tapped until the user pans them closer. Starting a pan on a room cancels the tap, so scrolling Home never opens a room by accident. Opening a room has no haptic.

## Appearance

### Background

The whole screen is filled with the room's color, the same color as its bubble on Home. The room's emoji is scattered across it at different sizes and slight tilts, sparsely enough to leave open color between them, so that the pattern looks hand-placed rather than lined up. The emoji layer is softly blurred and partly transparent so it reads as a backdrop.

Each room has its own scatter. It stays the same every time that room is opened at the same screen size; rotating the device or resizing the window rearranges it to fit. The background continues under the status bar and home indicator.

### Header

The header floats over the background:

- **Left:** the system back button, which returns to Home.
- **Center:** the room's name on a Liquid Glass pill. Long names are shortened with an ellipsis rather than wrapping.
- **Right:** an options button showing three dots, which opens the room menu.

On iOS 26 and later the buttons and the name pill use Liquid Glass. On older supported versions the pill uses a frosted material, and the system's standard header buttons are used.

## Room menu and deleting a room

The options button opens a native menu with one action, **Delete Room**, shown in red with a trash icon.

Choosing it shows a confirmation alert: “Delete “Room name”?” with the message “This room will be removed from this device.” and the buttons **Cancel** and **Delete**.

- **Cancel** closes the alert and leaves the room open.
- **Delete** returns to Home straight away. Once the room has zoomed back into its bubble, that bubble shrinks in place and fades out, and then the rooms next to it slide in to close the gap.

### Behind the scenes

Deleting is immediate and local. The room is removed from the saved room list as soon as the user confirms, and saving finishes in the background; the room screen keeps showing the room while it zooms back, and the bubble's shrink and the gap closing on Home are only the visual follow-up. There is no undo. If saving fails, the room stays deleted for the current session and the app tries saving again later; if the app ends before a later save succeeds, the room may return on the next launch.

## Appearance and accessibility variations

- **Dark appearance:** the room color becomes darker, matching its bubble on Home; the emojis keep their own colors.
- **Larger text:** the room name follows the system text size and is shortened if it no longer fits. The background emojis keep their sizes.
- **VoiceOver:** the room name is read as the screen's heading. The back button, the “Room Options” button, the menu and the alert use standard system announcements. The background is decorative and is not read.
- **Reduce Motion:** the room opens and closes with the standard system navigation instead of zooming out of and back into its bubble.

## Current limits

There are no messages, composer, members, invitations or room details yet. The room menu has no rename, appearance or photo options. A deleted room cannot be restored.
