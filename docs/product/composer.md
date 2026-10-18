# Composer and sending

The composer is the message-writing area at the bottom of a connected [chat room](chat-room.md). It contains a multiline input and a send button that appears only when there is something to send.

## Appearance

The input is a softly rounded glass surface with native interactive glass feedback when touched. It shows **Message** as a placeholder when empty. The circular send button sits beside its lower edge, with a white upward arrow on blue-tinted glass.

The composer stays above the keyboard. There is no full-width opaque bar behind the input and button. On older iOS versions, the input uses a material surface and Send uses a solid blue circle.

## Writing a message

The input starts at one line and grows as the user writes, up to five visible lines. Beyond that, the text scrolls inside the input instead of continuing to take over the screen.

The user can write multiple lines, enter emoji, paste, select, and edit using native text controls. Return adds a new line; the arrow button sends. The editor is not replaced by a custom keyboard or custom selection controls.

Whitespace still counts as text for hiding the placeholder, but spaces and blank lines alone do not make a message sendable.

## Send-button visibility and animation

The send button appears when the draft contains at least one non-whitespace character. There is no waiting period or connection request before showing it.

On appearance, the button fades in and scales from zero to full size. The input narrows smoothly to make room. On disappearance, the button fades out and scales down to zero while the input expands again. The transition is brief and smooth, around 0.3 seconds.

The button appears in its own position. It does not stretch or morph out of the input's glass surface.

Changing one nonempty draft into another does not repeatedly replay the appearance animation. Deleting the last sendable character, clearing the input, or successfully sending an unchanged draft triggers the exit animation.

With Reduce Motion enabled, the button changes visibility without the scale movement or animated input resize.

## Sending

| State | What happens |
| --- | --- |
| Empty draft or only whitespace | Send is absent; nothing can be submitted |
| Draft contains a message | Send is visible and enabled |
| Send is in progress | Send is disabled to prevent another overlapping submission; the input stays editable |
| Send succeeds and the draft is unchanged | The message appears in history, the draft clears, and Send animates away |
| Send succeeds after the user has written a different draft | The sent message appears, but the new draft is kept |
| Send fails | The current draft stays available, Send becomes usable again, and an error alert appears |

The app removes leading and trailing whitespace when submitting a message, while keeping internal line breaks and emoji. If the user only changes the whitespace around the submitted text while it is sending, that draft can still clear on success because its actual message content is unchanged.

If the user empties the input during a send, the button disappears, but that action does not cancel the request already in progress.

### Behind the scenes

Tapping Send submits the captured message through the messaging engine for the room's connected partner. The app waits for a successful result before adding the message to the visible conversation and starting the separate [message-flight animation](messages.md#successful-send-animation).

A successful result means the engine accepted the send operation. It is not a claim that the partner has received or read it.

The app checks that messaging is available before sending. The button's visibility depends on the draft, so a temporary connection problem can still leave it looking available; the send attempt can then fail through the ordinary error path.

There is no automatic retry, optimistic pending bubble, or spinner replacing the arrow during a send.

## Send errors

A failed send shows a native alert titled **Message not sent**, with the error's description and one **OK** action.

Dismissing the alert leaves the current draft ready for editing or another manual send. It does not retry the message or add a failed-message bubble to history.

There is no separate retry action in the alert, success toast, or send-cancellation control.

## Drafts and navigation

Each room has its own unfinished draft. Leaving a room and returning during the same app session keeps that draft. Writing in one room does not change another room's text.

Drafts are not saved permanently and are not sent to the partner until Send is tapped. A full app restart loses unfinished drafts. Returning from the background without losing the app session does not intentionally clear them.

After a successful clear, the input returns to its initial empty position rather than staying scrolled into the previous long draft.

## Appearance and accessibility variations

- **Dark appearance:** input text, placeholder, and material adapt; the send arrow remains white against blue.
- **Larger text:** writing and arrow text sizing follow the system, the send control grows, and the input's visible lines grow with the font.
- **VoiceOver:** the input is labeled “Message” and the button “Send message.” Send is announced as disabled while a submission is in progress and is absent once its exit finishes.
- **Reduce Motion:** no send-button scaling or animated input resizing; the message itself also appears without a travelling copy.
- **Older iOS:** material and solid-color surfaces replace glass while keeping the same writing and sending behavior.

## Current limits

The composer is text-only. It has no attachment picker, voice recording, scheduling, typing indicator, character counter, or user-facing draft-saving setting. No composer-specific haptic is defined.
