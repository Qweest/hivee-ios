# Notifications

Hivee is being prepared to show a notification when a message arrives while the app is closed. The pieces are built in stages; only the first is in place, and only in development builds.

## Current behavior

### Release and TestFlight builds

Nothing changes: Hivee never asks for notification permission and shows no notifications. Messages only move while Hivee is open, as described in [Messages](messages.md).

### Development builds

On every launch, once the messaging engine is ready, Hivee asks for permission to show notifications with the system prompt (shown only the first time; the answer stays in Settings after that). Whatever the answer, it then registers the device with Hivee's notification server in the background:

1. The device gets a push address from Apple, and the messaging engine hands it to Hivee's notification server.
2. The server sends one silent push back to prove the address works. Hivee hands the code in it to the engine, and the device is registered.
3. From then on, the engine tells the relay servers that each room's messages should wake this device, and the notification server watches for them.

Nothing on screen shows any of this. Registering again on later launches only repeats what the server still needs.

When a message arrives for a registered device while Hivee is closed, the phone shows a notification that reads “Encrypted message or another app event”. That is the server's stand-in text: showing the room and the message needs the notification extension, which isn't built yet. This is why only development builds register.

### Privacy

The push carries no message, room or contact: only an encrypted pointer that the device alone can read. Apple sees only that a push went to the device. Hivee's notification server knows the device's push address and when messages arrive for it, but not their content or who they are from. The relay servers learn that a room has notifications on, not which device it belongs to.

## Known gaps

- The verification push is silent, and iOS only delivers silent pushes to apps on a real device. In the simulator the server's push arrives but never reaches Hivee, so registration stops at its first step.
- A verification push that arrives while Hivee is in the background is used the next time Hivee opens; if the app is closed before then, the next launch registers again and the server sends a new one.
- There is no setting to turn notifications off inside Hivee; the system Settings switch hides them but the device stays registered.

## Proposals

These are the next stages, in order:

- **Shared storage.** The messaging engine's data and the saved rooms move to a place the notification extension can read too.
- **Notification extension.** When a push arrives, a small part of Hivee wakes, fetches and decrypts the message from the relay, and shows it with the room's emoji and name. Tapping it opens the room.
- **Shipping it.** Choosing when to ask for permission, whether notifications show the message text or a short line, the app icon badge for unread messages, and a switch to turn notifications off.
