# Appearance and accessibility

Hivee uses a playful room field around a native messaging experience. Rooms have their own local colors and imagery, while navigation, text editing, sharing, menus, and alerts follow familiar system behavior.

Appearance and accessibility settings should change how the experience is presented without changing who a room connects to, what a message contains, or whether data is saved.

## Shared visual language

Circles identify rooms and compact actions. Softer rounded surfaces hold text, invitation content, and the composer. System fonts and symbols keep navigation and controls familiar.

Glass belongs to controls and supporting surfaces, not to every visible object:

| Surface | Visual treatment |
| --- | --- |
| Room bubbles on Home | Solid local color with an emoji, or a circular photo; nonglass |
| Message bubbles | Solid blue for outgoing messages and an adaptive neutral surface for incoming messages; nonglass |
| Add | Circular glass control with a plus symbol |
| Room title | Glass capsule, optionally overlapped by a circular photo avatar |
| Chat loader | Spinner inside a round glass wrapper |
| Invitation | White QR backing inside a rounded glass card, with a native Share control |
| Composer | Rounded glass input beside a circular blue-tinted glass send button |

Related glass controls should feel like parts of the same area. That does not mean every appearance change must morph one control into another: the send button fades and scales in its own position rather than stretching out of the input.

Decorative room backgrounds stay behind content. The blurred emoji pattern should not blur messages, input text, the room name, or actions.

## Light and dark appearance

The app follows the system appearance. There is no separate in-app light/dark selector.

Home and the plain startup background adapt to the system background. Room palette colors become darker in dark appearance, keeping the room's local color identity. Photos retain their own image colors.

Incoming message text, neutral bubbles, input text, placeholders, and ordinary control labels adapt to the system appearance. Outgoing messages remain blue with white text; the send arrow remains white against blue.

The invitation QR keeps a white backing in both appearances so its purpose and readability do not depend on the room color. Glass and material surfaces adapt around the content rather than recoloring the QR itself.

Room colors represent local appearance, not connection readiness, unread state, or delivery status. A blue message bubble does not indicate that a partner has read it.

## Text size and layout

Chat uses system-sized text. Increasing the user's text size makes messages, input text, the send arrow, and the room title larger. Message bubbles wrap and grow vertically rather than keeping a fixed height.

The input grows with its text up to five visible lines, then scrolls internally. The send control grows with the text size. A room photo header also grows with the title's text size, with space reserved beneath it.

Some visual elements keep their size instead of following text size:

- Home's room circles, emojis, and Add symbol.
- The chat loader's circular wrapper.
- The invitation QR and its card content.
- The decorative emoji pattern behind a chat.

The room name stays on one line in its title capsule; long names can be truncated. Home has no visible room-name labels that enlarge with text size. Room identity remains available through VoiceOver labels.

Invitation content can scroll when it does not fit. The composer follows the keyboard, and conversation history has its own scrolling area. These arrangements are intended to keep actions available without shrinking text to force the entire screen to fit.

## Motion

Animation should explain a change of state or position: a new room emerges from Add, a room opens from its bubble, and a successful message moves from the writing area into the conversation. Feature documents describe the full interactions.

When Reduce Motion is enabled, the experience uses less travel and scaling:

| Interaction | Ordinary presentation | Reduce Motion |
| --- | --- | --- |
| Creating a room | Bubble grows and springs from Add while nearby rooms make space | New bubble appears without that emergence travel or growth; layout changes use a brief, gentler transition |
| Bringing a new room into view | Home pans automatically to the room | Home changes its position immediately |
| Opening a room | Native zoom from its Home bubble | The explicit bubble-to-room zoom is omitted; navigation remains native |
| Connecting a room | Invitation content fades away and the composer moves in from below | Content changes use fades without the composer's travel |
| QR becomes ready | Blurred placeholder sharpens into the invitation | The ready image replaces the placeholder without the custom sharpening animation |
| Send button appears or disappears | Button fades and scales, with the input resizing smoothly | Visibility and input width change without the custom scale/resize animation |
| Successful message | A temporary bubble travels from the input into history | The real message appears directly without a travelling copy |
| Following recent messages | History moves toward the latest content with a spring | Explicit following changes do not use that scroll animation; conversation updates use reduced movement |

Reduce Motion does not remove all visual response. Manual scrolling still moves the field and conversation. Home's edge shrinking, transparency, compression, and sticky Add position still respond to panning. Native loading spinners remain spinners, and the soft Home tap haptic is not disabled by this setting.

The startup cover has no custom progress or entrance animation. Returning to the foreground does not replay a full startup animation over the current screen.

## VoiceOver and meaningful content

Controls and content should identify their purpose without making the user interpret an icon alone:

| Element | Spoken identity |
| --- | --- |
| Room button on Home | Room name and emoji, with an “Opens room” hint |
| Add | “Add room” |
| Room header | Room name, spoken once for the combined title/avatar |
| Invitation creation loader | “Preparing invitation” |
| Joining loader | “Connecting to your partner” |
| QR placeholder | “Preparing QR code” |
| Ready QR | “Chat invitation QR code” |
| Share | “Share invitation” |
| Message | “You” or “Partner”, followed by the message text |
| Composer input | “Message” |
| Send | “Send message”, disabled while a send is in progress |

The decorative background and avatar imagery are not separate reading stops when the surrounding control already supplies the identity. A travelling message copy is excluded so the animation does not introduce a second accessible message. Its real history bubble becomes available when the flight ends.

On Home, rooms that are too small at the edge to interact with are also excluded from accessibility until brought closer. The current product has no alternate linear room list or custom room-navigation rotor. Accessible exploration of a large two-dimensional field remains an area to assess directly, rather than assuming labels alone make every room easy to reach.

There is a known wording mismatch: Add's current hint still says “Adds a mock room.” Its live action creates a real room and invitation. That hint needs a separate correction; it is not the intended description of the action.

Native alerts, menus, and sharing provide their usual accessible controls. The app does not add a separate spoken startup-progress message or custom readiness announcement to its blank startup cover.

## Touch, keyboard, and haptics

Navigation and buttons use native interaction behavior. Starting to pan Home on top of a room or Add should cancel the tap, so scrolling does not accidentally open or create a room. Message context menus can be dismissed without copying or changing anything.

The input uses native text editing, selection, and keyboard behavior. Return inserts a new line; the arrow action sends. Scrolling the conversation can dismiss the keyboard interactively. There is no custom keyboard or app-wide replacement for system editing controls.

Completed room and Add taps have a soft haptic on supported devices. There is no separate message-send haptic in the current product. Haptics supplement the visible action; they are not the only way a change is communicated.

## Older iOS versions

On iOS 26 and later, the supporting controls described above use Liquid Glass. On older supported versions, material or solid surfaces replace it while preserving the purpose and availability of the controls.

| Area | Older-iOS presentation |
| --- | --- |
| Add, room title, loader, QR card, input | Material surfaces in the same general shapes |
| Send | Solid blue circle with a white arrow |
| Share invitation | Native prominent button without the newer glass treatment |
| Conversation top edge | Ordinary native scrolling without the newer soft edge treatment |

Room and message bubbles remain nonglass on both paths. Older iOS is not a separate messaging mode: invitation handling, drafts, sending, and saved data retain the same product rules.

## Behind the scenes

The app follows system appearance, text size, and Reduce Motion preferences rather than maintaining separate app settings for them. Changes to those preferences affect presentation, not the messaging identity or partner's copy of the conversation.

Room palette and imagery come from saved local room details. They are not automatically exchanged with the partner. Recovery can replace lost local appearance with fresh choices without deleting the engine's conversation history; see [saved data and privacy](saved-data-and-privacy.md).

## Current limits

There is no in-app theme selector, font-size control, motion preference, or haptic toggle. The app does not define dedicated alternative presentations for Reduce Transparency, increased contrast, or a separate accessibility room list. Native system behavior may affect surfaces, but these should not be described as completed app-specific adaptations.

There is no separate in-app language selector or product-defined right-to-left layout variant in these documents. The use of native controls and system text does not by itself establish that every language, keyboard, contrast preference, or accessibility combination has been verified.
