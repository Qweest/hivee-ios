# Messages

Messages are the conversation inside a connected [chat room](chat-room.md): plain text sent with the composer and received from the other person. They show over the room background, between the header and the composer.

## Appearance

Each message is a solid rounded bubble, not glass. The last message of each quick run from one sender has a small tail at its bottom corner on the sender's side: the side edge flares out into a soft point level with the bubble's bottom, and its underside curls back into the bottom edge. A run ends where the other person writes, where the same sender pauses for a minute or more, at a day's date, or at the newest message, so a burst of quick messages shows a single tail under its last one. When a quick follow-up arrives, the tail moves down to it at once, without animating. The tail reaches a little into the margin beside the bubble but never below it, so it takes no space of its own and nothing moves. It is part of the bubble's outline, so it travels with a message that is sent or pops in, takes the red wash of a failed message, and is part of the shape the long-press menu lifts.

- **Your messages** sit on the right, in the app's accent color (currently system blue) with white text.
- **The other person's messages** sit on the left, white with dark text in light appearance, and dark gray with light text in dark appearance.

Short messages are as wide as their text. Long ones wrap, keeping some space on the other side so each person's messages still line up on their own side, and on wide screens such as iPad they stop growing at a comfortable reading width. Messages from the same person sit close together when each follows the previous one within a minute, so a quick run reads as one thought however long it gets; after a pause of a minute or more the next one sits a little further down. The largest gap separates them when the sender changes, however quickly the reply comes. There are no avatars, names, timestamps or delivery marks; the day is shown above its first message (see [Days](#days)).

An empty conversation shows just the room background and the composer, with no hint text.

## Sending

Typing a message and tapping **Send** puts it at the bottom of the conversation at once and clears the field. The new message starts where the field is, at the field's size and already blue, just behind it (a long message starts at least as tall as its own text, so the text never sticks out; the extra height hangs below the field, behind the composer or keyboard), then rises into its place: upward with a slight spring, sideways without overshoot, while its shape eases to the bubble's size. The text keeps its final line breaks the whole way, so it never rewraps. The message's space in the conversation is there from the start, so nothing else moves apart from the usual scroll to the end. The message is sent in the background. Spaces and new lines around the text are left out. Tapping Send again while the button is still fading out after a send does nothing, so a quick double tap never sends an empty message. Typing that carries on right after Send stays in the field as the start of the next message, with the cursor after it.

A message that is still on its way looks the same as any other: the messaging engine keeps trying while the device is offline and sends it when it can. A message only changes when the engine gives up on it.

### A message that failed

A failed message stays where it is, and a red wash fades in over it from its bottom edge upward. The wash also covers the text, but lightly enough that the text stays readable. On the accent-colored bubble the red and blue blend into a purple tone.

## Files

Tapping **Files** on the bar's attachments page opens the system file picker, where several files can be picked at once. Each picked file is sent as its own message, in the order picked, and appears at the end of the conversation at once. At most five files are sent from one pick; any beyond the fifth are left out without a message. Files larger than 1 GB can't be sent: they are left out and one alert says “Some files weren't added” with “Files larger than 1 GB can't be sent.”, however many there were, while the others still send.

A file message is a bubble like any other, in the same colors and with the same tail, holding a row: a round document symbol, then the file's name with its extension (on up to two lines, shortened in the middle if longer) and, below it in smaller, dimmer text, its size as the system writes it (“3 MB”, “30 kB”).

- **Sending:** a file you send starts at the **Files** button, as a blue capsule of the button's size and shape just behind it, and grows into its bubble as it rises into place, the same way a typed message leaves the field. Its name, size and symbol fade in inside the growing shape, never sticking out of it. Several files from one pick leave one after another, a moment apart. It shows its document symbol from the start, with no spinner, while it goes up to the file servers in the background, the same way a text message looks sent while the engine delivers it. Once the engine has stored it, a moment after it appears, tapping it opens your copy. If sending fails, whether the engine refused it at once or the upload failed later, the message turns red like a failed text message, and Retry in its long-press menu sends the file again from this device's copy as a new message. If the engine refused it, deleting the failed message also removes this device's copy. If the engine stores fewer messages than were sent together, the ones it left out turn red.
- **Receiving:** a file from the other person appears at once with a round download arrow in place of the document symbol. Tapping it starts the download, and a spinner takes the arrow's place until it is on this device, when the document symbol grows in. Tapping it during the upload on the other side works too: the spinner shows until the upload has finished and the download is done.

### Opening and sharing

Tapping a file that is on this device (one you sent, or one you received once it has downloaded) opens it full screen in the system's Quick Look preview, with its standard animation. Quick Look shows PDFs, images, video and audio, text, iWork and Office documents and the contents of zip files; other files show their icon, name and size. Swiping sideways moves between the room's other files on this device, oldest first, and the list button shows them all. Quick Look's share button saves or sends the file elsewhere (Save to Files, AirDrop, other apps); swiping down or tapping the close button returns to the room.

The long-press menu of a file message has no Copy. For a file on this device it starts with **Share**, which opens the system share sheet for the file without opening it.

## Photos

Tapping **Gallery** on the bar's attachments page opens the system photo picker, showing photos and [videos](#videos), where up to five can be picked at once. Hivee needs no access to the photo library: it only gets the photos and videos picked. Each picked photo or video is sent as its own message, in the order picked. Gallery sends photos compressed, as most messengers do, so they are quick to send and receive; **Files** remains the way to send a photo's original. A photo is made no larger than 2048 pixels on its long side and saved as a JPEG, upright; HEIC and other formats become JPEG, a Live Photo sends its still image, an animation its first frame, and location and other details stored in the original are left out. Loading and compressing picked photos takes a moment (about a second for two photos in the simulator), after which they appear at the end of the conversation.

A photo message is a bubble like any other, in the same colors and with the same tail, holding the photo with a thin rim of the bubble's color all round, so it still reads as a message; the photo's corners follow the bubble's at the same distance. There is no name or size. The bubble keeps the photo's proportions, at most about two-thirds of a phone's width (260 points) and 320 points tall; a panorama or a long screenshot is cropped to at most three times as wide as tall or twice as tall as wide. Its size is right from the first frame, so nothing moves as it loads.

- **Sending:** each photo starts at the **Gallery** button, as a capsule of the button's size and shape just behind it, showing the photo, and grows into its bubble as it rises into place, like a sent file; several leave one after another, a moment apart. It shows sharp from the start, from Hivee's own copy. A failed photo turns red like any failed message, and Retry sends it again as a photo.
- **Receiving:** a photo from the other person shows at once as a blurred, low-resolution preview that comes inside the message, at its final size. A photo up to 2 MB (every photo Hivee sends) downloads on its own, once each time Hivee runs, with a spinner in a small round glass circle in the middle while it does; then the photo fades in over the preview. A larger photo (an original sent by someone using another SimpleX app, for example) shows a round glass download button in the middle instead, with just a down arrow; tapping the button, or anywhere on the photo, fades the arrow into a spinner in the same circle, which stays in place, and the photo fades in when it is on this device. If a small photo can't be downloaded on its own (it has expired, say), it shows the download button and waits for a tap rather than trying again by itself.
- **Opening:** tapping a photo on this device opens it in Quick Look, among the room's files, so swiping moves between photos and files alike. Its long-press menu has Share (which includes Save Image) and Delete.

## Videos

Videos are picked from **Gallery** together with photos. Each is sent compressed, as most messengers do: at most 1280 by 720 pixels (a smaller video keeps its size), as an MP4 arranged so it can start playing before all of it has been read, with location and other details from the original left out, and exactly as long as the original. Its first frame is sent inside the message as its preview, along with its length. Compressing takes a moment, longer for long videos, after which the video appears at the end of the conversation like a photo. **Files** remains the way to send a video's original.

A video message looks like a photo message: the same bubble, rim, corners and size rules, showing the video's first frame.

- **Sending:** each video starts at the **Gallery** button and grows into its bubble like a photo, showing its frame blurred at first and then sharp from Hivee's own copy, with a play symbol in a round glass circle in the middle. A failed video turns red like any failed message, and Retry sends it again as a video.
- **Receiving:** the blurred frame shows at once, at its final size. A video up to 10 MB downloads on its own, once each time Hivee runs, with the spinner in the glass circle while it does; a larger one shows the download button, and tapping it or anywhere on the video downloads it. A video has to be fully downloaded before it can play: the file servers only ever hold it encrypted as one piece, which can't be checked or opened until all of it has arrived. Once it is on this device the sharp first frame fades in and the circle shows the play symbol.
- **Opening:** tapping anywhere on a video on this device, the play symbol included, opens it in Quick Look, where it plays with the system's controls, among the room's files. Its long-press menu has Share and Delete.

## Long-press menu

Pressing and holding a message lifts it and opens the native menu:

- **Copy** puts the message's text on the clipboard.
- **Retry**, only on a failed message, removes it and sends its text again as a new message at the bottom.
- **Delete**, in red, removes the message without asking first. Once the menu has closed, the message slides out to its own side's edge while shrinking into its bottom corner, the reverse of a message popping in, and the messages around it close the gap; at the end of a long conversation the messages below stay where they are and the ones above slide down. It is removed from this device only: the other person keeps their copy. If the engine cannot delete it, the message comes back in its place.

Both your own and the other person's messages have Copy and Delete.

## Reading and scrolling

Opening a room shows its latest messages without scrolling through the conversation: when the history arrives a moment after the room opens, the list fills in already in place, with no scroll animation. A room with nothing unread opens at the newest message at the bottom. A room with unread messages opens where you left off: the first unread message sits a little above the composer, with what you had already seen above it, and pops into view together with the next one or two below it. Right above it, a small “New” pill, gray text a size below the messages' centered on a slim, slightly see-through capsule the color of the other person's bubbles, marks where the new messages start; it fades in as the room opens and stays there until the room is closed. VoiceOver reads it as “New messages”. When the first unread message is also the first of its day, its date already marks the spot and there is no “New” pill. The date pills and “Left the room” at the end of a conversation the other person has left use the same pill. Scrolling down, each further unread message pops in as soon as its top comes onto the screen (above the keyboard while it is open), one after another when several come into view together. That is usually behind the composer, where the pop-in shows through the frosted bar as a hint that there is more to scroll to; until then its place stays empty. When there is little above the first unread message, the room opens at the top, and all the unread messages that fit pop in one after another. The list scrolls natively, and messages pass softly under the header and the composer.

- **A new message from the other person** scrolls smoothly into view if you are at or near the bottom; if you have scrolled up to read, the list stays where you are.
- **A message you send** always scrolls the list smoothly to the bottom.

A short conversation starts at the top, under the header, and grows downward: a new message appears below the last one and nothing above it moves. Once the conversation reaches the composer, new messages scroll into view as described above. Tapping the status bar does not jump to the top of the conversation. The list bounces when dragged even when the conversation fits, so it can always be pulled to close the keyboard.

Opening the keyboard moves the conversation up with it, wherever you are reading: whatever sat just above the composer stays just above it, as in Messages. Closing it moves the conversation back down the same way. At the newest message, the newest message simply stays just above the composer as the keyboard opens and closes, and a short conversation that fits stays where it is. Closing the keyboard less than a keyboard's height above the newest message ends at the newest message, since the conversation cannot move down further than its end. Dragging the conversation down pulls the keyboard down with the finger, and the composer and the conversation follow it the whole way; letting go at the newest message leaves it just above the composer.

A new message from the other person pops into view the first time you see it: it slides in from the left, starting one bubble-width away at less than half its size, and grows out of its bottom-left corner into place with a slight springy overshoot. It does not fade. This happens to messages that were unread when the room opened and to ones that arrive while it is open, including the very first message in a new room, as soon as its top is on the screen; one that arrives while you are reading further up waits until you scroll down to it. Messages you had already seen, or brought in by a reload, simply appear, and a message never pops in twice. Your own messages start from the field instead, as described under Sending; a retried message appears in place. The message takes its place right away, so nothing around it moves while it pops in.

## Days

The first message of each day has the day above it, on the same pill as “New”: “Today”, “Yesterday”, the month and day for earlier days this year (“November 12”), and the full date for earlier years (“December 12, 2024”). The words and the order of the date follow the phone's language and region, so the same day reads “12 November” in the UK. Days are calendar days in the phone's time zone, by the time each message was written, so the very first message of a conversation always has one. An empty room has none.

Days already in the conversation when the room opens are simply there. When the first message of a new day arrives or is sent while the room is open, its “Today” fades in above it. In a room left open past midnight, the pills are renamed (“Today” becomes “Yesterday”, “Yesterday” becomes the date), and a change of time zone regroups the messages by their new days. VoiceOver reads each pill as its text.

## When the other person leaves

When the other person deletes the room, its conversation stays readable, ending with a small “Left the room” note, with no composer below it, until you delete the room too; see [When the other person deletes the room](chat-room.md#when-the-other-person-deletes-the-room).

## Behind the scenes

The messaging engine stores each conversation; Hivee does not keep its own copy. When a connected room opens, Hivee loads its latest 200 messages from the engine. While a room is open, new messages and changes to sent messages arrive as live updates. Whenever Hivee becomes active again, every room opened since launch reloads its latest messages, so nothing sent while the app was in the background is missed. A message never appears twice, and one you just sent keeps its place when the engine confirms it. Reloading never counts as new messages: if it brings in messages you had not seen, the room shows them at its end without a scroll animation. A message you delete stays gone even if a reload runs before the engine has finished deleting it.

The engine also keeps which messages from the other person are unread. Each one is marked read when it pops into view, whether it was unread when the room opened or arrived while it was open; Home shows the rest as a badge on each room's bubble. See [Unread messages](home.md#unread-messages).

Sending hands the text to the engine, which delivers it through the relay servers. A file is first copied into Hivee's own storage on the device, keeping its name, so sending a file with the same name again shows and delivers that same name. The engine uploads it, encrypted, to file servers; the message reaches the other person straight away, and their copy can download once the upload has finished. Downloaded files are kept in the same private storage, which isn't visible in the Files app or included in backups, and they are removed when the room is deleted. Deleting asks the engine to delete the message on this device only. Messages only move while Hivee is open on both devices: there is no background delivery or notifications yet.

## Appearance and accessibility variations

- **Dark appearance:** the other person's bubbles turn dark gray with light text; yours keep the accent color with white text.
- **Larger text:** message text grows and wraps into taller bubbles, with no line limit.
- **VoiceOver:** each message is read as one element: your messages as “You:” followed by the text, the other person's as the text alone. A photo is read as “Photo”, with the same values, and the hints “Downloads the photo” and “Opens the photo”; a video is read as “Video” and its length, such as “Video, 0:22”, with “video” in its hints; the download button inside it is read as “Download” with the photo's size as its value, and the spinner as “Downloading”. A file message is read as “File”, its name and size, with “Downloading”, “Not downloaded” or “Unavailable” as its value; a file ready to download is a button with the hint “Downloads the file”, and a file on this device is a button with the hint “Opens the file”. A failed message adds “Not sent”. The long-press menu is available through VoiceOver's actions.
- **Reduce Motion:** a sent message, file, photo or video appears in place without starting from the field or its button, a new message from the other person fades in without growing or sliding when first seen, a deleted message disappears at once, and the red wash on a failed message appears with a short plain fade; scrolling follows the system setting.

## Current limits

Messages are text, files, photos and videos. Voice messages aren't supported yet, and voice messages from the other person don't show. Photos and videos are sent compressed only from Gallery; a video plays only in Quick Look, not in its bubble, its bubble doesn't show its length, nothing shows while a video is being compressed, and a picked video that can't be compressed is left out without a message; the Camera button does nothing yet. Several photos from one pick are separate bubbles, not an album. Opening a file uses the standard animation, not a zoom out of its bubble. A file that is no longer on this device (after reinstalling, for example) does nothing when tapped. There is no upload or download progress beyond the spinner, a download can't be cancelled, and a file the other person can no longer download (files stay on the file servers for about two days) has no state of its own yet: it keeps its symbol. There are no read receipts or delivery marks, no marking messages unread, no reactions, replies, editing or deleting for both people, no timestamps or links that open, and no loading of messages older than the latest 200. Uploads and downloads only progress while Hivee is open. A message that is still sending cannot be cancelled. Retrying a failed message the engine never stored sends it again as a new message, and the failed one is removed.
