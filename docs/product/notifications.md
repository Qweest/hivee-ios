# Notifications

When a message arrives while Hivee is in the background or closed, the phone shows a notification with the room and the message, the app icon counts unread messages, and tapping a notification opens its room. It works the same in every build, TestFlight and the App Store included.

## Current behavior

### Turning on

Hivee asks for permission to show notifications once, with the system prompt, on its first launch, as soon as the messaging engine is ready. There is no screen of Hivee's own before the prompt.

Once notifications are allowed, Hivee registers the device with its notification server in the background:

1. The device gets a push address from Apple, and the messaging engine hands it to Hivee's notification server.
2. The server sends one silent push back to prove the address works. Hivee hands the code in it to the engine, and the device is registered.
3. From then on, the engine tells the relay servers that each room's messages should wake this device, and the notification server watches for them.

Nothing on screen shows any of this. Registering again on later launches only repeats what the server still needs. If the answer is “Don't Allow”, Hivee doesn't register and never asks again.

### Turning off

Notifications are turned off and on in the system Settings, under Hivee. Each time Hivee starts or comes back from the background it checks that setting. When notifications are off, it removes the device's registration from the messaging engine and from the notification server, so the server stops learning when messages arrive for this device. Turning them on again registers the device again the next time Hivee opens. The text of notifications follows the system's own preview setting (always, when unlocked, or never).

### What a notification shows

A push arrives only for a new message: text, photo, video, file or voice message. Delivery receipts, edits and the other person leaving never send one. The push itself carries nothing readable, so a small part of Hivee wakes up on the phone, fetches the message from the relay, decrypts it and builds the notification:

- **Title:** the room's emoji and name, as on Home, such as “🎰 Emerald Mainframe”.
- **Text:** the message; one that came with a link preview shows its text only. A photo, video or voice message without text reads “Photo”, “Video” or “Voice message”, and a file shows its name. When several messages come in one push, or older messages from the room were still waiting on the relay ahead of it, the newest few show on separate lines.
- **Sound** and lighting up the screen, as the system settings allow.
- Notifications from the same room are grouped together.

This usually takes about a second. If the message can't be read in time (no network, the relay not answering, a push that doesn't say which message it is for, or an error), the notification still arrives, quietly and without a sound: the room's name with “New message”, or “Hivee” with “New message” when even the room is unknown. A notification without a room can't open one, and it goes when Hivee is next opened. A notification for a message the other person later deletes is removed, so the text doesn't stay on the lock screen. Deleting a room removes all of its notifications.

### The app icon badge

The app icon shows how many messages from other people are unread across all rooms, the same unread messages that Home's bubbles count. Each notification adds its messages to the number while Hivee is in the background. When Hivee becomes active, the number is set again from what the messaging engine knows, and it goes down as unread messages are seen in their rooms.

### Tapping a notification

Tapping a notification opens its room, whether Hivee was in the background or closed. Home jumps straight to the room's bubble, without gliding, and the room zooms open from it at once. When the tap launches Hivee, the room opens as soon as Home appears from behind the startup cover, without waiting for Home's intro. The room then behaves exactly as if its bubble had been tapped: it opens at the first unread message with the “New” pill, and messages are marked read as they pop into view. If another room was open, the notification's room replaces it; if the same room was open, it stays. Going back zooms into the bubble on Home. With Reduce Motion, the room opens without the zoom, as rooms always do then.

### While Hivee is open

Notifications don't show while Hivee is on screen, since the room or Home already shows the message. Opening a room removes that room's notifications, and so does coming back to Hivee with the room still open.

A room opened as Hivee comes back from the background waits a moment for its latest messages before showing the list, so a message that arrived meanwhile is there to be marked “New”. A room that was left open on screen when Hivee went to the background shows such a message as if it had just arrived: it pops in, the room scrolls to it if you were at the end, and it is marked read. See [Reading and scrolling](messages.md#reading-and-scrolling).

### Taking turns with the app

The part that reads messages for notifications and Hivee itself never use the messaging engine at the same time. While Hivee is on screen, a notification doesn't wait for it at all, since Hivee already shows the message. While Hivee is in the background only to finish sending or downloading a file, a push makes it stop at once so the notification can be read; the transfer continues the next time Hivee is opened. When Hivee is just leaving the screen, the notification waits a few seconds for it. When Hivee comes back while a notification is being read, the notification stops after the step it is on and lets Hivee have the messages; Hivee waits for that step, which usually takes a moment and at most as long as the system gives a notification. A Hivee that was closed or crashed never holds anything up. If Hivee is still half-visible after a few seconds (the app switcher, Control Center or Notification Center over it), the notification arrives quietly as “New message”, since Hivee has the message but it may not have been seen.

Sometimes Hivee itself received the message just before going to the background, and there is nothing new left on the relay. If that message is still unread and arrived in the last couple of minutes, the notification shows it as usual. If it was already seen, the system still requires something to be shown, so a quiet notification is delivered and removed again straight away; Hivee also removes any left over when it becomes active.

### Shared storage

The messaging data and the saved rooms are kept where Hivee's notification part can read them too (see [Saved data and privacy](saved-data-and-privacy.md)). Nothing about this is visible: rooms, messages and the device's registration carry over unchanged.

### Privacy

The push carries no message, room or contact: only an encrypted pointer that the device alone can read. Apple sees only that a push went to the device. Hivee's notification server knows the device's push address and when messages arrive for it, but not their content or who they are from. The relay servers learn that a room has notifications on, not which device it belongs to. The message is fetched and decrypted on the phone, and the notification is built there.

## Known gaps

- The verification push is silent, and iOS only delivers silent pushes to apps on a real device. In the simulator the server's push arrives but never reaches Hivee, and the simulator never runs the part that reads messages, so notifications can only be tried on a device.
- A verification push that arrives while Hivee is in the background is used the next time Hivee opens; if the app is closed before then, the next launch registers again and the server sends a new one.
- There is no switch inside Hivee; notifications are turned off in the system Settings, and the device's registration is removed the next time Hivee opens rather than at once.
- A notification shows the message text, on the lock screen too, as far as the system's preview setting allows. There is no choice inside Hivee to show a short line instead.
- A message Hivee had already received and you had seen can, rarely, leave a quiet “New message” in Notification Center until Hivee is next opened, if the system stops the notification part before it removes it.

## Proposals

- **A choice inside Hivee** to show only “New message” instead of the text, for people who want less on the lock screen than the system setting allows.
