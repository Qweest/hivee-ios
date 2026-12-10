# Chat room

The chat room is the screen a room opens into from Home. It gives each room its own space, dressed in the room's color and emoji. The room shows its invite link, as a QR code and a share button, until someone joins; then both people wait for the connection, and once the room is ready they exchange [messages](messages.md). The user can clear its messages once it has connected, and delete the room at any time.

## Opening a room

Tapping a room bubble on Home opens its chat room. The room grows out of the tapped bubble with the system's zoom transition, filling the screen. Going back reverses it: the room shrinks back into the same bubble on Home.

Going back works with the back button or the system's back gestures, and follows the same zoom back into the bubble.

Rooms that are too small and faded at the edge of Home cannot be tapped until the user pans them closer. Starting a pan on a room cancels the tap, so scrolling Home never opens a room by accident. Opening a room has no haptic.

## Appearance

### Background

The whole screen is filled with the room's color, the same color as its bubble on Home. The room's emoji is scattered across it in three sizes, mostly small, some medium and a few large, each tilted at a random angle either way. The emojis are spread evenly and sparsely, with plenty of open color between them, no overlaps and no clumps or empty patches, yet in no rows or columns, so the pattern looks hand-placed rather than lined up. The emojis are partly transparent so they read as a backdrop, and they have depth, like a camera's focus: the small ones look far away, most blurred and faintest; the medium ones a little sharper; and the large ones look near, only slightly soft and the most visible. Near emojis are drawn over far ones where they meet. Once the room is connected and a conversation sits in front, the whole emoji backdrop goes slightly further out of focus and steps back a little, the emojis drawing in toward the middle and growing smaller, so the messages stand out; the near emojis still read as closest. With the Overlay background it steps back without going further out of focus (see [Editing the room](#editing-the-room)). The backdrop extends a little past the screen's edges, so stepping back never uncovers an empty edge, and the room's color stays put. When the other person connects while the room is open, the backdrop eases back and out of focus as the conversation appears; with Reduce Motion it only goes out of focus, without stepping back; a room that is already connected opens with it.

Each room has its own scatter. It stays the same every time that room is opened at the same screen size; rotating the device or resizing the window rearranges it to fit. The background continues under the status bar and home indicator.

### Header

The header floats over the background:

- **Left:** the system back button, which returns to Home.
- **Center:** the room's name on a Liquid Glass pill, followed by a small chevron in a circle, so it reads as something to tap. Long names are shortened with an ellipsis rather than wrapping. Tapping it opens [Editing the room](#editing-the-room).
- **Right:** an options button showing three dots, which opens the room menu.

The buttons and the name pill use Liquid Glass.

## Editing the room

Tapping the name pill opens **Edit Room**, a half-height sheet that can be pulled up to nearly full height and that the pill itself turns into: the pill leaves the header and grows into the sheet, and on closing the sheet shrinks back into the pill's place (with Reduce Motion, the standard sheet slide). It has a close button in its top corner and no Save button. Its form has two sections, as in Settings: **Name**, holding just the name field, and **Appearance**, with an Emoji row, a Color row and a Background row, each with its title on the left and its value on the right (the Emoji and Color rows highlighting while pressed as rows do in Settings): every change shows at once on the room behind it, on its bubble on Home, and in the header, and is kept on the device: it is written to storage once edits pause for a moment (a name is typed letter by letter), and at the latest when the app goes to the background.

- **Name:** a standard text field holding the room's name, filling its row; a tap anywhere in the row starts editing. The keyboard does not open by itself. It has the system clear button while editing. Spaces and new lines at either end are left out, and names stop at 40 characters: typing or pasting past that adds nothing (a paste keeps what fits), without the extra letters ever showing. A name needs at least one character: while the field is empty or holds only spaces, the room goes back to the name it had when the sheet opened, which the empty field shows in gray, and the field shows that name again the next time the sheet opens. Names may repeat other rooms' names.
- **Emoji:** “Emoji”, then the room's emoji on the right, drawn well above the row's text size and about as large as the Color row's dot, so the two rows look alike; both grow with the text size, and neither makes its row taller. Tapping it opens every emoji beneath it, inside the same section, the way the Color row opens its colors, and closes whatever else was open (the keyboard or the colors): the rows below make room on the shared spring, and if the emoji would reach past the bottom of the sheet the form scrolls up so they show in full. The emoji are laid out as on the emoji keyboard: a grid five rows high that scrolls sideways, sorted into Smileys & People, Animals & Nature, Food & Drink, Activities, Travel & Places, Objects, Symbols and Flags, in that order, in their default (yellow) look. The current category's name sits above the grid and changes as it scrolls, and a bar of category symbols underneath highlights the current one in the accent color; tapping a symbol highlights it at once and slides the grid to that category, its first emoji at the left margin (or, for the last categories, as far as the grid goes), without the highlight passing through the categories on the way. Each category ends with a blank column before the next. The picker opens on the room's emoji, ringed, a couple of columns in. Tapping an emoji makes it the room's emoji at once (the emojis scattered across the room's background and its bubble on Home change with it) and the picker stays open, the ring moving to it; tapping Emoji again closes it. The emoji keep their size at every text size.
- **Color:** “Color”, then the room's color as a dot about the size of the Emoji row's emoji, and its name (Coral, Peach, Sand, Olive, Sage, Mint, Teal, Sky, Periwinkle, Lavender, Rose or Slate). Tapping it opens the twelve room colors beneath it, inside the same section, the way Calendar's date rows open a calendar: the rows and section below make room on the shared spring, and the color's name turns the accent color while the colors show. The colors are circles spread evenly across the row, the way Reminders shows list colors: all twelve in one line where they fit (iPad, landscape), otherwise two lines of six, or lines of four or three on a narrower screen, in palette order from warm to cool with Slate last. Each looks as it does in the current light or dark appearance, with a faint outline so the room's own color still shows on the sheet; the room's color has a ring around it. Tapping one applies it at once (the room's background fades to it, and the emojis stay where they are) and the colors stay open. If the open colors would reach past the bottom of the sheet, the form scrolls up on the same spring so they show in full, while the sheet keeps its height; tapping Color again closes it, and so do opening the emoji and starting to edit the name. The dot has a faint outline so it shows on the sheet, which takes on the room's color.
- **Background:** the last row, below the Color row and its colors, with a standard three-part segmented control on its right: **Emoji**, **Color** and **Overlay**. Where the row is too narrow for both, such as at the larger text sizes, the control moves under the title and spans the row. Every room starts on Emoji.
  - **Emoji:** the room's color with its emoji scattered across it.
  - **Color:** only the room's color. The emoji still shows on the room's bubble on Home and in its header.
  - **Overlay:** the emoji picture under a layer of solid black (in dark mode) or solid white (in light mode). The layer is at half strength at the very top of the screen and becomes fully solid 40% of the way down. Under the emojis the room's color itself turns black or white too, a little higher (a fifth of the way down). So the room's color glows only behind the header, a few faded emojis show there and just below it (a little sharper than on the other backgrounds, since the conversation needs no extra softening there), the lowest of them on black or white, and the rest of the conversation sits on plain black or white.

  Picking another one changes the background at once on the gentle animation: the emojis fade out or back in exactly where they were, and the overlay fades in or out. Picking leaves any open picker as it is.

Rooms have no photo; a room is shown by its emoji and color. Editing is local: the other person's room keeps its own name, emoji and color.

## Invite link

Each room has its own one-time invite link. One person can join the room with it, as described in [Joining from a link](#joining-from-a-link).

### Creating the link

The first time a room is opened, the app asks the messaging engine to create the invitation. While it does, a small round Liquid Glass bubble in the middle of the screen shows a system spinner, with no text. VoiceOver announces it as “Creating invite link”.

When the link is ready:

- The spinner bubble fades out.
- At the same time, the QR code in its own glass card fades in, with the **Share invitation** button right under it as a separate glass button.

Nothing grows or moves: the card and button fade in already at their final size and place, centered on the screen. Reduce Motion uses the same short fades.

Creating the link usually takes a moment, so the spinner is often only visible during the zoom into the room.

### Opening the room again

The link is saved with the room. Every later open shows the same QR code and share button straight away, with no spinner and no animation.

### When creating the link fails

If the link cannot be created (for example without an internet connection, or when the messaging engine is not ready within about ten seconds), the room closes, zooming back into its bubble on Home, and an alert appears: “Couldn’t Create Invite Link” with the message “Check your internet connection, then open “Room name” again to try again.” and an **OK** button.

Nothing is saved for a failed attempt, so the next open tries again with the spinner. Leaving the room before the link is ready is not a failure: there is no alert, and the link keeps being created and is saved for the next open.

### QR code and sharing

The QR code is black on a white rounded plate inside the glass card, so it scans well over any room color and in dark appearance. It encodes the same link the share button shares.

The card and the button sit in the middle of the room, in the same place as the spinner bubble, which sits underneath them. Changing between the spinner and the invite is a cross-fade in place: neither moves the other. When they do not fit, as in landscape on a phone or with very large text, the room scrolls so the share button can always be reached.

**Share invitation** is the system share button: a Liquid Glass capsule with a share icon and a white label, tinted with the app's accent color (currently the system blue, until Hivee has its own accent color). It opens the system share sheet with the link. The link is a Hivee link that carries the messaging engine's invitation inside it. It opens Hivee when tapped on a device with Hivee installed, and joins the room there.

### Behind the scenes

The messaging engine creates the one-time invitation with the device's messaging profile, using a public relay server, and returns its short link. Hivee wraps that link in its own link and saves it with the room on the device, so it survives restarts.

## Someone joins

When the other person opens the link, the creator's room changes on its own, whether it is open or not:

1. **Connecting:** the QR card and share button fade out and the same round glass spinner fades in, with no text. VoiceOver announces it as “Connecting”. The link is used up at this point.
2. **Ready:** once the connection is complete, the spinner fades out and the message composer slides up from the bottom of the screen with a spring; see [Composer](#composer).

The room remembers its stage, so reopening it later shows the spinner or the ready room with its composer, not the old QR code.

## Composer

A ready room shows its [messages](messages.md) over the background, with a composer pinned to the bottom of the screen, just above the home indicator, or above the keyboard while typing. The messages scroll softly under it, the way they do under the header; the fade starts a little above the field, leaving more space above it than below it.

The composer is a native text field with the placeholder “Message”, on a rounded Liquid Glass shape that spans the width of the screen. There is nothing to its left. The placeholder disappears the moment the first character is typed. Return adds a new line rather than sending. The field grows with the text up to about five lines, then scrolls; long text scrolls right up to the field's rounded edge rather than stopping short of it, and it follows new text as it is typed. Tapping anywhere on the field, including its padding, starts typing. The keyboard stays open after sending. To close it, tap anywhere in the room above the composer (on the background or a message), or drag the messages down: the keyboard follows the finger and closes or springs back when it is let go, as in Messages. Tapping a message still opens its long-press menu as usual, and leaving the room also closes the keyboard. Selecting text works as in any system text field: the selection handles stay inside the field, and a handle whose text has scrolled out of view is hidden until it scrolls back.

### Modes

The bottom bar has three pages side by side, one showing at a time: attachments on the left, the composer in the middle, and voice messages on the right. A room always opens on the composer. Dragging sideways anywhere on the bar, including over the message field and the send button, moves between them, and the bar snaps to whole pages like the Home Screen. Small system page dots under the bar show which page is showing. Tapping them moves one page toward the side tapped, and sliding a finger along them moves through the pages, as with page dots elsewhere in iOS. Only the dots themselves respond: a tap beside them, in the rest of the strip under the bar, does nothing.

The attachments page has three Liquid Glass buttons as tall as the send button, sharing the width of the bar equally so all three are the same size: **Camera**, **Gallery** and **Files**, each a capsule with its symbol and name in slightly smaller text than messages. When the names do not fit, at larger text sizes or on narrow screens, they become round buttons with just the symbol. They respond to touch like the rest of the glass. **Files** opens the file picker and sends what is picked; see [Files](messages.md#files). **Gallery** opens the photo picker and sends the photos and videos picked; see [Photos](messages.md#photos) and [Videos](messages.md#videos). **Camera** opens the camera to take a photo or video and send it; see [Camera](messages.md#camera). The voice page records voice messages; see [Voice page](#voice-page).

Moving away from the composer while typing closes the keyboard and keeps the draft; coming back shows the draft without reopening the keyboard, and tapping the field types again. The other pages share the bar's height and line up with the bottom of the composer, so the bar does not change height while moving between them.

On wide screens, such as the iPhone Duo opened, iPad and iPhone in landscape, the bar still spans the screen and can be swiped anywhere across it, but each page's controls (the message field, the attachment buttons) stop growing at the same width as the widest message and stay centered. On iPhones in portrait they use the full width. The controls and the page dots stay clear of the screen's edges that hold system things, such as the Dynamic Island in landscape or the status bar column at the side of the iPhone Duo's screens, and are centered in the space left.

Rotating the device, or opening and closing the iPhone Duo, keeps the bar on the page it was showing, lined up, and keeps a conversation that was at its end at its end, with the newest message just above the bar.

### Voice page

The voice page listens whenever it is showing and Hivee is the active app, with no button to start. During a swipe toward it, it starts once more than half of the page is in view, so words spoken while swiping in are kept; a swipe that turns back before then never starts it. Picking it with the page dots, or with VoiceOver, starts it at once, while the bar slides over. The first time it listens after the room opens or Hivee comes back to the screen, it takes a moment (about a second) to start hearing, because that is when Hivee takes over the phone's sound: music or other audio playing in another app pauses. Playing a voice message takes the sound over the same way, and listening after that starts at once. From then on, coming back to the page starts hearing almost at once. Hivee lets go of the sound when the room closes, when something covers it (a file opened full screen), and when Hivee leaves the screen, so the other app can go on. Without the microphone it shows small gray text instead, in at most two lines (smaller at the largest text sizes, so the bar keeps its height): “Allow the microphone to send voice messages”, which asks for it when tapped, or, once the microphone has been turned off for Hivee, “Turn on the microphone in Settings to send voice messages”, which opens Settings. The camera can ask for the microphone first, for videos; the page then starts listening straight away.

While it listens, a wave sits where the message field would be, with no glass around it: three thin overlapping lines across the field, shaded from blue to purple, fainter one after another, tallest in the middle and flat at the ends. In a quiet room they drift slowly in shallow curves; any sound, speech or not, makes them swell and move faster, their height following how loud it is. There is no timer. iOS shows its orange microphone dot while the page listens.

As soon as something louder than a quiet room has been heard, the round **Send** button, the same as for typed text, grows in at the right on the shared spring, and the wave makes room for it. Sending sends what was heard as a voice message, without the silence before the first sound or after the last: a second is kept at each end, and pauses in between stay as they are, unless a pause would carry the message past five minutes, in which case it is shortened, so a page left listening in silence never runs out of time. The message starts at the Send button, as text starts at the field. Listening then starts over, so the button goes away until there is new sound, and for at least a second even in a loud place, so it can't be tapped again and again. Once the message would reach five minutes, its first second included, it stops adding to it, the wave settles to its quiet drift and Send stays until it is used.

Leaving the page, closing the room, something covering the room, leaving the app, pulling down Control Center or Notification Center, opening the app switcher, or a phone call drops what was heard, and the page starts fresh when it shows again; after a call or another app's sound, it starts listening again on its own once the system allows. While a voice message plays, the page stops listening, keeping what it heard, so it doesn't record the message, and goes on afterwards.

Behind the scenes, what the page hears stays in the app's memory on the device and nothing is written until Send. Sending writes the recording, moves it into Hivee's private storage and hands it to the engine, which uploads it like a file; see [Voice messages](messages.md#voice-messages).

### Send button

As soon as the field holds something other than spaces and new lines, a round **Send** button with an upward arrow appears to the right of the field, in the app's accent color (currently system blue) with a white arrow, and the field narrows to make room. The button's glass buds out of the field's right edge, level with the field, and separates into the circle as it appears; as it goes, it fades and shrinks back into the field's edge while the field widens again. Clearing the field and tapping Send both remove it this way. After sending a message of several lines, the field shrinks back to one line smoothly, its bottom staying where it is while its top lowers, and the conversation above follows it.

Tapping **Send** sends the message, clears the field and removes the button; see [Messages](messages.md). Unsent text is not saved: the field is empty again whenever the room is reopened. Leaving the field (closing the keyboard) with nothing in it but spaces and new lines empties it, so it shrinks back to one line and shows the placeholder again; any other text stays.

### Animation

The bottom bar, which holds the composer, rises from below the bottom edge of the screen while growing from 40% of its size out of its bottom center, on a slightly slower version of the shared spring after a brief pause, whenever a ready room appears, both when it is opened (where it plays during the zoom) and when it becomes ready while open. Only its drawing moves, starting completely out of view: the bar keeps its place at the bottom all the time, whether shown or not, so the conversation above never moves when it appears or goes. It leaves the same way in reverse, sinking below the bottom edge while shrinking back to 40%. The bar moves as a whole, so anything shown in it moves together. The send button and the field's narrowing use the same spring. All of these become short fades with Reduce Motion.

## When the other person deletes the room

When the other person deletes a ready room, this room is marked as having no one else in it as soon as Hivee hears about it, whether it is open or not. Nothing changes on Home: there is no marker or alert.

### No composer, and “Left the room”

The composer goes away and nothing takes its place. Its space stays, so the conversation ends a composer's height above the bottom of the screen, as it did with the composer. It stays readable and ends with a small “Left the room” note, the same pill as the “New” marker: gray text on a slim, see-through capsule of white in light mode or black in dark mode, which shows on the room's color and blends into the overlay, centered after the last message. The room is deleted from the room menu, as any room is. The room remembers this, so it opens without a composer from then on, including after Hivee restarts. There is no way back to the composer: the room cannot be rejoined.

### Animation

If the room is open when the other person deletes it, the bar with the composer sinks below the bottom edge while shrinking away, the conversation stays where it is, and “Left the room” fades in after the last message; at or near the end of the conversation, it scrolls into view. Anything typed in the field is not sent and is gone the next time the room is opened, and the keyboard closes as the composer leaves. If the bar was on another page, it goes back to the composer as it leaves; on the voice page, listening stops and what was heard is dropped. When a room they already left is opened, the note is simply there. With Reduce Motion the composer fades out instead.

### Behind the scenes

The other person's device tells the messaging engine to delete the contact and notify this side, which it only does for a ready connection. This device's engine marks the contact as deleted but keeps it, and reports it with a live update; Hivee then saves the room's new stage. Because updates can be missed while Hivee is in the background, the catch-up whenever Hivee becomes active also re-reads ready rooms and marks any whose contact was deleted. Deleting the room afterwards removes the contact on this device without notifying anyone.

## Joining from a link

Tapping a Hivee invite link on a device with Hivee installed opens Hivee, after the system's own “Open in Hivee?” confirmation when the link comes from another app.

1. A new room bubble with a fresh random name, emoji and color pops out of Add on Home, and Home settles on it. Its appearance is independent of the creator's room.
2. A moment later the room zooms open out of that bubble, as if it had been tapped.
3. The room shows the round glass spinner, with no text, while the two devices connect. VoiceOver announces it as “Connecting”.
4. Once the connection is complete, the spinner fades out and the composer slides up; the room is ready.

This works whether Hivee was already running or the link launched it. On a cold launch the steps wait until the startup cover has lifted and Home's ripple has played; the new bubble pops in with the rest of the field rather than out of Add, then Home glides to it and the room zooms open.

Opening a link that this device already has a room for (its own invite, or a link it already joined with) glides Home to that room's bubble and opens it instead of creating a second one; if that room is already open, it stays as it is.

### When joining fails

If the link cannot be used (it was already used or deleted, it is not a room invitation, there is no internet connection, or the messaging engine is not ready within about ten seconds), the room closes, zooming back into its bubble, the bubble shrinks away, and an alert appears: “Couldn’t Join Room” with the message “The invitation may already have been used or deleted. Check your internet connection and ask for a new link.” and an **OK** button. If joining fails before the room has opened, the bubble shrinks away and the same alert appears; the room never opens. The room is removed from this device only.

Once the request has reached the creator's relay, there is no failure state: the spinner stays until the creator's app receives it, however long that takes.

### Behind the scenes

The joining device asks the messaging engine to resolve the short link and checks whether it is its own or already known, then sends its half of the connection to the creator's relay. The creator's app accepts it automatically when it receives it, which changes the creator's room to connecting; both rooms become ready when the engine reports the connection complete. Each room remembers its stage on the device.

Once notifications are allowed, messages arriving while Hivee is in the background or closed show as notifications, and tapping one opens its room (see [Notifications](notifications.md)); otherwise messages only move while Hivee is open on both devices. Whenever Hivee becomes active again, it re-reads the state of every unfinished connection, so a room never stays stuck on the spinner because an update arrived while it was in the background.

## Room menu and deleting a room

The options button opens a native menu. Once the room has connected, including after the other person has left, it starts with **Clear Messages**, shown in red with an eraser icon and dimmed while the room has no messages; see [Clearing messages](messages.md#clearing-messages). It always ends with **Delete Room**, shown in red with a minus in a circle, the sign Home's delete badges use.

In a room that has a conversation, whether connected or one the other person has left, choosing it asks first. The question comes out of the options button as a native confirmation, a small Liquid Glass panel pointing at the button: “Delete “Room name”?” with the message “This room will be removed from this device.” and a red **Delete** button. There is no Cancel button on iPhone; tapping anywhere outside the panel cancels, as the system does for confirmations shown from a button. A room that never connected, one still showing its invite or still connecting, is deleted straight away without asking, since it has no messages to lose.

- **Tapping outside** closes the panel and leaves the room open.
- **Delete**, or choosing Delete Room in a room that never connected, returns to Home straight away. Once the room has zoomed back into its bubble, that bubble shrinks in place and fades out, and then the rooms next to it slide in to close the gap.

The same rule and wording apply when a room is deleted from its button on Home while [editing rooms](home.md#editing-rooms), but there the question is a centered alert with **Cancel** and **Delete**: on Home it has no button to come out of and would float unattached over the bubbles. There the bubble shrinks away at once, with no zoom.

### Behind the scenes

Deleting is immediate. The room and its connection are removed from the saved room list as soon as the user deletes it, and saving finishes in the background; the room screen keeps showing the room while it zooms back, and the bubble's shrink and the gap closing on Home are only the visual follow-up. In the background the app also asks the messaging engine to delete the room's connection: its unused invitation, so its link stops working, or the contact once someone has joined. If the room is ready, the other person's device is told, and their room shows that no one else is in it; see [When the other person deletes the room](#when-the-other-person-deletes-the-room). A room that is still connecting, or one the other person has already left, is deleted without telling anyone. If the link is still being created, or a join is still being sent, it is deleted once it exists. If the engine cannot delete it, the deletion is reverted: the room returns to Home, keeping its link, and an alert says “Couldn’t Delete Room” with the message ““Room name” is back on Home. Try deleting it again.” There is no undo otherwise. If saving fails, the room stays deleted for the current session and the app tries saving again later; if the app ends before a later save succeeds, the room may return on the next launch.

## Appearance and accessibility variations

- **Dark appearance:** the room color becomes darker, matching its bubble on Home; the emojis keep their own colors.
- **Larger text:** the room name and the share button follow the system text size; the name is shortened if it no longer fits. The QR code and background emojis keep their sizes. The composer's text grows with the system text size, and so does its five-line limit. The “Left the room” note and the date and “New” pills grow with it too. In the edit sheet the room's emoji and color dot grow with the text and their rows grow with them; at the accessibility text sizes each row's value moves under its title, as in Settings, rather than squeezing beside it.
- **VoiceOver:** the room name is read as the screen's heading and a button, with the hint “Edits the room”; in the edit sheet the rows are read as “Name” with the room's name, “Emoji” with its emoji and the hint “Shows the emoji” (or “Hides the emoji”), and “Color” with the color's name and the hint “Shows the colors” (or “Hides the colors”); each emoji is read by its Unicode name (“baby chick”), each category symbol by its category's name and the category name above the grid as a heading, and each color circle by its name, the current emoji, category and color as selected. The spinner is announced as “Creating invite link” or “Connecting”, and the QR code as “Invite QR code”. The back button, “Share invitation”, the “Room Options” button, the menu, the confirmations and the alerts use standard system announcements. The background is decorative and is not read. The composer is a text field announced with its “Message” placeholder, and the send button as “Send”. The page dots are read as “Bar mode” with the current page (“Attachments”, “Message” or “Voice message”); swiping up or down on them moves to the next or previous page. On the voice page, the wave is read as “Listening”, with “Quiet” or “Sound heard”, the Send button as “Send voice message”, and the microphone line as a button with the hint “Asks for the microphone” or “Opens Settings”. The attachment buttons are read as “Camera”, “Gallery” and “Files”. The “Left the room” note is read as “The other person left the room”.
- **Reduce Motion:** the room opens and closes with the standard system navigation instead of zooming out of and back into its bubble; the invite link's fades are unchanged. The composer and its send button fade in and out instead of sliding and springing. The voice page's wave is a single still, shallow curve that rises and falls with the sound without drifting.

## Current limits

There are no members or room details yet; messages have their own limits, listed in [Messages](messages.md#current-limits). The joiner's room does not take the creator's name, emoji or color. There is no way to cancel a join that is waiting, other than deleting the room, and no failure state once a join has been sent. Connections only progress while Hivee is open on both devices. The link is one-time: it cannot be regenerated or revoked from the room, other than by deleting the room. Rooms have no photos, and edits stay on this device. The emoji picker has no search, no recently used emoji and no skin tones. A deleted room cannot be restored. When the microphone can't start, during a call for example, the voice page's wave keeps drifting with nothing to show that nothing is heard, until the system allows it again or the page shows again.

A room cannot be rejoined after either side deletes it. If a room is deleted while it is still connecting, the other side is not told, and its room keeps the spinner until its user deletes it. The other person deleting a room only reaches this device while Hivee is open, or at the next catch-up when it becomes active.

## Proposed changes

These are agreed directions, not current behavior.

### Notes room

A dedicated Notes room for notes to oneself: it never shows an invite and opens straight into the composer. Its notes stay on the device only and are never sent anywhere. There is one Notes room per device. How it is created and how it looks on Home is still open.

### Later

Inviting someone again into a room after the other person left, and group rooms, are for the future.
