# Appearance and accessibility

Hivee presents rooms as a playful field of circular bubbles on Home. Rooms have their own local colors and imagery, while navigation and controls follow familiar system behavior.

Appearance and accessibility settings change how Home is presented, not which rooms exist or whether they are saved.

## Shared visual language

Circles identify rooms and the Add action. System fonts and symbols keep controls familiar.

| Surface | Visual treatment |
| --- | --- |
| Room bubbles on Home | The room's color as a gentle gradient, with its emoji; nonglass. Unread messages show as a white number in a red circle on the bubble's upper-right rim, up to “99+” |
| Add | Circular glass control with a plus symbol |
| Chat room background | The room's color filling the screen, with its emoji scattered at random sizes and given depth: small ones blurred and faint as if far away, large ones sharper and stronger as if near; just the color with the room's Color background; with its Overlay background, the emoji picture covered by black (dark mode) or white (light mode) that fades from clear at the top to solid 30% of the way down |
| Chat room name | Room name on a glass pill in the center of the header, with a small chevron in a circle; tapping it opens the room's edit sheet |
| Invite card | Round glass bubble holding a spinner; then a separate rounded glass card holding the QR code on a white plate; the Share invitation button sits under it as glass tinted with the app's accent color (currently system blue), with a white label |
| Composer | Message field on a rounded glass shape pinned to the bottom of a ready room, with a round accent-colored send button that appears beside it |
| Bottom bar pages | Attachments, composer and voice side by side, one at a time, paged by dragging sideways or tapping the system page dots below; the attachments page has glass Camera, Gallery and Files buttons with names, or symbols only when the names don't fit; the voice page listens while it shows: thin blue-to-purple lines where the field would be, without glass, and a round glass Send button tinted with the accent color once sound is heard |
| Message bubbles | Text and voice messages in solid rounded bubbles, not glass (a photo or video is its rounded picture with a soft shadow, a file its picture with its name under it, like the Files app, and a few emoji on their own sit big on the room; none has a bubble): your own on the right in the accent color, the other person's on the left in white (dark gray in dark appearance); bubbles have no tail; a failed message has a red exclamation mark in a circle beside it, on the side away from the sender; a file, photo, video or voice message that can't be on the device shows a crossed-out cloud in its glass button |
| Time headers | The day in bold and the time (“**Today** 14:32”, “**Yesterday** 09:10”, “**Wednesday** 18:04”, “**Mon, Mar 3** 18:04”, with the year for earlier years) above the first message of each day, after a pause of two hours or more, and above a message that arrived late from an earlier day, on the same slim capsule as “New”, in the phone's own date and time format |
| Left room | No composer once the other person has deleted the room; the conversation ends with “Left the room” in gray on a slim, see-through capsule of white (light mode) or black (dark mode), which blends into the Overlay background |

## Light and dark appearance

The app follows the system appearance. There is no in-app light/dark selector.

Home and the plain startup background adapt to the system background. Rooms take one of twelve colors: coral, peach, sand, olive, sage, mint, teal, sky, periwinkle, lavender, rose and slate. Each is chosen by hand for both appearances rather than derived from one formula: a soft tint in light appearance, light enough for dark text and the room's emoji, and a deep shade of the same color in dark appearance (wine, rust, ochre, forest, navy and so on), so every room keeps its identity and the colors differ in warmth and depth, not only in hue. Wherever a room's color fills a surface (its bubble on Home, its screen behind the conversation, and the color dot and circles in the edit sheet), it is a gentle diagonal gradient within that color: a touch lighter at the top leading corner and a touch deeper at the bottom trailing one, the hue sliding a few degrees between them, so a room reads as one color with some life in it rather than a flat fill.

## Text size and layout

Home's room circles, emojis and the Add symbol keep their sizes rather than following text size. There are no visible room-name labels; room identity is available through VoiceOver.

## Motion

Animation explains a change of position: a new room emerges from Add and nearby rooms make space. Movement across the chat room shares one spring, so things that slide, grow or appear feel the same everywhere; Home's honeycomb keeps its own, separately tuned springs. [Home](home.md) describes the full interaction.

| Interaction | Ordinary presentation | Reduce Motion |
| --- | --- | --- |
| Creating a room | Bubble grows and springs from Add while nearby rooms make space | New bubble appears without that travel or growth; layout changes use a brief, gentler transition |
| Bringing a new room into view | Home pans automatically to the room | Home changes its position immediately |
| Opening and closing a room | The room zooms out of its bubble and back into it | Standard system navigation, without the zoom |
| Invite link appearing | The spinner bubble fades out as the QR card and share button fade in together, at their final size and place | The same fades |
| Someone joining, and the connection completing | The QR card and share button fade out as the spinner bubble fades in; later the spinner fades out | The same fades |
| Joining from a link | A new bubble pops out of Add, then the room zooms open out of it | The bubble appears without travel; the room opens with standard navigation |
| Bottom bar (the composer) appearing and leaving | After a brief pause, rises from fully below the screen's bottom edge while growing from 40% out of its bottom center, on a slightly slower version of the shared spring, without a fade; leaves in reverse; it keeps its space throughout, so nothing else moves | Fades in and out |
| The other person leaving an open room | The bar with the composer sinks below the screen while shrinking away, and “Left the room” fades in after the last message | The composer fades out |
| Send button appearing and leaving | Springs in beside the field as the field narrows; its glass flows out of the field | Fades |
| A message from the other person first seen (unread when the room opened, or arrived live) | As soon as its top is on the screen (above the keyboard while it is open), usually still behind the composer, slides in from one bubble-width to the left while growing from 40% out of its bottom-left corner, on the shared spring, without a fade; several seen together follow one another closely | Fades in |
| Sending a message | Starts at the composer field's place and size, behind it, and rises into its own place: up on the shared spring, sideways and in size without overshoot | Appears in place at once |
| Sending a photo | Starts at the Gallery button's place, size and shape, behind it, showing the photo, and grows into its bubble the same way; several leave one after another | Appears in place at once |
| A photo arriving on the device | Fades in over its blurred preview on the gentle curve | The same fade |
| Retrying a failed message | The failed message slides out to the right while shrinking into its bottom corner, as a deleted one does, and its copy pops in at the bottom from the right, growing out of its bottom-right corner with a springy overshoot | The failed message disappears at once and its copy fades in |
| “Not sent” mark beside a message appearing or going | Fades in or out on the gentle curve | A short plain fade |
| Pills on a photo or video (length, size) coming or going | Each fades on the gentle curve; the size pill fades as soon as a download starts, and the glass circle's arrow turns into the spinner a moment later, once its press ends; pills after it slide into place | Fades only |
| Sending a file | Starts at the Files button's place, size and shape, behind it, as the file itself, small (its picture as tall as the button, centered on it), growing to full size and fading in as it rises into place; several leave one after another | Appears in place at once |
| File or voice message status button changing | One symbol morphs into the next (download arrow, document, play, pause); the spinner fades in, and the symbol after it fades in, while the one before is simply gone | Short plain fades |
| Voice page wave | Three thin lines always drift slowly in shallow curves, and swell and quicken with sound | One still, shallow curve that rises and falls with the sound |
| Voice page Send button appearing and leaving | Grows in from half its size while fading in, on the shared spring, as the wave makes room; leaves in reverse | Fades |
| Sending a voice message | Starts at the voice page's Send button and grows into its bubble the same way as a message | Appears in place at once |
| A voice message's waveform arriving | Its real shape fades in over the resting bars on the gentle curve | A short plain fade |
| “New” pill above the first unread message | Fades in on the gentle spring as the room opens | The same fade |
| Time header for a new day, after a pause or above a late message while the room is open | Fades in on the gentle spring above its message; headers there when the room opens are simply there | The same fade |
| Unread badge appearing and changing | Springs in from nothing on the shared spring; the number rolls to its new value | Fades in and out |
| Home first appearing after a start | Add, then each ring of rooms outward, a few hundredths of a second apart, pops in place from nothing with a springy overshoot | The field fades in at once |
| Editing a room | The name pill turns into the edit sheet, growing out of its place, and the sheet shrinks back into the pill; the Emoji and Color rows open their pickers beneath them on the shared spring, and tapping a category slides the emoji to it on the same spring; a new color fades in across the room's background; picking another background changes to it on the gentle animation, the emojis fading out or in and the overlay fading in as it rises into place or fading out as it sinks, as needed | Standard sheet slide; the row opens on the gentler Reduce Motion spring; the same fade, with the overlay fading in place |
| Deleting a room | Its bubble shrinks in place and fades out, then neighbors spring into the gap | The bubble fades out without shrinking; neighbors move with a brief, gentler transition |

Reduce Motion does not remove all visual response. Manual panning still moves the field, and edge shrinking, transparency and sticky Add still respond to it. The soft Add haptic is not disabled by this setting.

The startup cover has no progress or entrance animation, and returning to the foreground does not replay it.

## VoiceOver

| Element | Spoken identity |
| --- | --- |
| Room bubble | Room name and emoji, then its unread count when it has one (“1 unread message”, “3 unread messages”), as a button with the hint “Opens the room” |
| Chat room name | Room name, as the screen's heading and a button, with the hint “Edits the room” |
| Room colors in the edit sheet | The color's name (“Coral”, “Peach”, “Sand”, “Olive”, “Sage”, “Mint”, “Teal”, “Sky”, “Periwinkle”, “Lavender”, “Rose”, “Slate”), the current one as selected |
| Emoji picker in the edit sheet | Each emoji by its Unicode name (“baby chick”), the room's emoji as selected; each category symbol by its category's name (“Food & Drink”), the current one as selected; the category name above the grid as a heading |
| Chat room options | “Room Options” button opening the room menu |
| Add | “Add room”, with an “Adds a room” hint |

Rooms too small at the edge to interact with are excluded from accessibility until brought closer. The “Rooms” rotor on Home reaches every room, ring by ring outward from Add and clockwise from the top within each ring; choosing one brings its bubble to the middle of the screen and moves VoiceOver to it. While the startup cover is up, nothing beneath it can be reached with VoiceOver, Voice Control or a keyboard.

## Touch and haptics

Starting to pan Home on top of a room or Add cancels the tap, so scrolling never creates or opens a room by accident. Tapping a room opens its chat room without a haptic. A completed Add tap has a soft haptic on supported devices. Scrolling Home gives a light selection tick each time another bubble reaches the middle of the screen (see [Home](home.md#exploring-the-field)). Haptics follow the system's vibration settings.

## Liquid Glass

Hivee runs on iOS 27 and later. Add, the chat room's name pill and header buttons, the invite card, the share button, the composer, its send button, the attachment buttons and the voice page's Send button use Liquid Glass. Room bubbles, chat room backgrounds, message bubbles and the room's own notes (dates, “New” and “Left the room”) are not glass.

## Behind the scenes

The app follows system appearance, text size and Reduce Motion preferences rather than keeping its own settings for them. Room colors and imagery come from saved local room details.

## Current limits

There is no in-app theme selector, font-size control, motion preference, or haptic toggle, and no dedicated presentation for Reduce Transparency or increased contrast. Using native controls does not by itself establish that every language or accessibility combination has been verified.
