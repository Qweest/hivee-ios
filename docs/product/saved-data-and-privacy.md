# Saved data and privacy

Hivee keeps the user's rooms, connections, profile, and message history between app sessions. Room appearance belongs to the local user; it is not automatically synchronized with a partner.

Most saving and recovery happens without a separate screen. There is no save button, “Saved” indicator, or save-success animation. The user sees the room or conversation they are using while the app manages its data in the background.

## What survives an app restart

| Information | What the user can expect |
| --- | --- |
| Messaging profile | The app reuses the saved profile instead of creating a different identity on every launch |
| Rooms | Saved rooms return to Home |
| Local room appearance | The room's name, emoji, color, and photo, when present, are saved locally |
| Connections and invitations | The app keeps the room's connection details so it can restore the conversation and recognize a previously opened invitation |
| Messages | The messaging engine stores conversation history; the app loads recent messages when needed |
| Unread messages | The engine preserves unread counts and read state so room badges return correctly after restart |

These expectations depend on saving successfully and the relevant local data still being available. Data that only remains in the current session after a save failure is not guaranteed to survive termination.

Restoring a room does not mean its partner is currently connected or reachable. Connection readiness is checked separately, as described in [startup and recovery](startup-and-recovery.md).

## What is not saved permanently

- **Unsent drafts:** each room keeps its draft during the current app session, including leaving and reopening the room. A full app restart does not restore unfinished text.
- **Navigation:** a fresh launch normally starts at Home rather than the last open room. Opening an invitation can route directly into its room.
- **Home position:** the exact scroll position and arrangement produced by adding rooms during the previous session are not restored. The app rebuilds the room field from saved rooms.
- **Reading position:** there is no saved per-room scroll offset that resumes the exact view after a full restart. Opening history starts at the first loaded unread message, or at the bottom when there are no loaded unread messages.
- **Temporary UI:** animation progress, the travelling send bubble, and loading-image preparation are not restored as saved user state.

Returning from another app while Hivee is still alive is different from a full restart. The current screen and draft can remain in that surviving session.

## What stays local

The room's name, emoji, photo, and color are the local user's way of recognizing a conversation. The partner does not automatically receive those choices and can have a different-looking room for the same connection.

The local room name is also separate from the messaging profile. A label such as “Quiet Garden” is not a promise that the partner sees that name as the user's identity.

Unfinished text is not submitted as a chat message merely because the user types it or leaves the room. The current app has no typing-preview or shared-draft feature. Tapping Send is what starts message submission.

There is no cloud service in the app that synchronizes local room appearance or drafts across the user's devices. A room photo stored in local appearance is not automatically sent as a chat attachment.

## What is shared

### Messages

Tapping Send submits the message through the messaging engine for the connected partner. A successful submission allows it to appear in the local conversation; it does not mean the partner has read it.

The engine handles the profile and connection information needed to communicate. This is separate from the local room appearance described above. Local-only room styling does not mean that messaging happens without exchanging connection information.

### Invitations

Share invitation opens the system share sheet. The selected destination receives the invitation the user chooses to share. Scanning the room's QR provides the same invitation purpose: allowing someone to join that one-time direct conversation.

The app retains invitation and connection details with the room so it can restore the mapping and recognize repeated links. Those details are not automatically discarded just because the room becomes connected.

An invitation is not a public link to browse the user's stored conversation history. It is used to establish or recognize the connection. Group invitations and reusable public contact addresses are not part of the current flow.

### Copying a message

Choosing Copy from a message's context menu places its full text on the system clipboard. That is an explicit way to move message content outside the chat, for example by pasting into another app.

There is no app-defined clipboard-expiration timer or automatic clearing action after Copy. Sharing and copying use native system controls; they are user actions rather than automatic sharing of every room or message.

## Behind the scenes: local storage

The app saves local room appearance and room-to-connection details separately from the engine's profile and message history. This separation matters when recovering data: a problem reading a room's color or name must not cause its conversation history to be deleted.

The messaging database is encrypted locally. Its key is held in the device's secure credential storage, without a password-entry or key-management screen in the current product. Local room appearance and connection records use iOS file protection; they are not stored inside that same encrypted messaging database.

Protecting those two kinds of storage is different from providing a user-controlled backup or a way to recover them on another device. The current app does not offer either flow.

## Saving failures

When local room details cannot be saved, the app keeps the current in-memory room and its details available. It does not immediately undo the room, delete messages, or show a separate save-error alert.

The app tries saving again when another save is needed or messaging becomes ready again after activation. The user does not have a manual Save or Retry save control.

If the app is terminated before a later save succeeds, the unsaved local changes may not return. An engine contact created in the meantime may still be recoverable, but its recovered room appearance can be different.

This behavior is separate from a message-send failure. A failed send keeps the draft and shows the [send-error alert](composer.md#send-errors); silently retaining local room metadata does not mean silently retrying a message submission.

## Damaged or missing room details

If individual saved room records are invalid or duplicated, the app keeps the valid records it can read and discards the invalid or repeated ones. One damaged room record should not hide every valid room.

If the appearance archive cannot be read at all, the app can rebuild rooms from contacts still present in the messaging engine. Recovered rooms receive fresh local appearance, so their name, emoji, color, or photo may not match what the user previously saw.

Recovery does not intentionally delete engine contacts or message history because local appearance failed. It also cannot recreate an original room photo or custom-looking local identity from information that is no longer available.

Unconnected rooms whose only saved details were lost may not be recoverable from engine contacts. Recovering established conversations is not a guarantee that every pending invitation or local appearance choice can be restored.

## Message-history availability

The app currently requests the most recent 1,000 history items for a conversation. This is a loading limit, not a rule that deletes older messages after the count is reached. There is no older-history pagination in the current UI.

Loading history combines saved messages with live arrivals rather than replacing everything the user has just received. Repeated copies of the same message should not create duplicate bubbles.

If history cannot load, messages already visible remain available and there is no history-error alert. Leaving and reopening the room allows another attempt. An empty-looking history during that failure does not by itself establish that stored messages were deleted.

## Unavailable protected messaging data

If the app cannot access the key needed for an existing encrypted messaging database, it does not intentionally create a replacement key and overwrite the old database to make startup appear successful.

The current user-facing result is the ordinary startup or reactivation failure behavior: a fresh launch stays behind its plain cover, while an already-started app keeps its current screen without restored messaging readiness. There is no recovery-password prompt, storage-reset button, or in-app repair wizard. See [startup failures](startup-and-recovery.md#failures-and-recovery).

## Backup, transfer, and deletion limits

The room header menu can delete one room, including its local history, draft, saved appearance, and messaging connection. This does not delete messages stored by the other person. See [room deletion](chat-room.md#deleting-a-room) for confirmation and failure behavior.

There is no in-app export/import, cloud restore, device-transfer, or backup-management flow. The engine's messaging storage is excluded from ordinary device backups, and its encryption key is tied to this device. Copying local room appearance alone would not restore a working messaging identity or conversation database elsewhere.

Reinstalling the app or moving to a different device should therefore not be described as a supported restore path. There is no current product promise that those actions recover the same rooms, identity, or messages.

The current UI has no individual message-delete, clear-history-only, or delete-all-data action. There is no app-defined disappearing-message timer or user-selectable retention policy. Local appearance recovery is not a substitute for deletion or backup.
