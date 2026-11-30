# Message types plan (temporary)

A working plan for giving each kind of message its own look. It describes where the app is
going, not what it does now. Once every phase has landed, this file is removed and
`docs/product/messages.md` and `docs/reference.md` describe the result.

Each phase is one commit with its own previews, docs and checks, done in this order.

## Applies to every phase

- **Bubbles stay for text only.** Files, photos, videos and voice each get their own shape.
- **Tails:** a non-text message never has a tail and ends the run, so the text bubble just
  before it gets the tail.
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

- **Photos:** a polaroid, as a removable frame around the picture: warm paper, deep bottom edge,
  a close shadow, dimmer paper in dark appearance.
- **Videos:** no rim, no fill, no tail; the picture with rounded corners. A soft shadow lifts it
  off the room background in light appearance; in dark appearance, where shadows barely show, a
  hairline edge does instead. Still open: a film-strip look to match the polaroids, a silent
  loop in place, or round videos.
- **Kept:** the size limits, crops, blurred preview, glass button, pills, status badge and the launch
  from the Gallery or Camera button.

## Phase 3: Voice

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

## Phase 4: Grouping

**Vision:** one item is full size; 2 or more from one send become a smaller stack.

- **What groups:** back-to-back messages from one sender of the same kind (files with files;
  photos and videos together), sent within a couple of seconds of each other. Voice messages
  don't group.
- **Stack:** items at about 70% of their normal size, with the top one flat and up to two
  peeking out behind it, slightly turned and offset, plus a count capsule ("4").
- **Tap:** it fans out into a horizontal strip of the smaller items, right in the conversation,
  on a spring with a little stagger. Tapping an item opens it, and tapping outside or scrolling
  away collapses the strip. With Reduce Motion it crossfades.
- **Long-press:** on the stack it offers Share All and Delete All; on an item in the fanned-out
  strip, that item's own menu.
- **Failed or unavailable items:** the stack shows the status badge (or a crossed-out cloud), and it appears on that
  item when fanned out.
- **VoiceOver:** "4 photos"; activating it fans the stack out.
- **Engine:** none needed. Grouping is worked out from timing and kind on this device only.
