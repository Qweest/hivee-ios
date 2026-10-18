# Messages and history

Messages are the contents of a connected [chat room](chat-room.md). Each message is a simple text bubble. Invitation setup and connection loaders are room states, not special messages in the conversation.

## Appearance

Outgoing messages sit on the right, with white text on a blue background. Incoming messages sit on the left, with system-adaptive text on a neutral background.

Bubbles have soft rounded corners and no tails. They are solid surfaces, not glass. Short messages fit their text; long messages wrap while leaving space on the opposite side of the conversation. Multiline text and emoji remain part of the message.

Messages from the same person sit closer together. A larger gap separates messages when the sender changes. A **New** divider separates previously read history from the unread messages present on opening. There are no individual avatars, date dividers, visible timestamps, or delivery/read indicators.

A short conversation begins near the top of the available history area rather than being pushed down to the composer. An empty conversation simply shows the room background.

## Reading and scrolling

Messages are displayed from older to newer. Once the initial history loads, a room with loaded unread messages opens instantly at the **New** divider above the first unread message, with a little preceding context visible. Without loaded unread messages, it opens instantly at the bottom, including when empty. Opening does not animate through the conversation.

The divider stays at the same boundary for that visit, even as new messages arrive or the room becomes read. Reopening the room establishes a new boundary from its current unread state. The app uses the existing latest-1,000-message history load; it does not fetch additional history to locate an older unread message. VoiceOver identifies the divider as a heading.

When positioned at the bottom, the latest bubble should be fully visible above the composer. Opening the keyboard from the bottom keeps that latest bubble visible without requiring a manual scroll first. Messages loaded afterward follow the same near-bottom rule as newly received messages.

| Situation | Expected response |
| --- | --- |
| Additional history loads or a new message arrives while the user is near the latest messages | The history follows it into view |
| Additional history loads or a new message arrives while the user is reading older messages | The app preserves that reading position |
| The current user successfully sends a message | Always scroll to the bottom |
| The keyboard or composer changes height | Native bottom anchoring adjusts the history position as its visible area changes |

The history scrolls natively. Dragging downward from the message history can dismiss the keyboard interactively: the keyboard follows the gesture, then settles fully closed or back open when the user releases it. It should not remain stuck partway down.

After history loads, incoming unread messages become read individually as they enter the visible scroll area. The Home badge decreases immediately and read updates are saved to the engine in batches. A message is counted once, even if it appears repeatedly while scrolling. Messages that stay off screen remain unread; reaching the bottom no longer marks the entire room read at once. If an engine update fails, the affected count returns silently.

The temporary viewport before the opening jump reaches **New** must not mark unseen messages read. Messages actually visible around the divider can become read immediately on opening. The divider remains at its original boundary for that visit even as those messages become read. This does not add read receipts or delivery indicators to message bubbles.

Tapping the history outside the composer dismisses the keyboard. Keyboard and composer resizing use native bottom anchoring, without keyboard-height calculations or separate resize-triggered scroll requests.

New message bubbles share a spring entrance, sliding in from the left while growing and fading into view. Messages arriving together use the same animation without staggered delays. Saved history appears without an entrance animation, including after a cold start. Only newly added live messages use the entrance; updates and duplicates do not replay it. Loading history while live messages arrive does not animate saved bubbles. Messages already available on opening and existing bubbles scrolled into view do not replay the entrance. Reduce Motion uses a brief fade. The successful-send flight described below remains in place for messages sent from the composer.

Newer iOS versions soften the top scroll edge beneath the navigation area.

## Copying

Long-pressing a message opens the native context menu with **Copy**. Copy places the full text on the system clipboard. The user can dismiss the menu normally without changing the message.

There is no separate text-selection mode, reply action, reaction picker, edit action, or delete action in the current message UI.

## Successful-send animation

After a message is successfully submitted, a temporary copy of its bubble travels from the input area into its position in the conversation. It grows slightly as it moves, using a spring so it feels connected to the place where it was written.

The actual message already occupies its final space in the history, but stays hidden during that flight. It becomes visible when the travelling copy finishes. The animation should not leave a visible duplicate or a permanently hidden message.

The travelling copy keeps the message text visible with normal wrapping; it should not temporarily replace short text with an ellipsis.

The travelling copy moves behind the composer and cannot be tapped or read separately by VoiceOver. If another send interrupts it, or the user leaves the screen, the real message remains available. With Reduce Motion, the message appears directly without travelling.

This animation begins after the app receives a successful send result. Tapping Send does not immediately insert an optimistic message or begin the flight. A failed send does not produce a message bubble. See [composer](composer.md) for draft and error behavior.

The send button's own fade/scale animation is separate from this message-flight animation.

## Behind the scenes

The messaging engine stores conversation history and provides new messages to the app. History is fetched when a connected room opens and refreshed for open rooms after engine reactivation. A cached conversation alone does not trigger history loading for a closed room. The app combines saved history with incoming updates, recognizing repeated messages so they do not appear twice. Messages delivered together are applied together in their final order, without showing intermediate partial batches. Identical repeated deliveries leave the conversation unchanged.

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
