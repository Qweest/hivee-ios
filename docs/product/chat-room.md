# Chat room

A chat room keeps the same identity and background while it moves from invitation setup to an active conversation. The room can be opened before a partner connects.

[Messages](messages.md) describes the conversation contents. [Composer](composer.md) describes writing and sending.

## Appearance

The room's local color fills the screen. A soft, scattered pattern of its emoji sits behind the content. The pattern is blurred and decorative; messages, controls, and the room title remain sharp. The pattern stays stable during ordinary redraws rather than visibly jumping around.

The room name appears in a glass capsule in the native navigation bar. When the room has a photo, a larger circular avatar sits above and overlaps the name, with space reserved below the navigation bar. Without a photo, only the name capsule appears. The title currently has no tap action.

The native back control returns to Home. An ellipsis menu on the right side of the header offers **Delete** in both invitation and connected states.

## States

The room background and title remain visible through these states:

| State | What the user sees | Available action |
| --- | --- | --- |
| Preparing an invitation | A centered spinner in a round glass wrapper | Go back |
| Invitation ready | A QR card with a Share invitation button | Share the invitation or go back |
| Joining a partner | The same centered round loader | Go back |
| Joining failed | A generic alert over the loading room | Dismiss with OK or go back afterward |
| Connected, no messages | The room background and message composer | Write a message or go back |
| Connected, with messages | Conversation history and composer | Read, copy, write, send, or go back |

The composer is available only when the room is connected. There is no separate empty-conversation illustration or instruction text.

## Preparing and sharing an invitation

Opening a newly created room for the first time starts invitation preparation and shows the round loader. Add only saves the local bubble; unopened bubbles do not have engine invitations. The loader has no visible status text or retry button.

Once ready, the loader gives way to a QR card and the native Share invitation control. The invitation content sits centrally and can scroll if it does not fit on screen.

The QR has a white backing inside a softly rounded glass card. While the QR image is being prepared, a blurred placeholder occupies the same space. It sharpens into the real QR when ready, avoiding an abrupt empty-to-image change. If QR preparation cannot produce an image, the blurred placeholder remains.

Sharing opens the system share sheet. The invitation is one-time and intended for a direct conversation, not a group or reusable public contact address.

### Behind the scenes

On first opening, the app asks the messaging engine to prepare an invitation and saves it with the room. Later opens reuse that saved invitation or established connection. The shared Hivee link contains that invitation. A person opening it needs Hivee installed; there is no browser landing page to install or join from yet.

Shared links use `hivee://invite?link=…`, with the engine invitation encoded in Base64. Hivee decodes the parameter and asks the engine to resolve the invitation. There is no second readable web address inside the link for other apps to mistake for the shared Hivee link. Missing or undecodable parameters use the existing invitation failure behavior. Apps that do not recognize custom app links may still require copying the full link or using the QR code.

Sharing the invitation does not itself connect a partner. The room waits for the messaging engine to report connection progress.

If creating the invitation fails, the room continues showing its loader. It does not show an error alert or automatically resubmit the creation request.

## Joining and becoming connected

Opening a valid invitation takes the user to its room and shows the round loader while joining. If the app is still starting, it waits for the engine to become ready before processing the invitation.

When the connection is ready, invitation/loading content fades away and the conversation appears. The composer moves into place from below with a fade. The room's title and background do not get replaced by a different screen.

### Behind the scenes

The app validates the invitation, asks the engine to resolve and connect through it, and saves the room-to-connection mapping. Incoming connection updates move the room into its connected state.

Reopening an invitation already known to the app returns to the existing room. If the engine recognizes an existing contact, the app reuses that conversation rather than intentionally creating duplicate rooms.

Pending connections are checked for progress in the background while the app is running. Checking progress does not mean repeatedly resubmitting a failed join request.

## Joining errors

A failed join shows this native alert:

> **Couldn’t join chat**
>
> Couldn’t join this chat. Please try again later.

The only action is **OK**. Dismissing it leaves the room's loading presentation visible. There is no retry button, technical error detail, or automatic submission retry.

An invalid incoming invitation uses the same generic alert, but may be rejected before a room is created.

## Connected conversation and history

Once connected, the room displays the messages it currently has. It can initially look empty while saved history loads; there is no additional history spinner or skeleton.

After loading, a room with unread messages opens at a **New** divider above the first loaded unread message. Otherwise it opens at the bottom. The initial scroll is instant in both cases. Incoming unread messages become read individually as they enter view, so the badge can decrease before the user reaches the bottom. Opening does not mark unseen messages read.

The app loads recent history from the messaging engine and combines it with any messages arriving during that load. It should not duplicate a message or discard a new arrival because history finished loading later.

If history loading fails, existing messages stay visible. There is no history-error alert. Leaving and reopening the room allows another attempt.

## Leaving, returning, and recovery

### Deleting a room

Choosing **Delete** opens a native confirmation alert. Cancel keeps the room unchanged. Confirming immediately returns to Home and hides the room bubble. The app deletes its messaging connection in the background, then discards the saved appearance, local history and session draft once deletion succeeds. Deletion does not erase the other person's copy of the messages.

For a room still preparing its invitation, background deletion waits for preparation to finish so its connection can also be removed; returning to Home does not wait. Deleting an unused invitation invalidates it. If deletion fails, the same room bubble returns silently with its appearance and session draft preserved. There is no error alert and the room does not automatically reopen.

Behind the scenes, the app retains the room's mapping and conversation as rollback data until the messaging engine confirms removal of the contact or pending invitation. Background refresh and invitation updates must not make the hidden room reappear or open while deletion is pending. A refresh already underway must not restore a room from an older snapshot after deletion.

### Returning to an existing room

Leaving a room does not delete it or its messages. Returning during the same app session restores its current conversation and unfinished draft. After a full app restart, the room and message history return, but an unsent draft does not.

Room appearance is local: a partner may use a different name, emoji, photo, or color for the same conversation.

When the app returns to the foreground, it checks connections and refreshes conversation history as needed. The current UI stays visible rather than returning to the cold-start blank cover. A temporary connection problem does not automatically replace an established conversation with an error screen; sending may still fail and show its own alert.

If an existing contact is found to be missing, the room can enter the generic failure presentation. Saved room appearance alone is not proof that a partner is reachable.

## Appearance and accessibility variations

- **Dark appearance:** the room palette becomes darker and controls adapt. The QR backing stays white for readability.
- **Larger text:** the title and conversation text follow system text sizing. Photo headers grow with the title's text size. Invitation content can scroll; QR and loader sizes stay fixed.
- **VoiceOver:** the header identifies the room by name. Loading announces invitation preparation or connection, and the QR announces whether it is preparing or ready.
- **Reduce Motion:** connection changes use fades rather than composer travel. The QR becomes ready without the custom sharpening animation. The native spinner remains a spinner.
- **Older iOS:** material surfaces replace glass for the title, loader, and QR card, and Share uses the older native button treatment.

## Current limits

There is no room-details action, invitation retry UI, group conversation flow, shared room appearance, or dedicated offline banner. Background push notifications are not part of the current product behavior. Older-message pagination is described under [messages](messages.md).
