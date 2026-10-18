# Messages and history

Messages are the contents of a connected [chat room](chat-room.md). Each message is a simple text bubble. Invitation setup and connection loaders are room states, not special messages in the conversation.

## Appearance

Outgoing messages sit on the right, with white text on a blue background. Incoming messages sit on the left, with system-adaptive text on a neutral background.

Bubbles have soft rounded corners and no tails. They are solid surfaces, not glass. Short messages fit their text; long messages wrap while leaving space on the opposite side of the conversation. Multiline text and emoji remain part of the message.

Messages from the same person sit closer together. A larger gap separates messages when the sender changes. There are no individual avatars, date dividers, visible timestamps, unread markers, or delivery/read indicators.

A short conversation begins near the top of the available history area rather than being pushed down to the composer. An empty conversation simply shows the room background.

## Reading and scrolling

Messages are displayed from older to newer. Opening the history moves to its latest content.

| Situation | Expected response |
| --- | --- |
| A partner's message arrives while the user is near the latest messages | The history follows it into view |
| A partner's message arrives while the user is reading older messages | The app preserves that reading position rather than forcing a jump to the bottom |
| The user successfully sends a message | The history moves to the latest message, even if the user had scrolled up |
| The keyboard or composer changes height while the user is near the latest messages | The history follows the bottom so recent content remains accessible |
| The same height change happens while reading older messages | The app does not intentionally jump to the latest message |

The history scrolls natively. Dragging can dismiss the keyboard interactively. Newer iOS versions soften the top scroll edge beneath the navigation area.

## Copying

Long-pressing a message opens the native context menu with **Copy**. Copy places the full text on the system clipboard. The user can dismiss the menu normally without changing the message.

There is no separate text-selection mode, reply action, reaction picker, edit action, or delete action in the current message UI.

## Successful-send animation

After a message is successfully submitted, a temporary copy of its bubble travels from the input area into its position in the conversation. It grows slightly as it moves, using a spring so it feels connected to the place where it was written.

The actual message already occupies its final space in the history, but stays hidden during that flight. It becomes visible when the travelling copy finishes. The animation should not leave a visible duplicate or a permanently hidden message.

The travelling copy moves behind the composer and cannot be tapped or read separately by VoiceOver. If another send interrupts it, or the user leaves the screen, the real message remains available. With Reduce Motion, the message appears directly without travelling.

This animation begins after the app receives a successful send result. Tapping Send does not immediately insert an optimistic message or begin the flight. A failed send does not produce a message bubble. See [composer](composer.md) for draft and error behavior.

The send button's own fade/scale animation is separate from this message-flight animation.

## Behind the scenes

The messaging engine stores conversation history and provides new messages to the app. The app combines saved history with incoming updates, recognizing repeated messages so they do not appear twice.

Messages are ordered by their message time, not simply by the moment the app received them. A delayed message can therefore appear earlier in the conversation. History loading should preserve messages that arrive while the load is in progress.

Successful submission does not mean the partner has read the message, and the UI currently makes no read/delivery claim.

The app currently loads the most recent 1,000 history items. Scrolling to the top does not request older pages. If history loading fails, the room keeps what it already has and can try again when reopened; there is no visible history-error message.

## Appearance and accessibility variations

- **Dark appearance:** incoming bubbles and text adapt to the system appearance. Outgoing bubbles keep their blue background and white text.
- **Larger text:** message text grows and wraps into taller bubbles. There is no fixed message height or line-count limit.
- **VoiceOver:** each bubble identifies its sender as “You” or “Partner” and includes the message text. The temporary flying copy is excluded so it is not announced as a second message.
- **Reduce Motion:** no travelling message copy; scrolling and conversation updates use reduced movement.
- **Older iOS:** the same nonglass message bubbles and native scrolling remain, without the newer top-edge visual treatment.

## Current limits

Messages are text-only in this UI. Attachments, reactions, replies, editing, deletion, timestamp-reveal gestures, date separators, read receipts, and older-history pagination are not available. Rich-text formatting and a custom link-opening experience are not defined here.
