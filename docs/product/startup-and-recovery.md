# App startup and recovery

Opening Hivee should bring the user back to their rooms and conversations without asking them to recreate their identity. Returning from another app should feel like continuing the same session, rather than starting over.

## Opening the app

On a fresh launch, the user sees a plain background that matches the system's light or dark appearance. It has no logo animation, spinner, progress bar, or status text. Home is not available for interaction while this startup cover is visible.

Once the messaging engine is ready, the cover disappears and Home becomes available. The app does not wait for every room's connection or message history to finish refreshing before showing Home. A room opened at that point can still be joining or loading its saved messages.

A normal fresh launch starts at Home. The app does not restore the last open room or exact Home scroll position after a full restart. Opening an invitation is the exception: startup can lead directly to the room associated with that link.

### First launch

There is no profile-creation form, nickname prompt, or account sign-in screen in the current startup flow.

Behind the scenes, the app prepares its protected local messaging storage, creates a profile with a random nickname when there is no saved active profile, and starts messaging. The user can then create their first room from [Home](home.md).

### Later launches

The app reuses the saved profile instead of creating a new identity. It restores local room appearance and saved connection details, then checks the messaging engine for the current state of those connections.

Bubbles that have never been opened stay local; startup and foreground activation do not prepare invitations for them. Opening one starts preparation. Incoming invitation links still start joining as soon as the engine is ready.

Connected conversations become available as those checks complete. Recent message history loads when needed, including when the user opens a room. History loading does not introduce another full-screen startup cover.

## Leaving the app

When Hivee goes into the background, it asks the messaging engine to suspend and closes its local messaging storage. The app is not intended to keep an active foreground-style message receiver running indefinitely in the background.

Leaving the app does not intentionally delete rooms, messages, or the current draft. If the app remains alive, its current screen and session state can continue when the user returns.

If iOS ends the app while it is away, the next opening is a fresh launch. Saved rooms, connections, and engine history can return, but unfinished drafts and the previous navigation position do not survive that full restart.

Brief interruptions that do not actually send the app into the background do not have a separate loading screen or user-facing recovery flow.

## Returning to the foreground

The current screen stays visible. The blank startup cover is used only until the first successful startup of that app session; it does not return on every activation.

Behind the scenes, the app reopens messaging storage, reactivates the engine, checks existing contacts and pending connections, and refreshes relevant message history. It also tries to save any local room changes that could not be saved earlier.

During reactivation:

- Home remains visible, but its touch interactions are unavailable until messaging is ready again.
- An open conversation keeps its existing content rather than immediately replacing it with a full-screen reconnecting spinner.
- The composer can remain visible in an established conversation. A send attempted before messaging is available can fail through the normal [send-error flow](composer.md#send-errors).
- Once the engine is ready, connection and history updates can change what the room shows. Existing messages should remain, and repeated updates should not create duplicate bubbles.
- An unfinished draft stays available if the app session survived. Recovery does not deliberately clear it.

There is no separate “Back online” toast, reconnection progress bar, or global connection-status banner.

## Opening an invitation

The user can open a shared Hivee invitation while the app is closed, starting, or already in use. Hivee must already be installed; there is no browser landing page or installation-to-invitation handoff yet.

| Situation | Expected experience |
| --- | --- |
| App is closed | The app starts normally, then opens the invitation's room when it can process the link |
| App is still preparing messaging | The invitation waits until the engine is ready; the user does not need to tap it again merely because startup was in progress |
| App is already ready | The invitation routes to its room, replacing any currently open room as the active destination |
| Invitation is already mapped to a room | The existing room opens instead of intentionally adding another copy |
| The engine recognizes an existing contact | The app reuses the existing conversation rather than keeping a duplicate provisional room |
| Invitation is invalid or unsupported | A generic joining alert appears; a new room may not be created |

For a new valid invitation, the app creates a local room, saves its connection details, and asks the messaging engine to resolve the invitation and connect. The user sees that room's joining loader until connection readiness changes its state. See [chat room](chat-room.md#joining-and-becoming-connected) for the room presentation.

The app accepts one-time direct-chat invitations in Hivee links. Group invitations and reusable public contact addresses are outside the current flow.

## Failures and recovery

| Situation | What the user sees | What happens behind the scenes |
| --- | --- | --- |
| Startup cannot make the engine ready | The plain startup cover remains; no error text, retry button, or replacement onboarding flow | The existing saved data is not intentionally reset to get past the failure |
| Reactivation fails after the app has already started | The current screen remains visible; Home is unavailable for touch interaction until readiness returns | Messaging stays unavailable; a later activation can attempt to resume it again |
| An established connection cannot be refreshed temporarily | The conversation is kept visible rather than immediately turned into an error screen | The app preserves its current messages and connection presentation; this does not guarantee a send will succeed |
| A saved contact is confirmed missing | The room can show the generic joining-failure presentation | The app no longer treats that contact as a ready connection |
| Pending connection is not ready yet | The room stays in its invitation/joining presentation | The app checks progress while running; it does not repeatedly resubmit failed invitation requests |
| Message history cannot load | Existing messages, or an empty conversation if none are loaded; no history-error alert | Leaving and reopening the room allows another history attempt |
| Some local room details cannot be read | Affected room appearance can be lost or replaced as contacts are recovered | Valid room records are retained where possible; engine contacts and messages are not deleted because appearance metadata failed |
| Local room changes cannot be saved | The current session keeps those rooms/details; no separate save-error alert | The app retries on a later save or return to readiness; changes are not guaranteed to survive termination before saving succeeds |

Joining failures and invalid invitations use **“Couldn’t join chat”**, the generic message **“Couldn’t join this chat. Please try again later.”**, and a single **OK** action. There is no automatic invitation resubmission or retry control in that alert.

Failed invitation creation has a different presentation: its room keeps loading without an error alert. The full room-state behavior remains in [chat room](chat-room.md).

## What carries over

Rooms and their connection mappings are saved locally. The messaging engine keeps the profile and conversation history. The app should reuse that information rather than creating a new identity or duplicate conversation on every activation.

Room appearance is local to this device's app data. If it must be recovered from engine contacts, the recovered room can receive a fresh name, emoji, and color while its conversation history remains intact.

Drafts remain session-only. Returning from another app and relaunching after the process has ended are different cases; the latter does not restore unfinished text.

## Appearance, motion, and current limits

The startup cover follows light/dark appearance and has no text to resize or progress animation to reduce. Room navigation, loaders, and connection transitions follow the accessibility and older-iOS behavior described in their feature documents. Returning to the app does not add a new custom entrance animation.

There is no startup troubleshooting screen, manual profile recovery flow, user-facing reconnect control, or automatic reset of unreadable messaging storage. Background push notifications and guaranteed live message updates while Hivee is away are not part of the current product behavior.
