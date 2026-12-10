# Reference values

The exact numbers, lists and formats behind the [product specs](product/index.md). The specs say how Hivee looks and behaves in words. This file has the values needed to reproduce it exactly, for example in a port to another platform.

Sizes are in points (iOS) and map one to one to density-independent pixels (Android). Durations are in seconds.

## Room colors

Twelve colors, in the order the edit sheet shows them. A room saves its color as a position in this list (0–11), and any other saved number wraps into range.

| # | Name | Light | Dark |
| --- | --- | --- | --- |
| 0 | Coral | `#F5C6B8` | `#5C2F2A` |
| 1 | Peach | `#F7D8B5` | `#5E3D22` |
| 2 | Sand | `#F0E1AE` | `#504424` |
| 3 | Olive | `#DCE0B2` | `#3E4325` |
| 4 | Sage | `#CDE0C4` | `#2F4431` |
| 5 | Mint | `#BFE5D6` | `#22463A` |
| 6 | Teal | `#BDDEE1` | `#1F4247` |
| 7 | Sky | `#C5DCF2` | `#22394F` |
| 8 | Periwinkle | `#CBD2F4` | `#2B3158` |
| 9 | Lavender | `#DCCFF1` | `#3A2C55` |
| 10 | Rose | `#F3CBDB` | `#552A3D` |
| 11 | Slate | `#D3D9E0` | `#2F353D` |

A new room gets a uniformly random color.

**Gradient.** Bubbles, the room background and the edit sheet are filled with a linear gradient from the top-leading corner to the bottom-trailing one, rather than the flat color. Both ends are worked out from the color in HSB (hue, saturation and brightness, each 0–1):

| | Start (top leading) | End (bottom trailing) |
| --- | --- | --- |
| Hue | h − slide | h + slide |
| Saturation | s × 0.88 | min(1, s × 1.15 + 0.03) |
| Brightness | min(1, b + lighten) | max(0, b − deepen) |

| | slide | lighten | deepen |
| --- | --- | --- | --- |
| Light | 0.03 | 0.035 | 0.06 |
| Dark | 0.035 | 0.07 | 0.05 |

Hue wraps around 0–1. The zoom transition's source uses the flat color.

## Room names

A new name is "Adjective Place", from 104 adjectives × 104 places (10,816 names). The generator starts at a random combination and steps forward until it finds a name no existing room has. Combinations are numbered so that the adjective changes fastest: number *n* is `adjectives[n % 104] + " " + places[n / 104]`. Only when every name is taken does it reuse one. Names are labels, never identity.

**Adjectives:** Purple, Quiet, Misty, Golden, Hidden, Sleepy, Cosmic, Wild, Moonlit, Mossy, Frozen, Sunny, Stormy, Silver, Amber, Emerald, Crimson, Indigo, Scarlet, Violet, Coral, Azure, Copper, Jade, Neon, Chrome, Glitched, Synthetic, Electric, Digital, Quantum, Pixelated, Holographic, Cyber, Binary, Analog, Encrypted, Anonymous, Rogue, Rootless, Shadowy, Secret, Wireless, Offline, Recursive, Unlisted, Ghostly, Forbidden, Velvet, Sultry, Wicked, Smoky, Midnight, Silken, Magnetic, Intimate, Restless, Untamed, Lavish, Afterhours, Crooked, Tiny, Sticky, Suspicious, Wobbly, Awkward, Lazy, Grumpy, Curious, Lucky, Lost, Strange, Royal, Haunted, Infinite, Phantom, Ancient, Floating, Dreamy, Celestial, Lunar, Solar, Astral, Radiant, Hollow, Forgotten, Impossible, Enchanted, Rusty, Dusty, Cozy, Warm, Chilly, Breezy, Salty, Sweet, Bitter, Spicy, Feral, Reckless, Daring, Silent, Echoing, Distant.

**Places:** Forest, Meadow, Harbor, Valley, Garden, Island, Lagoon, Canyon, Orchard, Grove, Glacier, Desert, Oasis, Waterfall, Marsh, Reef, Beach, Mountain, Prairie, Tundra, Mainframe, Rooftop, Terminal, Megacity, Arcade, Grid, Circuit, Datacenter, Satellite, Spaceport, Reactor, Lab, Proxy, Shell, Sandbox, Server, Backdoor, Firewall, Cache, Network, Vault, Console, Portal, Gateway, Lounge, Motel, Bedroom, Speakeasy, Penthouse, Nightclub, Cabaret, Bar, Terrace, Balcony, Boudoir, Hideaway, Table, Kitchen, Elevator, Laundromat, Couch, Pantry, Closet, Attic, Basement, Garage, Hallway, Staircase, Bathtub, Fridge, Bookshelf, Doorway, Palace, White House, Cathedral, Observatory, Void, Castle, Citadel, Temple, Library, Museum, Theater, Planetarium, Station, Subway, Airport, Diner, Bodega, Bakery, Workshop, Studio, Carnival, Circus, Labyrinth, Bunker, Outpost, Lighthouse, Windmill, Greenhouse, Treehouse, Cabin, Courtyard, Bridge.

A typed name has spaces and new lines trimmed from both ends and is capped at **40 characters**. A name that is empty after trimming keeps the room's current name.

## New-room emoji

The emoji data is Unicode's `emoji-test.txt` (version 16.0 at the time of writing), fully qualified entries only, without skin-tone variants. A new room's emoji is picked uniformly from:

- **Every emoji in these groups:** Animals & Nature, Food & Drink, Travel & Places, Activities, Objects.
- **Except** the subgroups `place-religious` and `medical`, the 24 clock faces (names ending "o'clock" or "-thirty"), and these by Unicode name: water pistol, bomb, dagger, crossed swords, kitchen knife, axe, bow and arrow, boomerang, chains, military helmet, firecracker, coffin, funeral urn, headstone, cigarette, microbe, cockroach, mosquito, fly, worm, wilted flower, petri dish, test tube, dna, x-ray, crutch, toilet, plunger, razor, mouse trap, roll of paper, wastebasket, derelict house, oil drum, low battery, muted speaker, bell with slash, chart decreasing, broken chain, eggplant.
- **Plus these faces, hearts and hands:** 😀 😃 😄 😁 😆 😊 😇 🙂 😉 😍 🥰 😘 😋 😎 🤩 🥳 🤠 🤗 🤓 😺 😸 😻 👻 👽 🤖 👾 ❤️ 🧡 💛 💚 💙 🩵 💜 🤎 🖤 🩶 🤍 🩷 💖 💗 💓 💞 💕 💝 👋 ✌️ 🤙 👍 🙌 👏 🫶 🤞

A room's own settings accept any single emoji.

## Home

### Bubbles

| | Value |
| --- | --- |
| Bubble diameter (room and centered Add) | 140 |
| Gap between bubbles | 6, so centers are 146 apart (the pitch) |
| Room emoji size | 59.5 |
| Add plus symbol size | 45.5 |
| Pinned Add diameter | 80 |
| Rim badge (unread count and delete button) | white subheadline semibold content centered on a capsule at least 28 wide and tall (scaled with the subheadline text size, capped at xxxLarge), with 4 padding each side, ringed 3 in the background color; stays in place and shows or hides by scaling from 0 to 1 and back around its own center (0.001 when hidden), without fading (a fade alone with Reduce Motion), on the shared spring, taking no touches while hidden; one or two digits and the minus fit the circle, and wider content such as "99+" stretches it |
| Unread badge | rim badge in system red, "99+" above 99; centered on the bubble's rim at 30° above the trailing side (offset 70 cos 30°, −70 sin 30° = 60.6, −35), in the gap between the right and upper-right neighbors |
| Pressed room bubble | scale 0.94 and 12% black over the bubble (not its badge); in and back on the shared spring; with Reduce Motion only the darkening, on the reduced fade |
| Delete button (while editing) | rim badge in system gray with a bold, small-scale minus; the tap area is the badge itself (34 across with its ring at the default text size), centered on the rim at 30° above the leading side (offset −60.6, −35), mirroring the unread badge |

### The honeycomb

Rooms sit on a hexagonal grid in axial coordinates (q, r), with Add at (0, 0). A cell's center is x = pitch × (q + r/2), y = pitch × r × √3/2. Its distance from the center is measured as q² + qr + r².

- **Starting layout** (launch): each room goes back to its saved cell. Going from newest to oldest, a saved cell is kept when it is not Add's, its ring ((|q| + |r| + |q + r|) / 2) is between 1 and the number of rooms, and no newer room has taken it. The remaining rooms, newest first, fill the free cells in order of that distance, then r, then q. With nothing saved, the newest room takes the first cell after Add, the next newest the second, and so on. The golden-angle turn below starts from the number of rooms, with no turn offset.
- **Adding a room:**
  1. Find the empty cells touching occupied ones, and take the nearest to the center.
  2. Ties go to the cell furthest along a direction that turns by the golden angle (2.39996 radians) with each change, so new rooms don't keep landing on one side. After a room moves to the center, the turn carries on from the cell it landed on: the next change's direction is that cell's direction plus the golden angle.
  3. Find the shortest chain of occupied cells from Add to that cell, stepping only outward.
  4. Every room on the chain moves one cell outward, and the new room takes the cell next to Add.
- **Moving a room to the center** (a message received or sent): nothing happens if its ring is 1. Otherwise it is removed as below and then added as above, in one layout change, with two differences. The chain ends in whichever of the nearest empty cells and the cell the removal emptied lies furthest along the room's own direction from Add (where it was), so it lands on its own side. If that chain would push the room placed next to Add by the previous change (the last room moved there, or else the last room added) out of its cell, the chain starts from another cell next to Add within 60° of the room's direction (at least half a pitch along it) and goes around it, when such a chain reaches one of those cells. While a room is open, or a deleted bubble is shrinking, moves queue in order of activity (a repeat moves to the end) and apply together afterwards; moves asked for in one turn of the main thread (one engine event) also apply together. Rooms moved together are applied in queue order, as one layout change, and all of them stay rendered and raised while they travel. The saved cells are the ones the queued moves will produce.
- **Removing a room:** from the removed cell, find the outermost room that can be reached by outward steps through rooms. Every room on that chain moves one cell inward. All other rooms stay put.

### Edge shrinking

For a point in the visible area, *d* is its distance from the center as a fraction of the half-width and half-height, so 1 is the edge of an ellipse touching the screen's sides. With t = clamp((d − 0.35) / 0.65, 0, 1) and smoothstep(t) = t²(3 − 2t):

- **visibility** = 1 − smoothstep(t)
- **scale** = 0.5 + 0.5 × visibility
- **opacity** = 0.25 + 0.75 × visibility
- A bubble below 0.55 scale can't be tapped and is hidden from VoiceOver.
- **Culling:** a bubble is rendered when its drawn center is within 200 of the screen, or it is Add, the newest room, a room the last layout change moved next to Add, or the open room. 200 covers the furthest a single change pushes a neighbor (√3 cells when a room moves next to Add: 194.5 at the worst camera position, plus the badge at its largest text size).
- **Rooms rotor** (VoiceOver): every room, by ring, then clockwise from straight up (atan2(x, −y) in 0…2π); choosing one centers its cell (clamped to the camera range) without animation.
- **Spacing compression:** each bubble is drawn pulled toward the center by distance / d × 0.5 × F × 0.85, where F = 0.65 × (t³ − 0.5 t⁴) + max(0, d − 1). Bubbles toward the edge close up as they shrink.

### Pinned Add

Add slides along a rounded rectangle inset by 40 + 12 from the safe area on every side, with corner radius 28. As its natural position nears that boundary, it blends over the last 48 points (smoothstep) toward the pinned look: scale 80/140 and full opacity.

### Scrolling

The camera can move so that every room can reach the full-size middle area: the reach on each axis is half the screen × 0.35 / √2, minus 24. Small groups stay centered and only bounce. A selection tick plays when the bubble nearest the screen's center changes, only while dragging or decelerating, at most once every 0.04 s.

## Motion

| Name | Curve | Used for |
| --- | --- | --- |
| Shared spring | spring, duration 0.4, bounce 0.3 | most movement |
| Gentle | spring, duration 0.35, bounce 0 | fades and subtle changes |
| Reduced | ease-out 0.2 | every animation with Reduce Motion |
| Home layout | spring, response 0.48, damping 0.78 | bubbles moving to new cells |
| Home insertion | spring, response 0.65, damping 0.58 | a new bubble growing from 0.15 scale |
| Home reduced | ease-out 0.15 | Home with Reduce Motion |
| Bubble vanish | smooth 0.35 | a deleted bubble shrinking before the gap closes |
| Composer bar | spring, duration 0.7, bounce 0.3, after 0.1 | the bar rising (no delay when it leaves) |
| Wobble settling | the gentle spring | a wobbling bubble returning to rest when editing ends |

While editing, each room bubble wobbles continuously; nothing about it is an animation curve. At t seconds into editing its tilt is `e · A · sin(2πt / P + φ)` degrees and its center sits at `e · D · (cos θ, sin θ)` points, with `θ = 2πt / Q + ψ`. The envelope `e` eases from 0 to 1 over the first 0.2 s (smoothstep of t / 0.2). Each room draws its own A from 1.6…2.4°, P from 0.24…0.3 s, D from 0.8…1.4 pt, Q from 0.32…0.42 s, and phases φ and ψ from 0…2π, with a SplitMix64 generator seeded from its id (the first eight bytes of its UUID XOR the last eight, big-endian), so a room wobbles the same way on every launch. The wobble is applied inside the bubble's edge scale, so small bubbles wobble proportionally less. Add never wobbles; with Reduce Motion nothing wobbles.

Spring "duration and bounce" are SwiftUI's perceptual parameters. "Response and damping" are the classic form: response is the period in seconds, damping is the damping ratio. A duration-and-bounce spring is the same as response = duration and damping = 1 − bounce. On Android the classic form converts to stiffness = (2π / response)² and dampingRatio = damping, with mass 1.

| Timing | Value |
| --- | --- |
| Home intro, delay per ring outward | 0.09 |
| Home intro, total window | 1.2 |
| Hold to start editing Home | 0.5 |
| After a hold ends, taps ignored | 0.15 |
| New room: bubble emerges, then zoom opens | 0.7 |
| Delete from message menu, wait for menu to close | 0.35 |
| Pop-in stagger between messages | 0.04 |
| Clearing a room, delay between bubbles leaving (bottom first) | 0.03 |
| Clearing a room, time headers and “New” fading out | 0.25 |
| Time header after a pause | 7200 s (two hours or more since the message before, the last item of a stack counting for it); a new calendar day always starts one |
| Send animation, measuring the new row before take-off | 0.05 |
| Send animation, scroll to the end | starts as the rise gets going: the measuring time plus the moment the sideways slide, soft start included, is 70% of the way across (0.05 + 0.121 s) after the message is added, for the first message of a send that leaves a control; cancelled if the user starts dragging the list before then, or replaced by any other scroll to the end; until then the list doesn't keep its end in view when the bar or safe area changes (it keeps its place against the bar), so the composer shrinking back to one line doesn't snap it to the end; at once with Reduce Motion |
| Send animation, delay between messages sent together (files from one pick) | 0.04 (the pop-in stagger) |
| Send animation, sideways slide, and a bubble from the field easing to its own shape | spring of duration 0.3, bounce 0.25, with a soft start of 0.05; it goes past its end by about 2.8% of the way and settles back, but never more than 8 points: when the longest move (the sideways distance, or how much narrower or shorter the shape gets) is over about 282 points, as on a wide field, in landscape or on iPad, the bounce is lowered to the damping ratio ζ = −ln(8/d) / √(π² + ln²(8/d)) for distance d (bounce 1 − ζ), since a spring's overshoot is e^(−πζ/√(1−ζ²)); 8 is under the screen margin (12) and the text's inset in its bubble (14) |
| Send animation, rise, and anything else that grows (files, photos, emoji) scaling to size and fading in | spring of duration 0.45, bounce 0.15, with a soft start of 0.2, started together with the sideways slide; the longer soft start makes the upward speed build from zero while the slide is under way, so the path bends upward as the slide slows |
| Soft start (send animation) | the spring's clock speeds up evenly from still to normal speed over the soft start: at t seconds it reads t² / (2s) during the soft start s, then t − s/2, so the move begins at rest and ends s/2 later than the plain spring |
| Room edit, delay before saving to disk | 0.6 |
| Engine ready wait before giving up | 10 |

## Chat room

| | Value |
| --- | --- |
| Background emoji sizes, with share of emoji | 40 (50%), 56 (32%), 84 (18%) |
| Background emoji blur and opacity by size | 40: blur 5, 35%; 56: blur 3, 45%; 84: blur 1, 55% |
| Background once connected | one extra blur of 2 over the whole emoji layer (not the color), on top of each size's own blur; opacities and the color stay the same. It eases in with the gentle animation when the room connects. The overlay background leaves it off (each size keeps its own blur), easing it out as the overlay fades in and back in as it fades out |
| Background step back | the emoji layer is drawn at the screen size ÷ 0.9, centered, and scales to 0.9 once connected (filling the screen exactly), in the same gentle animation as the blur; not with Reduce Motion |
| Room backgrounds | `emoji`: the color with the emoji layer; `color`: the color alone; `overlay`: the color turning black or white toward the bottom, the emoji layer, and the solid overlay over both. Changing it fades the emoji layer and the overlay each to 0 or 1 opacity with the gentle animation. Picked in Edit Room with a segmented control titled Emoji, Color, Overlay, beside the “Background” title or under it when the row is too narrow |
| Background solid overlay | pure black in dark mode, pure white in light mode, over the color and the emoji layer; a vertical gradient from opacity 0.5 at the top edge (the screen's, under the status bar) to 1 at 40% of the height, solid below. The same color also covers the room's color under the emoji layer, from opacity 0 at the top edge to 1 at 20% of the height, so the emoji between 20% and 40% sit on black or white. Both fade in and out together with the gentle animation |
| Background emoji tilt | uniform within ±40° |
| Background density | one emoji per 160 × 160 of area, including a bleed of 42 past each edge |
| Background placement | largest first; 40 random candidates each, keeping the one with the widest edge-to-edge gap to its nearest neighbor |
| Background randomness | seeded per room from its id (FNV-1a 64 of the id string), with SplitMix64 per emoji, so a room always looks the same |
| QR code | 220 square on a white plate inset 12, in a glass card inset 10 with corner radius 36; medium error correction |

## Messages

| | Value |
| --- | --- |
| Bubble corner radius | 18 |
| Bubble text insets | 9 top and bottom, 14 sides |
| System pill (time headers, “New”, “Left the room”) | footnote, secondary text, centered; padding 10 × 4; capsule of white at 75% opacity in light mode, black at 30% in dark mode, the solid overlay's color so it vanishes into it (not glass) |
| Time header | the system pill (footnote, secondary) with the day in semibold, a space, then the time in regular weight; day: “Today” or “Yesterday” from `DateFormatter` with relative formatting (medium date style, standalone context), the full weekday (`Date.FormatStyle.weekday(.wide)`) for 2 to 6 calendar days back, otherwise the abbreviated weekday, abbreviated month and day (`.weekday(.abbreviated).month(.abbreviated).day()`, en_US “Mon, Mar 3”, en_GB “Mon 3 Mar”), with `.year()` added for an earlier year; time: `.hour().minute()` in the phone's locale; VoiceOver “day, time”; its list row id is the prefix `system-day-` plus the id of the message it heads |
| Emoji-only message | 1 to 3 emoji (grapheme clusters starting with an emoji-presentation scalar, or with an emoji scalar plus more scalars), any whitespace between them, no other characters; system font at 60, scaled relative to body; no bubble or insets; outline (tap area) the text's frame at corner radius 18; the long-press lifts only the emoji's pixels (alpha above 8 of 255, traced once per text from SwiftUI's own rendering at 180 points and 1× scale, as one rectangle per run of pixels per row), so no backdrop shows; launches from the field like a text message's text: its frame's top-leading corner starts at the field's text origin (the field's frame plus its text insets, 11 top and 16 leading), scaled about that corner by one line of the field's body font over its own height (at most 1), fully opaque; it moves on the send animation's slide and rise and scales to 1 on the rise; from any other control it launches like a file |
| Bubble maximum width | 520 (`ReadableWidth.max`, shared with the bar's pages), and at least 48 from the opposite side |
| Screen side margin | 12 |
| Gap, same sender within 60 s of the previous message | 1 |
| Gap, same sender after a longer pause | 6 |
| Gap next to a photo, video, file, stack or emoji-only message (same sender, any pause) | 10 |
| Gap, other sender or a pill | 12 |
| Where time headers go | above the first message, every message whose calendar day (by its time, in the phone's time zone) differs from that of the message above it, and every message written two hours or more after the one above it; messages keep the order they arrived in and are not sorted by time, so a day shows again when a later message carries an earlier day, while a late message from earlier the same day gets none |
| Pop-in (the other person's new message, a retried message's copy) | from 0.4 scale at the bottom corner on the sender's side, one bubble-width out |
| Removal (deleted or retried message) | slides to its own side while shrinking to 0.4, after the menu's 0.35 s close and, if the keyboard is moving then, once it has stopped or 0.6 s later, whichever is first; if the keyboard went down without being dragged and has not come back, it first gets 0.25 s to start moving (once) |
| Clearing a room | the bubbles on screen do the removal together, each 0.03 s after the one below it; the spring is 0.4 s with no bounce |
| Auto-scroll for an arriving message | when within 80 of the end: to the end, but no further than brings the first row still waiting to be seen (or a date pill right above it) to the top inset. That row is the first of those just arrived, or one that arrived earlier and still waits on screen or below it because Hivee was not active; a waiting row above the screen doesn't count |
| A conversation waiting for its messages (first load, or a reload after the engine was suspended) | hidden until it is placed, for at most 1 s from when it was first hidden, after which it is placed with the messages it has; fades in over 0.2 s if the room is already in a window, otherwise simply there |
| A message counts as seen | once its row overlaps the visible area: its top above the bar's bottom edge and its bottom below the top inset, while Hivee is active; every row holding an unread message from the other person waits for that, whatever brought the message in |
| First unread message on opening | placed 100 above the composer |
| Messages loaded per room | the latest 200 |
| Picked together | same sender, same kind (photos and videos, or files), back to back, sent at most 1 s after the first item; voice and text never |
| Stack cards | photos and videos: the item laid out at 136 tall, width from its proportions up to 260 (wider ones fit 260, shorter, centered), the same folded and spread out, its corners, button and pills at their usual size (not scaled); on a card under 100 wide the button is 44 and the size pill moves to the bottom-leading corner (8 in), leaving the length pill at the top; 14 around the pile for turned corners; files: own size, name and size under the top card only; the first on top, cards past the third under it at its turn; each card behind centered on the top card's middle, except that none goes past the row's edge on the sender's side (8 in from the screen's edge): a wider one lines up with the top card there and sticks out only on the other side, and a narrower one lines up with the top card's edge on the open side (away from the sender) |
| Stack card turn and shift | top card: up to 1° either way, not moved (a top file: 0°); cards behind turn toward the open side (away from the sender: left for your own, right for theirs; clockwise is toward the right) and move that way and up: second 3°, 6 out, 3 up; third and any under it 6°, 12 out, 5 up; each turn varied up to ±1° and each step up to ±1 point, from the message id (FNV-1a 64), 10 bits per value |
| Spread-out strip | items 10 apart, the strip reaching 12 past the row to the screen's edges; every item at its card size, media centered on the pile's middle line, files top-aligned; the strip as tall as the pile: photos and videos as their tallest card, files as the top file with its name; a longer name further along draws past the row's bottom over the rows below, and the spread-out row is drawn above every other row (z-index 1); 32 beside an item for its mark |
| Folding a spread-out stack | any finger going down in the window outside the stack's row, on a view inside the app's root view (not the long-press menu or anything presented over it), seen without taking part in any gesture; also when the row has scrolled fully out of view |
| Spreading out and folding back | the same items move between the pile and the strip on the shared spring; one value from 0 (piled) to 1 (spread out) drives both where each item is and how far it is turned and shifted (its pile turn and shift times 1 − that value), so an interrupted spread or fold turns back from wherever it is; the strip's size never changes; folding scrolls the strip back to its first item on the shared spring |
| An item joining or leaving a stack | grows from or shrinks to 0.6 while fading, on the shared spring; the others slide to their places on it; a deleted item starts 0.6 s after its menu's Delete, once the menu has closed, and is deleted when it has faded; a row changing height as a stack gains or loses items moves on the list's own animation |
| Links in text | found by the system's link detector (`NSDataDetector`, links only) in text messages that aren't emoji-only; kept when the detected address's scheme is `http`, `https`, `mailto`, or `hivee` with the host `invite`; an address without a scheme gets `https`; anything else stays plain text. The engine's own marking of links in a message is not used |
| Link look | single underline, in the bubble's text color (white on the user's own, the primary text color on the other person's) |
| Link preview card | on a link message, received, stored or being sent, under the text and 8 below it, inside the bubble; 260 wide (less if the bubble's widest allowed text is narrower), or as wide as the text when the text is wider; the text wraps as it would without a card; corner radius 10; filled with `systemGray5` in light appearance and `systemGray3` in dark, in both people's bubbles, with the title in the label color and the site in the same color at 70% opacity; the picture, if any, across the top at its own proportions kept within 1.4…2.4 width over height, cropped to fill; under it, 10 in from each edge, the title in the subheadline size, semibold, at most 2 lines, and 2 below it the site in the caption size, 1 line; the description is not shown |
| What a preview card opens and names | the first `http` or `https` link found in the message's text; only when the text has none, the preview's own `uri` if it is `http` or `https` with a host; otherwise no card. The site shown is that address's host without a leading `www.`, never anything from the preview. Tapping does what tapping that link does |
| Which link a sent message is previewed by | the first `http` or `https` link found in its text, and only if that one is `https` on a public host: not an IP literal (v4 or v6), not a name whose last label is all digits or starts `0x`, not `localhost` or a name ending `.local` or `.localhost`, and not a name without a dot; otherwise the message is sent as text with no page read |
| Order of text sends | each room's text messages are handed to the engine one after another in the order written: a message waits for the one before it to be answered (or dropped), including one held back for its page. A message deleted while waiting is not sent |
| Reading a page for a sent preview | one `GET` for the page (`Accept: text/html,application/xhtml+xml`) and one for its picture (`Accept: image/*`), both with `User-Agent: Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1`; a session of its own with no cookie storage, no credential storage and no cache; redirects, and the picture's address, followed only to `https` on a public host (as above); the page must answer 2xx as `text/html` or `application/xhtml+xml`, and is read until `</head>` or 512 KB, decoded by the charset its `Content-Type` header names, else the first `charset=` inside a `<meta>` tag (searched in the bytes read as Latin-1), else UTF-8; a title containing U+FFFD after decoding is dropped; 3 s for page and picture together |
| What is taken from the page | only what comes before `</head>`. Title: `og:title`, else `twitter:title`, else `<title>`; tags removed, HTML entities decoded, whitespace collapsed, cut at a word with “…” past 140 characters. Picture: `og:image`, else `og:image:secure_url`, `twitter:image`, `twitter:image:src`, resolved against the page's final address, `https` only, at most 5 MB, made into an inline preview as a photo's (see Photo compression); its proportions are the card's. A page with neither title nor picture gets no preview |
| A sent message gaining its card | no sooner than 0.8 s after it was sent; the bubble and its row grow once on the gentle spring (0.35 s, no bounce), the bubble from its top edge on its own side, clipped to its outline so the card never shows outside it, the card fading in; in the same animation the list's offset goes to the end if it was within 80 of it, and otherwise stays on the row at the top of the visible area; no offset change while the list is dragged or decelerating; an animated scroll to the end already under way is re-aimed at the new end. A message added in the same update keeps its own scroll (to the end, when it would have); the growth animates under it. With Reduce Motion, or when messages were removed or regrouped in the same update, the height changes at once with no animation of the bubble either, with the same offset rule |
| Row height changes in general | whenever rows change height without an animation, the topmost visible row keeps its place on screen, unless the list is being dragged, is decelerating or is scrolling to the end |
| Tapping a link | `hivee`: joins like an invite link opened from outside; `http` and `https`: first offered to an installed app that claims the link, otherwise the in-app browser; `mailto`: handed to the system |
| Quick Look's list | the room's openable files (not voice messages) oldest first, each stack's items in its strip's left-to-right order: the other person's as picked, the user's own reversed |
| An item joining a stack already shown | read once the stack's row overlaps the visible area, like any message; a stack seen as a whole marks read, and takes off the room's count, only its items still unread here, not ones read before, however often it is reported as seen |

## Composer

| | Value |
| --- | --- |
| Field minimum height | 44 |
| Field corner radius | 22 |
| Field text insets | 11 top and bottom, 16 sides |
| Gap to the send button | 8 |
| Growth | up to 5 lines of body text, then scrolls |
| Bar hidden | 0.4 scale about its bottom center, below the screen's bottom edge |
| Bar pages | attachments, composer (opening page), voice; each the bar's full width with 12 side padding, paged; each page's controls at most 520 wide (`ReadableWidth.max`, as bubbles), centered, so only screens wider than 544 (iPhone Duo opened, iPad, landscape) are narrowed; each page and the page dots are also padded by the side safe areas (`barSideInsets`); a width change scrolls back to the current page |
| Bar padding | 16 above the pages, 26 below them for the page dots |
| Page dots | system page control, 3 pages, as wide as its dots and 26 tall; tapping or scrubbing changes the page; VoiceOver adjustable |
| Camera | `UIImagePickerController`, source `.camera`, media types all the camera offers (photo and video), `videoMaximumDuration` 300 s, `videoQuality` `.typeHigh`, full-screen cover; a photo is JPEG at quality 1 then `PhotoCompression`, a video `VideoCompression`; nothing saved to the library; `NSCameraUsageDescription` “Hivee uses the camera to take photos and videos you send in a room.”, `NSMicrophoneUsageDescription` “Hivee uses the microphone to record voice messages, and the sound of videos you take, to send in a room.”; denied or restricted access → alert “Camera Access Is Off” (Open Settings, Cancel); no camera → “No Camera” (OK); sends launch from the Camera button with `.fill` |
| Attachment buttons | Camera (`camera`), Gallery (`photo.on.rectangle.angled`), Files (`document`); interactive glass capsules 44 tall with symbol and name, equal widths filling the row (12 apart), at least 16 side padding, subheadline semibold; when they don't fit, 44 circles with the symbol only; Files opens the system file picker (any type, multiple), Gallery the system photo picker (images, up to 5, compatible encoding), Camera does nothing yet |
| Photo (`MediaContent`) | no bubble; the picture at corner radius 18 (as a bubble's), with a shadow of black at 22% opacity, radius 5, 2 down, drawn by a shape behind it, in light and dark appearance alike; proportions clamped to 0.5…3 width over height, at most 260 wide and 320 tall; the outline (lift, tap area, launch target) is the picture; ends a run with the gap of a pause, as a file; blurred preview (radius 12) until the photo is on the device, then the photo (decoded at most 960 px on its long side, cached) fades in on `Motion.gentle`; Quick Look, Share and Delete as for files |
| File (`FileContent`, `FileThumbnails`) | no bubble; a 96 square picture above a centered name (footnote, up to 2 lines: the first ends where the system's line breaking ends it, with 1 point to spare, and the second holds the rest on one line, truncated in the middle) and size (caption 2, secondary), 6 apart, 1 between name and size; the name's column hugs the name, at most 96 (scaled with footnote) and never narrower than the picture; the outline (tap area, launch target, badge position) is the 96 square at the top middle, corner radius 14; the long-press menu is on the picture alone, its lift outline the picture's visible pixels (alpha above 24 of 255, measured once when it loads): an icon's page with corner radius 6 and its top trailing corner cut 30% of the page's width along the top and down the side, a preview's page with corner radius 4; picture from `QLThumbnailGenerator.generateBestRepresentation` at 96 points and the screen's scale, all representation types for a file on the device, `.icon` only for one that isn't (requested for an empty stand-in file with the same extension in the app's temporary folder, `FileIcons/file.<ext>`); a `.thumbnail` representation is a preview: fitted, corner radius 4, 0.5 hairline in the separator color; an icon is fitted as is; cached by file id and path, or by extension for icons, in an `NSCache`; until it is ready, `doc` at 53 ultralight in secondary; waiting or downloading, the picture at 55% opacity under a 40 media status control; the picture and button change on `Motion.gentle`; on launch, the whole file starts scaled so its picture is the source's height (at most 1), the picture's middle on the source's middle, and slides on the send animation's slide timing while it scales to 1 about the picture's middle, rises and fades in on its rise timing; no fill is drawn |
| Media status control | over a photo or video not on the device, and a video on it: one 52 glass circle (44 on a stack card under 100 wide, 40 over a file's icon), interactive (lighting up under a press) only while it takes taps and not on a card of a folded stack, since interactive glass also lights up for presses around it; the circle keeps its size at any text size, so its symbol is a fixed 0.4 of the circle's size, semibold, and its spinner stays at the large text size that stays in place; it holds `arrow.down` while waiting, with the size only as its VoiceOver value, a regular spinner tinted `.primary` like the arrow while downloading, and `play.fill` (nudged 2 right to look centered) on a video on the device; it takes taps only while waiting (never disabled, which dimmed the spinner), so a tap on the play symbol reaches the bubble and opens the video; the contents fade into each other on `Motion.gentle`; an unavailable file, photo or video shows `icloud.slash` in the same circle, which takes taps (the rest of the message doesn't) and shows an alert “<Noun> Unavailable” (Photo, Video, Voice Message, File) with “This <noun> is no longer available.” and “OK”; VoiceOver label “Unavailable” |
| Status badge (`MessageStatusBadge`) | passed to `MessageRow` as `status`; `MessageStatusBadge.status(for:)` gives a failed message `.failed` (the only status); an overlay beside the message's outline (a file's picture, not its name), 8 from its edge on the side away from the sender (left of yours, right of theirs), centered on its height, in the space the opposite inset keeps, so the bubble's size and the row's height never change; symbol `exclamationmark.circle.fill`, palette rendering, white mark on system red; 24 at the default text size, scaled like title2 (uncapped); tap area at least 44; comes and goes with an opacity transition on `Motion.gentle` (`Motion.reduced` with Reduce Motion); tapping opens a `confirmationDialog` from the badge with its title visible, “Message Not Sent”, message “It couldn't be delivered. You can try sending it again or delete it.”, buttons “Try Again” (retry) and “Delete” (destructive, stops a playing voice message first); VoiceOver label “Not sent”, hint “Shows options to try again or delete” |
| Message pills (`MessagePills`) | over the picture's top-leading corner, 8 in, 4 apart: a video's length (`m:ss`, or `h:mm:ss` from an hour), then the size (system file byte count) while the media is offered and not downloading; each caption semibold, monospaced digits, white, padding 8 × 4, capsule of black at 45% opacity (not glass), text size capped at accessibility 1; each pill fades in and out (opacity transition) on `Motion.gentle`, keyed by an id so any pill added later behaves the same; no hit testing, hidden from VoiceOver (the message reads “Video, 0:22” and “Not downloaded, 24 MB”) |
| Video (`MediaContent`) | as a photo, showing the preview frame blurred until the video is on the device, then its first frame (decoded with `AVAssetImageGenerator` at most 960 px, cached like photos) |
| Video compression | `AVAssetExportPreset1280x720` (H.264, no upscaling) to MP4, `metadataItemFilter` `.forSharing()`, `shouldOptimizeForNetworkUse`, time range exactly the source's duration; first frame at most 512 px, upright, made into a preview like a photo's; duration = source seconds rounded, at least 1; a 22.5 s, 734×1298 screen recording came out 724×1280, 70 KB; named `VID_<yyyyMMdd_HHmmss>[_<n>].mp4` |
| Photo compression | long side at most 2048 px, JPEG quality 0.8, upright, metadata dropped; preview JPEG quality 0.6 at the largest of 256, 192, 128, 96 px whose data URI is at most 14,000 characters (SimpleX's limit); a detailed sample photo came to 1.34 MB, a noisy test image to 888 KB |
| Leaving the app | `beginBackgroundTask` named “Finish transfers” on every move to the background; the engine is suspended (`/_app suspend 0`, store closed) once no upload or download is pending or the task expires (iOS gives about 30 s), and the task ends after the store is closed; returning to the app ends the wait |
| Auto-download limits | photos up to 2 MB (2,097,152 bytes), videos up to 10 MB (10,485,760 bytes) and voice messages up to 5 MB (5,242,880 bytes, more than the longest) download on arrival, each file once per run; larger ones wait for a tap |
| Voice page permission line | subheadline, secondary, centered, at least 44 tall, at most 2 lines, scaling down to 0.5 to fit them; undetermined “Allow the microphone to send voice messages” (taps `AVAudioApplication.requestRecordPermission`), denied “Turn on the microphone in Settings to send voice messages” (opens `UIApplication.openSettingsURLString`) |
| Voice page listening | `VoiceListener.shared`: `AVAudioEngine` input tap of a tenth of a second, converted to 16 kHz mono Float32; runs while the page shows (the footer's mode is voice, or the bar's content offset is past 1.5 page widths, more than half the voice page in view) and the scene is active, and stops when either ends; every start and stop drops what was heard; stopping pauses the engine (keeping its hardware) rather than stopping it; the room closing or disappearing (a full-screen cover) and the scene moving to the background reset the engine before the session is deactivated; on the session's system deactivation (`didBecomeInactiveNotification`, source `.system`) it drops what was heard and resets the engine, and starts again on `resumptionRecommendationNotification` or the page's next start; pauses, keeping what was heard, while a voice message plays; resets and starts again on `AVAudioEngineConfigurationChange`; a start that can't activate the session or start the engine leaves it stopped until the next start |
| Voice capture (`VoiceCapture`) | sound is a chunk with RMS ≥ 0.0079 (−42 dBFS); before the first sound only the last 1 s is kept; at most 300 s kept, the lead-in included: silence past that cuts the trailing pause back to 1 s after the last sound, sound past it is cut off; full once the last sound reaches 300 s, after which nothing is added; sent: from the lead-in to 1 s after the last sound; length sent as whole seconds, rounded, at least 1 |
| Voice wave (`VoiceWave`) | no glass behind it; 44 tall, the field's width, lines inset 18 each side; level = (dBFS + 60) / 50 clamped to 0…1, rising at once and halving every tenth of a second, followed with `Motion.gentle`; three 2-wide round-capped strokes of 64 segments, each a horizontal gradient: blue → indigo → purple at 0.95, indigo → purple → blue at 0.6, purple → blue at 0.4; heights 1, 0.7, 0.45 of (half the height − 2); each point is sin²(πx) × (0.14 × sin(2π·a·x + s·t) + 0.86 × level × sin(2π·b·x + r·t)) with drift a = 1.1, 1.6, 2.1 cycles at s = 0.9, −0.7, 1.2 rad/s and sound b = 1.6, 2.3, 3.2 cycles at r = 3.2, −4.1, 5.0 rad/s; the timeline runs only while the page shows; Reduce Motion: the first line only, at t = 0 |
| Voice Send button | as the composer's: 44 accent-tinted interactive glass circle with `arrow.up`, 8 from the wave, the page's only glass; it scales in from 0.5 with a fade and back out on `Motion.spring` (a fade with Reduce Motion), since there is no field glass to morph from; shown while sound has been heard; launches the message with `.fadeIn` from its frame, corner radius 22; after each tap it stays hidden until the recording is written, and for at least 1 s from the tap, even while sound goes on |
| Voice recording file | AAC (`kAudioFormatMPEG4AAC`) in M4A, 16 kHz mono, 32,000 bit/s, written with `AVAudioFile` from Float32; written to a temporary file, then moved (a retry copies the failed message's file) into its own folder in the engine's files folder as `voice_yyyyMMdd_HHmmss.m4a` before the message shows; a recording that can't be moved is removed and its message shows failed, with nothing to retry; sent as `{"type":"voice","text":"","duration":<s>}` with `fileSource.filePath` |
| Audio session (`VoiceSession`) | one setup for listening and playing: `.playAndRecord`, `.default`, `[.defaultToSpeaker, .allowBluetoothA2DP]` (not mixable, so it pauses other apps' audio); activated on a serial `.userInitiated` queue (`VoiceAudioQueue`) before the first listen or play, in order with the microphone's start and stop; stays active until the room closes or disappears (a full-screen cover) or the scene moves to the background, which stop the voice message, reset the engine and deactivate with `.notifyOthersOnDeactivation`; a system deactivation marks it inactive so the next use activates it again; playback starts after the activation queued before it |
| Voice button (`VoiceButton`) | a 32 circle symbol (scaled with body), hierarchical rendering in the bubble's text color: `play.circle.fill` / `pause.circle.fill`, `arrow.down.circle.fill` while offered; a regular spinner (white in your bubbles) in its place while downloading; unavailable, `icloud.slash` at 0.42 of the circle, semibold, on a circle of the text color at 25% opacity (the shade of the circle symbols' background); symbol to symbol with `.symbolEffect(.replace)`, to or from the spinner the new one fades in and the old one goes at once (`.asymmetric(insertion: .opacity, removal: .identity)`), both on `Motion.gentle`; tapping an unavailable voice message's bubble shows the same unavailable alert as the media status control |
| Voice bubble (`VoiceContent`) | insets 8 top, leading, bottom and 14 trailing; spacing 10; the status button above; waveform ideally 96 wide plus 100 per minute up to 196, at least 40 when the bubble is narrower, 24 tall (scaled with body), drawn in one `Canvas` (`VoiceBars`): as many bars as fit, 3 wide 2 apart, at least 3 tall, from 48 RMS levels read with `AVAudioFile` a second at a time (scaled to the loudest, then square-rooted), each bar the loudest level in its equal stretch of the 48 (bar i covers levels ⌊i·48/n⌋ up to ⌊(i+1)·48/n⌋, at least one), resting at 0.15 until read, the real ones cross-fading in on `Motion.gentle`; levels are read when the bubble appears (`.task`), not while rows are measured, and kept by file for the run (`VoiceWaveforms`), an unreadable file as empty; played bars opaque, the rest 0.45; length caption monospaced digits at 0.8 opacity, never wrapping, counting down while playing as the length minus whole seconds played; tapping the bubble (or VoiceOver's activation) toggles `VoicePlayer` (`AVAudioPlayer`, one at a time, elapsed polled 30 times a second in the run loop's common modes, so it moves while scrolling), tapping the waveform seeks to that fraction while that message is the player's current one (playing or paused part way), and otherwise toggles it like the bubble (plays from the start), once the recording is on the device; the player pauses on a system deactivation and on `routeChangeNotification` with reason `.oldDeviceUnavailable` (headphones unplugged or disconnected), shows as paused if the session can't activate or `play()` fails, and stops on a decode error |

## Haptics

| Moment | iOS | Android equivalent |
| --- | --- | --- |
| Tapping Add | soft impact, intensity 0.65 | `HapticFeedbackConstants.CONFIRM` or a light `EFFECT_TICK` |
| Scroll tick on Home | selection changed | `HapticFeedbackConstants.SEGMENT_FREQUENT_TICK` or `CLOCK_TICK` |
| Holding to start editing Home | medium impact | `HapticFeedbackConstants.LONG_PRESS` |

No other action plays a haptic.

## Engine contract

Hivee runs the SimpleX chat core **7.1.0.9** (source `ffcc2258cc28755ac6e2f5eeea588e6fc9139680`), sending text commands and reading JSON replies and events. SimpleX's own Android app drives the same Haskell core through JNI with the same command strings, so an Android build of the same version speaks the same dialect. Rooms on different platforms can talk to each other as long as both use compatible engine versions.

The prebuilt libraries are patched to use Hivee's notification server, `ntf://jgKTK1R8plDHd_yQqrsC22J81Vz2j23ZALXT8BB-HaA=@smp.interslavic.space:5225`, in place of SimpleX's `ntf3.simplex.im` and `ntf4.simplex.im`, so another platform's build has to point at it the same way. That server pushes with Hivee's Apple key, for the app ID `com.midnightcat.hivee` and team `BZH8KWWH32`.

### Profile

On first launch, when no profile exists:

```
/_create user {"pastTimestamp":false,"profile":{"displayName":"Hivee<10 hex>","fullName":""}}
```

The display name is "Hivee" plus the first 10 hex characters of a random UUID without dashes, for example `Hivee3f9a1c02be`. The other person's engine can see it. Then `/_start main=on snd_files=off`, which must reply `chatStarted` or `chatRunning`.

### Invite link

```
hivee://invite?link=<engine link>
```

Opening a link first looks for a saved room with the same engine link, or one already joining it, and opens that room instead. Otherwise a new room opens at once and joins in the background (see the table below). Any failure removes the room and shows the join alert.

The engine link is UTF-8 bytes in URL-safe base64 (`-` and `_`), with the `=` padding removed. Decoders add the padding back and refuse any other characters, any path, or a query with more than the one `link` item. The shared engine link is the invitation's short link when the engine made one, otherwise its full link.

### Commands and what they must return

| Purpose | Command | Expected reply |
| --- | --- | --- |
| Active profile | `/u` | profile with `userId`, `displayName` |
| Create invite | `/_connect <userId> incognito=off` | `invitation`: `connection.pccConnId`, `connLinkInvitation.connFullLink`, `connShortLink` |
| Check a link (only links not starting `simplex:/invitation#`) | `/_connect plan <userId> <link>` | `connectionPlan`: `connLink.connFullLink` and `connShortLink`; `invitationLink.invitationLinkPlan` holding `ownLink`, `known` or `connecting` fails the join, anything else proceeds |
| Join | `/_connect <userId> incognito=off <full> [<short>]` | `sentConfirmation` or `sentInvitation` with `connection.pccConnId` |
| Catch up | `/_get chats <userId> pcc=on` | `apiChats`: per chat, `chatInfo` (`direct` → `contact`) and `chatStats.unreadCount` |
| Send | `/_send @<contactId> json [{"mentions":{},"msgContent":{"text":"…","type":"text"}}]` | `newChatItems` |
| Send with a link preview | `/_send @<contactId> json [{"mentions":{},"msgContent":{"preview":{"description":"","image":"data:image/jpg;base64,<preview>","title":"<title>","uri":"<the link, with https://>"},"text":"…","type":"link"}}]`; `image` is `""` when the page has no picture; if the engine answers with an error reply (rejected), the plain Send command is run instead; any other failure marks the message failed | `newChatItems` |
| Send files | `/_send @<contactId> json [{"fileSource":{"filePath":"<name>"},"mentions":{},"msgContent":{"text":"","type":"file"}}, …]`, one entry per file, `<UUID>/<name>` inside the files folder | `newChatItems`, one item per file in order |
| Send photos | `/_send @<contactId> json [{"fileSource":{"filePath":"<UUID>/IMG_<yyyyMMdd_HHmmss>[_<n>].jpg"},"mentions":{},"msgContent":{"image":"data:image/jpg;base64,<preview>","text":"","type":"image"}}, …]`, one entry per photo | `newChatItems`, one item per photo in order; a received photo is `msgContent.type` `"image"` with `image` a data URI (any image type is read) and the item's `file` as for files |
| Send videos | as photos, with `"type":"video"`, the first frame as `image`, and `"duration":<whole seconds>`; file `<UUID>/VID_<yyyyMMdd_HHmmss>[_<n>].mp4` | `newChatItems`; a received video is `msgContent.type` `"video"` with `image` and `duration` (both needed to show it) and the item's `file` |
| Send a voice message | `/_send @<contactId> json [{"fileSource":{"filePath":"<UUID>/voice_<yyyyMMdd_HHmmss>.m4a"},"msgContent":{"type":"voice","text":"","duration":<whole seconds>},"mentions":{}}]` | `newChatItems`; a received voice message is `msgContent.type` `"voice"` with `duration` and its file; one without `duration` is not shown |
| Download a file | `/freceive <fileId> approved_relays=on encrypt=off` | `rcvFileAccepted` with the item |
| History | `/_get chat @<contactId> count=200` | `apiChat`: `chat.chatItems` |
| Mark read | `/_read chat items @<contactId> <id>,<id>`, listing every message of the room seen here that the engine has not confirmed; sent when a message is seen and after each history load | `itemsReadForChat` confirms them; anything else leaves them to be sent again |
| Delete message here | `/_delete item @<contactId> <id>,<id> internal` | `chatItemsDeleted` |
| Clear room here | `/_clear chat @<contactId>`: deletes every item and its files on this device, keeping the contact | `chatCleared` |
| Delete unused invite | `/_delete :<connectionId>` | `contactConnectionDeleted` |
| Delete room | `/_delete @<contactId> full notify=on` (ready) or `notify=off` (otherwise) | `contactDeleted` |
| Register for notifications | `/_ntf register <apns_dev\|apns_prod> <token hex, lowercase> INSTANT` | `ntfTokenStatus`: `status` |
| Confirm the server's code | `/_ntf verify <apns_dev\|apns_prod> <token hex> <nonce> <verification>` | `cmdOk` |
| Saved notification token | `/_ntf get` | `ntfToken`: `status`, `ntfServer`, `token` (`{"pushProvider":"apns_dev","token":"<hex>"}`), `ntfMode` |
| Notifications turned off | `/_ntf delete <apns_dev\|apns_prod> <token hex>`, the token read back from `/_ntf get` | `cmdOk` |
| Extension start | `/_start main=off snd_files=off`, later `/_app activate restore=off` | `chatStarted` or `chatRunning`; `cmdOk` |
| Push connections | `/_ntf conns <nonce> <message>` from the push's `notificationData` | `ntfConns`: per entry `agentConnId`, `agentDbQueueId`, `connEntity` (`rcvDirectMsgConnection.contact.contactId`), `expectedMsg_` (`msgId`, `msgTs`) |
| Fetch pushed messages | `/_ntf conn messages <agentConnId>:<agentDbQueueId>:<msgTs>,…` with `msgTs` exactly as received | `connNtfMessages`: `receivedMsgs`, each `info` with `ntfMsgInfo` (a message is coming: the oldest waiting, `ntfMsgInfo.msgId`) or empty, or `error`; the content arrives as `newChatItems`, then `ntfMessage` with `ntfMessage.msgId` |
| Extension suspend | `/_app suspend 1`, then the store is closed | `cmdOk`, later event `chatSuspended` |

JSON is written with sorted keys. A chat item is a text message when its `content` is tagged `sndMsgContent` (outgoing) or `rcvMsgContent` (incoming), with `msgContent.type` `"text"`, and `meta.itemDeleted` is absent. With `msgContent.type` `"link"` it is a text message that came with a link preview: `msgContent.preview` holds `uri`, `title`, `description` and `image` (a data URI, as a photo's preview; empty or unreadable means no picture), all written by the sender's app (Hivee's own description is always empty); a link message whose `preview` is missing or has no `uri` is shown as its text alone. With `msgContent.type` `"file"` it is a file message, which also needs the item's `file` (`fileId`, `fileName`, `fileSize`, `fileStatus`, and `fileSource.filePath` once there is a copy here); its text is not shown. Its id is `meta.itemId` and its time is `meta.itemTs`. It counts as failed when `meta.itemStatus` is tagged `sndError` or `sndErrorAuth`, or its file's status is `sndError`, `sndCancelled` or `invalid`. Any other item whose `meta.itemStatus` is tagged `rcvNew` is a hidden unread item: it is marked read with the Mark read command when an event or a history load brings it, before the counts are read again.

Notification token statuses are `NEW`, `REGISTERED` (sent, waiting for the code), `CONFIRMED`, `ACTIVE` (the server pushes), `EXPIRED` and `INVALID` with an optional reason after a comma (`INVALID,BAD`, `INVALID,TOPIC`, `INVALID,EXPIRED`, `INVALID,UNREGISTERED`). The server's verification push is `{"aps":{"content-available":1},"notificationData":{"nonce":"…","verification":"…"}}`, sent at priority 5. A message push is `mutable-content` with the alert text “Encrypted message or another app event”, category `NTF_CAT_CHECK_MESSAGE`, and `notificationData` holding `nonce` and the encrypted `message`. Every tagged object the engine writes (a sum type such as `connEntity` or each of `receivedMsgs`) has an `_owsf` key next to the key naming its case; readers skip it.

The extension's notification: title `<emoji> <room name>` (or “Hivee”), body the previews of the newest 4 messages on separate lines (the text; otherwise “Voice message”, “Photo”, “Video” or the file name), `threadIdentifier` and `userInfo.roomID` the room's UUID, `badge` the shared total plus the messages shown, default sound, interruption level active. Fallback: “New message”, no sound, passive. A notification for something already seen also has `userInfo.seen` true and no badge, and is removed 0.5 s after delivery.

Timings: 25 s to read a push; up to 8 s waiting for the app to let go of its engine (checked every 200 ms), none when the app is on screen; the app checks for the database every 50 ms while the extension finishes its step; suspending waits up to 2 s for `chatSuspended`; unread messages up to 2 minutes old count for a late push; a tapped room opens 50 ms after Home jumps to it.

Notification `userInfo` keys: `roomID` (the room's UUID), `seen` (remove when Hivee becomes active, or 0.5 s after delivery for a push about something already seen), `itemIDs` (the engine item ids shown). App Group shared defaults (`group.com.midnightcat.hivee`): `engine.app.onScreen` (the scene is active), `notifications.badge`. Lock files in the engine's folder: `database.lock` and `app.lock`. Darwin notification `com.midnightcat.hivee.extension-waiting`.

Development tokens (`apns_dev`) come from simulators and from device builds whose provisioning profile has `aps-environment` `development`; everything else registers as `apns_prod`.

### Events

| Event | Effect |
| --- | --- |
| `contactConnecting`, `contactSndReady` | catch up |
| `contactConnected` | room becomes ready (never undoes `left`), then catch up |
| `contactDeletedByContact` | room becomes left |
| `newChatItems`, `chatItemsStatusesUpdated`, `chatItemUpdated` | messages added or updated, matched by contact id and `user.userId` |
| `chatItemsDeleted` | each `chatItemDeletions[].deletedChatItem` (`chatInfo.direct.contact.contactId`, `chatItem.meta.itemId`) leaves its room; unread ones (`itemStatus` `rcvNew`) are marked read; notifications listing them are removed |
| `sndFileCompleteXFTP`, `sndFileError`, `sndFileWarning`, `sndFileRcvCancelled`, `rcvFileAccepted`, `rcvFileStart`, `rcvFileComplete`, `rcvFileError`, `rcvFileWarning`, `rcvFileSndCancelled` | the file's message updated, from `chatItem` or `chatItem_` |

### File statuses

| `file.fileStatus` tag | Bubble |
| --- | --- |
| `sndStored`, `sndTransfer`, `sndWarning` | document symbol (uploading, shown as ready) |
| `sndComplete` | symbol, tap opens |
| `sndError`, `sndCancelled`, `invalid` | symbol, failed (red, Retry) |
| `rcvInvitation` | `arrow.down.circle.fill`, tap downloads |
| `rcvAccepted`, `rcvTransfer`, `rcvWarning` | spinner (downloading) |
| `rcvComplete` | symbol, tap opens |
| anything else (`rcvCancelled`, `rcvAborted`, `rcvError`) | symbol, not tappable |

Files are copied into the engine's files folder (`MessagingEngine/Files` in the shared App Group container) each in a folder of its own named with a random UUID, keeping the picked name (`<UUID>/<name>`, which is the `filePath` sent). Empty folders there are removed after a message or room deletion and at launch, except ones made in the last 60 seconds. A pick sends at most 5 files; files over 1 GB (1024³ bytes, the engine's limit without a badge) are dropped with one alert. Files stay on the file servers about 48 hours.

### How the engine behaves

What the engine does that the commands above don't show, and how Hivee works with it. Any build on this engine version meets the same behavior.

**Notification server**
- The engine has its notification servers compiled in and no command to change them, and SimpleX's servers push with SimpleX's own push credentials, which can't be used for another app.
- Hivee's setup overwrites both server addresses in the two `libHSsimplex-chat` libraries with Hivee's server. Each address is a zero-terminated string, so the shorter one is padded with zero bytes and no sizes or offsets change.
- Both slots get the same address, because an empty one fails to parse. A new address has to fit in the shorter slot's 129 bytes.

**Starting and suspending**
- A new profile is created only when none exists.
- Engine work waits up to 10 s for the engine to be running before it fails.
- Suspending (`/_app suspend 0`) stops uploads and downloads mid-file, and `/_app activate` resumes them. A suspend with a grace period only lets the chunk in flight finish.
- So when the user leaves the app, the engine keeps running while any transfer is pending: files still being copied or waiting for the engine, files uploading, and downloads accepted or in progress. It suspends once none are left, or when the system ends the background time. A download accepted before the sender's upload finished also counts as pending.

**Two engines, one database**
- Two engines open on the same database would both receive messages. So the app's engine and the notification process's take turns, using two exclusive file locks (`flock`) in the engine's folder, which the system frees when the process holding one ends:
  - `database.lock` is held by whichever side has the database open, from before opening it until after closing it.
  - `app.lock` is held by the app from asking for its engine until the engine is suspended. The app takes `app.lock`, then waits for `database.lock`, and lets go in the reverse order. It lets go only once the store is closed; a store that couldn't be closed keeps both, and the system ending the suspended app frees them.
  - The notification process doesn't start while `app.lock` is held: it returns at once if the app is also on screen, and otherwise asks the app to let go and waits for it. It then takes `database.lock` without waiting, checks `app.lock` once more, and checks it again between steps, stopping when the app wants its engine.
  - Neither lock may be held while the system suspends a process, which ends a process that suspends holding a lock in a shared container.
- The notification process's engine starts with `main=off`, so it subscribes to nothing. It never creates a database key or a profile.
- For each push it runs `/_ntf conns`, then `/_ntf conn messages`, and reads events until `ntfMessage` marks the expected message processed. The relay hands out the oldest waiting message first; when `ntfMsgInfo.msgId` isn't the expected one, the connection is fetched again once that message's `ntfMessage` arrives, up to 5 times per push, after which the expected message is left on the relay for the app (as a failed fetch). Then it suspends with `/_app suspend 1`, waiting for `chatSuspended` so the acknowledgements go out.
- The fetch has three outcomes per connection: a message is coming, the queue is empty, or `error`.
  - An error keeps the quiet fallback notification, because the message may still be on the relay.
  - An empty queue means the app already took the message.
  - A push whose `/_ntf conns` reply names no expected message keeps the quiet fallback, since nothing tells whether it was seen.

**Push registration**
- The push token and the server's verification code are sent once the engine is running. The engine stores the token and its status itself, and registering again on later launches is harmless.
- Registration follows the system permission, checked on every engine start: allowed registers, not yet asked asks once, and denied deletes the token, read back from `/_ntf get`, so the server forgets the device.

**Connections**
- Joining only progresses while the creator's app is in the foreground.
- The deletion message is sent only for a ready, active contact. The receiving engine keeps the contact, marks it deleted and emits `contactDeletedByContact`.
- The catch-up also runs while any room is ready, so a deletion missed while offline still gets marked.

**Messages and unread counts**
- Only `sndError` (and the deprecated `sndErrorAuth`) mean a send failed. The engine retries `sndWarning` itself.
- The unread count includes every received item still `rcvNew`, not only the messages a room shows: decryption errors, deleted and unsupported items too. Each such hidden item is marked read when an event or a history load brings it, or its room's badge would stay at 1 for good.
- The engine marks a deleted item rather than removing it, and keeps counting it as unread. A deletion therefore marks the item read, and history loads drop items the engine still lists as deleted.
- The engine never makes a read item unread again, so a message read on either side stays read, even if a history or an event (each `rcvFile…` event carries the whole item) made before the read still lists it `rcvNew`. A message read here that a later history still lists `rcvNew` is sent to the engine again, and is left out of the room's count until the engine confirms it.
- A received message arrives as its own `newChatItems` event with one item, even when it shared a relay message with others. The items of one pick therefore arrive one by one, not together, and each shows as it arrives.
- A message deleted while it is still sending has no item id yet. Once the engine stores it, it is deleted on this device.
- Overlapping history requests for one room can return out of order. Each room has at most one load running, and a request made meanwhile runs once more after it.
- Clearing is one `/_clear chat` call. A message that arrives during the call may be deleted by the engine while still on screen, so the history and the unread counts are read again afterwards.

**Files**
- The engine names a sent file after the last part of its path, which is why each file gets its own folder.
- It deletes a file but not its folder.
- Deleting a message deletes its file, so retrying a failed file first copies it to a new name.
- A failed message the engine never stored has its copy removed by Hivee, since the engine never knew about it.
- A download can be requested before the sender's upload has finished; the engine starts it when the file's description arrives. `approved_relays=on` is needed because the sender picks the file servers.
- Files are stored unencrypted (`encrypt=off`) so the system can open them.
- A refused download puts the file back to offered, so each file is requested at most once per run.
- If a received file's copy goes missing from the files folder, the engine doesn't notice: the item stays `rcvComplete`, and `/freceive` only accepts files never asked for. Such a file shows as unavailable and can't be downloaded again.
- The engine reuses a deleted received file's name, so anything cached for a file is keyed by its file id as well as its path.
- The pinned library doesn't export the engine's own image-resizing functions, so Hivee compresses photos itself. A received photo's size is read from its preview, so the bubble has its final size before the photo downloads.
- Videos can't stream: the file is encrypted as one stream with a single authentication tag at its end, which is checked before anything is decrypted.
- Voice messages are ordinary files. The waveform isn't part of the protocol, so each side draws it from the audio, and the recording format matches SimpleX's apps so voice plays both ways.

## Saved rooms

`rooms.json` is a JSON array of records. Records are decoded one at a time, and invalid ones or repeated ids are skipped:

```json
[{
  "room": {
    "id": "UUID",
    "createdAt": 785000000.0,
    "name": "Misty Speakeasy",
    "emoji": "🦊",
    "paletteIndex": 4,
    "background": "emoji | color | overlay"
  },
  "connection": {
    "userID": 1,
    "connectionID": 12,
    "contactID": 7,
    "link": "the engine link",
    "isCreator": true,
    "stage": "invited | connecting | ready | left"
  },
  "cell": { "q": 1, "r": -1 }
}]
```

`createdAt` is seconds since 2001-01-01 UTC (Apple's reference date). `connection`, `contactID`, `cell` and `background` may be missing; a missing or unrecognized `background` means `emoji`. `cell` is the room's honeycomb cell in axial coordinates, written with every save from the layout on screen. Saved files don't move between platforms, so another platform only needs this shape for fixtures or if it wants to read an exported file.

## Platform-specific pieces

Some parts of Hivee are built from iOS system features. This is what each one does, so another platform can reproduce the effect with its own tools.

| iOS feature | What it does in Hivee | Closest equivalent elsewhere |
| --- | --- | --- |
| Liquid Glass | Controls float over content as translucent, blurred surfaces that pick up the colors beneath them. Glass shapes that sit close together merge and flow into each other, as when the send button grows out of the composer field. Room bubbles, backgrounds and messages are never glass. | Android: a translucent blurred surface (`RenderEffect` blur, or Material 3 surfaces with tonal elevation) for the same controls, plus a shared-bounds animation where one shape grows out of another |
| Zoom navigation transition | Opening a room grows the screen out of the tapped bubble; going back shrinks it into the bubble, which stays on Home as the landing spot. The edit sheet grows out of the room-name pill the same way. | Compose shared-element transitions (`sharedBounds`) from the bubble to the screen and from the pill to the sheet |
| Sheet with medium and large heights | The room edit sheet opens at half height and can be dragged to full height; its form scrolls. | `ModalBottomSheet` with partial and full expansion |
| System share button | Opens the system share sheet with the Hivee link. | `Intent.ACTION_SEND` with a chooser |
| Custom URL scheme | `hivee://invite` links open Hivee, and only Hivee claims this scheme. | An intent filter for the `hivee` scheme, `invite` host |
| Link detection | The system finds web and email addresses in a message's text, with or without a scheme, leaving trailing punctuation out. | Android: `Linkify` or `PatternsCompat.WEB_URL` and `EMAIL_ADDRESS` |
| In-app Safari view | A tapped web link opens in the system's browser view over the room (`SFSafariViewController`), presented as a page sheet rather than its default full-screen slide from the side, with its own close button and a swipe down to close; the app can't read what is browsed, and its cookies are apart from the system browser's. A link an installed app claims opens in that app instead (opening with universal links only, first). | Android: Chrome Custom Tabs, as a bottom sheet (partial custom tab) where available; app links open their app by default |
| Private web request | A sent message's link preview is read with an ephemeral `URLSession`: no cookies, credentials or cache are sent, accepted or kept, and a delegate refuses redirects that leave `https`. | Android: `OkHttp` with no `CookieJar`, no cache and `followSslRedirects(false)`-style redirect checks |
| Haptics | See [Haptics](#haptics). | `HapticFeedbackConstants` |
| App Group | The engine's folder (`MessagingEngine`) and the saved rooms (`Hivee/rooms.json`) live in the container of the App Group `group.com.midnightcat.hivee`, so the notification extension can open them too. Earlier builds kept both in the app's own Application Support; the first launch with the group moves each folder over once. | On Android one app process and its services share the app's private storage, so nothing extra is needed |
| Keychain and file protection | The engine database key lives in the Keychain, in the keychain access group `<team ID>.com.midnightcat.hivee` that the notification extension lists too, available after the first unlock and never leaving the device. Saved files are encrypted until the first unlock after a restart. The data folders are excluded from backups. | Android Keystore for the key, with storage readable only after the first unlock (credential-encrypted storage); app-private files under `noBackupFilesDir`, or excluded from Auto Backup |
| Dynamic Type, Reduce Motion, VoiceOver | Text follows the system size. Reduce Motion turns movement into short fades. VoiceOver labels and hints are listed in the specs. | Font scale, the "Remove animations" setting (animator duration scale 0), TalkBack with the same labels as `contentDescription` and `stateDescription` |
| VoiceOver custom rotor | Home's “Rooms” rotor steps through every room in ring order and brings each bubble to the middle, since edge rooms are hidden from VoiceOver. | Custom accessibility actions or a traversal order with scroll-into-view |
| Push notifications | The device registers an Apple push token with Hivee's notification server through the engine; the server answers with a silent push carrying a code, which confirms it. The app has the Push Notifications entitlement (`aps-environment`) and the remote-notification background mode. | Firebase Cloud Messaging on Android, with the notification server sending through it instead of Apple |
| Notification Service Extension | A separate small program in the app that iOS runs for each message push, with about 30 seconds and little memory, to replace the push's placeholder with the room and the message before it shows. It shares the database through the App Group and takes turns with the app. | On Android the app's own messaging service receives the push and posts the notification itself; no separate process or handoff is needed |
| App icon badge | The icon shows the unread total, set by the app and counted up by the extension. | A launcher badge from the notification count (`setNumber`), where the launcher supports it |
| Single window | Hivee runs in one window on iPad (`UIApplicationSupportsMultipleScenes` false), so Home's state is never shared between windows. | One activity, no multi-window |
| System emoji keyboard layout | The edit sheet's emoji picker mirrors the iOS emoji keyboard: categories in Unicode order, five rows. | The same layout drawn with the platform's emoji font; which emoji show depends on the font's Unicode version |
