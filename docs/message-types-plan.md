# Message types plan (temporary)

A working plan for giving each kind of message its own look. It describes where the app is
going, not what it does now. Once every phase has landed, this file is removed and
`docs/product/messages.md` and `docs/reference.md` describe the result.

Each phase is one commit with its own previews, docs and checks, done in this order.

## Applies to every phase

- **Bubbles stay for text only.** Files, photos, videos and voice each get their own shape.
- **No tails:** no message has a tail, bubbles included. A few emoji on their own have no bubble.
- **One shape per message:** the message's own shape is used for the sending animation, the
  long-press lift and the tap area.
- **Status (done):** "Not sent" is a red "!" badge beside the message that opens a dialog with
  Try Again and Delete; "Unavailable" is a crossed-out cloud in the item's own glass download
  button, which explains in an alert. Both work on any shape. Described in
  `docs/product/messages.md`.
- **Kept as they are:** behaviour (tap, download, open, Retry, Delete, Share), VoiceOver labels
  and Reduce Motion fallbacks.
- **Each commit includes:** previews for every state in light, dark and large text; updated
  `docs/product/messages.md` and `docs/reference.md`; unit tests; Debug and Release arm64
  builds; and a look in the simulator.

## Phase 0: Message container and bubble apart (done)

**Vision:** nothing changes on screen; the code is ready for messages that aren't bubbles.

- **Container:** one row shared by every kind of message: its side and width, the status badge
  and its dialog, the sending animation, the pop-in, the long-press menu and lift, taps and
  VoiceOver.
- **Content:** each kind of message brings its own view and its own outline. The container uses
  that outline to start from the button it was sent from, to lift on long-press, for its tap
  area and to clip what it holds.
- **Outline:** one shape covers every planned kind: a rounded rectangle with an optional tail
  (text), without one (pictures, file icons), or with a corner radius of half its size (the voice
  circle).
- **Bubble:** just the look of a text message, its fill, tail and padding. For now files, photos,
  videos and voice keep theirs too, until their own phase.
- **Check:** previews and simulator screenshots look exactly as before.

## Phase 1: Files (done)

**Vision:** a file looks like a file sitting in the chat, as in the Files app or Finder: its
icon, with its name underneath. No card, no fill.

- **Picture:** a fixed box of about 96 points, so every file takes the same space and nothing
  jumps when its preview arrives. A file on this device shows a real preview made by the system
  (a document's first page as a small page with rounded corners and a hairline edge, an image).
  Anything without a preview, and any file not downloaded yet, shows the system's icon for its
  type, the same artwork as the Files app (a zip, a "?" for unknown types). The name and size
  arrive with the message, so the type icon is right before any download.
- **Name:** centered under the picture, up to two lines, shortened in the middle
  ("Autorizacion_repr…a.pdf"), with the size under it in smaller, dimmer text. It sits straight
  on the room background; if some room colors make it hard to read, it gets the date pills'
  translucent capsule.
- **Place:** the whole item sits on the sender's side, like any message.
- **Not downloaded:** the icon dims slightly and the photos' round glass download button sits in
  its middle, smaller (about 40 points instead of 52) so the icon still shows around it. Tapping
  anywhere downloads; the arrow fades into a spinner in the same circle; then the circle fades
  away and the real preview, if any, fades in over the icon.
- **Failed:** the status badge beside the icon. **Unavailable:** the crossed-out cloud in its glass button.
- **Long-press:** lifts the icon only, as the Files app does.
- **Sending:** the capsule behind the Files button shrinks into the icon, and the name fades in
  below it.

## Phase 2: Photos and videos (done)

**Vision:** the picture is the message.

- **Photos and videos:** no rim, no fill, no tail; the picture with a bubble's rounded corners
  and a soft shadow. (Tried and dropped: a polaroid frame and a film strip.) Still possible later:
  a silent loop in place.
- **Kept:** the size limits, crops, blurred preview, glass button, pills, status badge and the launch
  from the Gallery or Camera button.

## Phase 3: Voice (postponed)

Set aside for now; the voice bubble stays as it is.


**Vision:** just a circle.

- **Disc:** a circle about 56 points across, in the sender's color (accent for yours, neutral
  for theirs), with play or pause in the middle. A thin ring around the edge fills clockwise as
  it plays.
- **Length:** in small digits inside the circle, under the play symbol, counting down while it
  plays. The circle may need to grow a little (to about 64 points) so both fit, and at the
  largest text sizes it grows with the digits rather than letting them spill out.
- **Not downloaded:** an arrow in the middle, then the ring turns into a spinner.
- **Removed:** the waveform, tapping to play from a point, and the width that grows with
  length. Every voice message is the same size.
- **Failed:** the status badge beside it. **Unavailable:** the crossed-out cloud in the middle, in place of play; tapping explains.

## Phase 4: Grouping (done)

**Vision:** one item is full size; 2 or more from one pick become a smaller stack. Described in
`docs/product/messages.md` under "Picked together".

- **What groups:** back-to-back messages from one sender of the same kind (files with files;
  photos and videos together), sent at most a second after the first. Voice messages don't group.
- **Arriving:** live items from the other person wait until 0.3 s pass with nothing new (at most
  1 s), so a pick appears at once as a stack.
- **Stack:** each card is the item as on its own (button, pills): photos and videos scaled to one fixed
  height (136 pt, width up to 260), files at full size with the name under the top one only. The first on top and two peeking out (more under the third),
  every card but a top file slightly turned and shifted by an amount seeded from its message. No
  count. The stack
  shows the badge of its first item that has one.
- **Tap or long-press:** anywhere on the stack, its buttons and badge included, spreads it into a
  horizontal strip of the items at the same size and height (the top card stays put, the rest slide
  out away from the sender's side), each a message of its own (button, tap, menu,
  badge). Any touch elsewhere on the room's screen folds it back. The pile and the strip are the
  same item views in one layout that moves them, so nothing fades or swaps.
- **Joining and deleting:** an item that joins grows in from 60% while fading in; a deleted one
  shrinks to 60% while fading out once its menu has closed, and the others close the gap.
- **Later, maybe:** a menu for the whole stack (Share All, Delete All).
