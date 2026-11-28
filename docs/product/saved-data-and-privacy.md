# Saved data and privacy

Hivee keeps the user's rooms and messaging profile between app sessions. Room appearance belongs to the local user and is stored only on the device.

Saving happens without a separate screen. There is no save button, “Saved” indicator, or save-success animation. Changes appear on screen immediately, and saving them to the device finishes in the background shortly afterwards, without slowing the interface.

## What survives an app restart

| Information | What the user can expect |
| --- | --- |
| Messaging profile | The app reuses the saved profile instead of creating a new identity on every launch |
| Rooms | Saved rooms return to Home |
| Local room appearance | Each room's name, emoji and color are saved locally |
| Room places on Home | Where each room's bubble sits, saved each time rooms are added, removed or move, and as soon as a room is waiting to move next to Add, so Home opens with every room where the user would have seen it next |
| Room connections | Each room's invite link, once created, or the link it was joined with, and how far its connection has got (invited, connecting, ready, or left once the other person deleted it), are saved with the room |

These depend on saving succeeding and the local data still being available.

Hivee keeps the messaging data and the saved rooms in a storage area on the device that only Hivee and its own notification part can open, so notifications can read a new message and name its room. Builds from before this change kept the same data in Hivee's private storage; the first launch of a newer build moves it over once, in a moment, and everything is where it was. If moving ever fails, Hivee keeps using the old place and tries again on the next launch.

## What is not saved

- **Home position:** the scroll position is not restored; Home always opens on Add.
- **Navigation and temporary UI:** a fresh launch starts at Home; animation progress is not restored.

## What stays local

Room names, emojis and colors exist only on this device. There is no cloud service that synchronizes rooms across devices. A local room name such as “Quiet Garden” is separate from the messaging profile.

Creating a room's invite link and joining with one contact public relay servers through the messaging engine, and the link is only given to other people when the user shares it or shows its QR code. Joining shares the joining device's random messaging nickname with the creator; room names, emojis and colors are not shared.

Messages are stored by the messaging engine in its encrypted database on the device and are sent to the other person through the relay servers; Hivee keeps no separate copy. Deleting a message removes it from this device only; the other person keeps theirs.

## Behind the scenes: local storage

Room details are saved with iOS file protection, separately from the messaging engine's encrypted database. Like the engine's storage, they are kept out of device backups. The engine's encryption key is held in the device's secure credential storage, without a password-entry or key-management screen.

## Saving failures

When room details cannot be saved, the current session keeps its rooms as they are, including any additions or deletions. There is no save-error alert. The app tries again on the next save or when messaging becomes ready after activation. If the app ends before a later save succeeds, new rooms may not return and deleted rooms may come back.

## Damaged room details

If individual saved room records are invalid or duplicated, the app keeps the valid ones and discards the rest. One damaged record doesn't hide every valid room. If the room file cannot be read at all, Home starts empty. The unreadable file is copied aside first and is never overwritten, so no saved room is lost to a temporary read problem.

## Unavailable protected messaging data

If the app cannot access the key for an existing encrypted messaging database, it does not create a replacement key and overwrite the old database. A fresh launch stays behind its plain startup cover; see [startup failures](startup-and-recovery.md#failures-and-recovery). There is no recovery prompt or reset button.

## Backup, transfer, and deletion limits

There is no in-app export, import, cloud restore, device transfer or backup flow. A room can be deleted from its chat room's menu; deletion is permanent, with no undo or trash, and the deleted room is no longer saved. Room details and the engine's storage are both excluded from ordinary device backups, and the engine's key is tied to this device. Restoring a device backup or moving to another device therefore starts Hivee fresh: a new random profile and an empty Home. Rooms and the profile are always lost or kept together, so restored rooms never appear under a different identity. Device backups made with earlier versions of Hivee may still contain room details, and restoring one of those can still bring rooms back under a new profile. Reinstalling or moving to another device is not a supported restore path.
