# Appearance and accessibility

Hivee presents rooms as a playful field of circular bubbles on Home. Rooms have their own local colors and imagery, while navigation and controls follow familiar system behavior.

Appearance and accessibility settings change how Home is presented, not which rooms exist or whether they are saved.

## Shared visual language

Circles identify rooms and the Add action. System fonts and symbols keep controls familiar.

| Surface | Visual treatment |
| --- | --- |
| Room bubbles on Home | Solid local color with an emoji, or a circular photo; nonglass |
| Add | Circular glass control with a plus symbol |

## Light and dark appearance

The app follows the system appearance. There is no in-app light/dark selector.

Home and the plain startup background adapt to the system background. Room palette colors become darker in dark appearance, keeping each room's local color identity. Photos keep their own colors.

## Text size and layout

Home's room circles, emojis and the Add symbol keep their sizes rather than following text size. There are no visible room-name labels; room identity is available through VoiceOver.

## Motion

Animation explains a change of position: a new room emerges from Add and nearby rooms make space. [Home](home.md) describes the full interaction.

| Interaction | Ordinary presentation | Reduce Motion |
| --- | --- | --- |
| Creating a room | Bubble grows and springs from Add while nearby rooms make space | New bubble appears without that travel or growth; layout changes use a brief, gentler transition |
| Bringing a new room into view | Home pans automatically to the room | Home changes its position immediately |

Reduce Motion does not remove all visual response. Manual panning still moves the field, and edge shrinking, transparency and sticky Add still respond to it. The soft Add haptic is not disabled by this setting.

The startup cover has no progress or entrance animation, and returning to the foreground does not replay it.

## VoiceOver

| Element | Spoken identity |
| --- | --- |
| Room bubble | Room name and emoji, as an image rather than a button |
| Add | “Add room”, with an “Adds a room” hint |

Rooms too small at the edge to interact with are excluded from accessibility until brought closer. There is no alternate linear room list or custom rotor; accessible exploration of a large two-dimensional field remains an area to assess directly.

## Touch and haptics

Starting to pan Home on top of a room or Add cancels the tap, so scrolling never creates a room by accident. Room bubbles are not buttons and do nothing when tapped. A completed Add tap has a soft haptic on supported devices.

## Older iOS versions

On iOS 26 and later, Add uses Liquid Glass. On older supported versions, a material surface replaces it in the same shape. Room bubbles are nonglass on both.

## Behind the scenes

The app follows system appearance, text size and Reduce Motion preferences rather than keeping its own settings for them. Room colors and imagery come from saved local room details.

## Current limits

There is no in-app theme selector, font-size control, motion preference, or haptic toggle, and no dedicated presentation for Reduce Transparency or increased contrast. Using native controls does not by itself establish that every language or accessibility combination has been verified.
