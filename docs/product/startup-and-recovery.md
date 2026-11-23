# App startup and recovery

Opening Hivee brings the user back to their rooms without asking them to recreate their identity. Returning from another app continues the same session rather than starting over.

## Opening the app

On a fresh launch, the user sees a plain background that matches the system's light or dark appearance. It has no logo, spinner, progress bar, or status text. Home cannot be used while this cover is visible, by touch or with VoiceOver, Voice Control or a keyboard.

Once the messaging engine is ready, the cover disappears and Home becomes available with the saved rooms. A fresh launch always starts at Home and does not restore the previous scroll position.

### First launch

There is no profile-creation form, nickname prompt, or sign-in screen. Behind the scenes, the app prepares its protected local storage, creates a profile with a random nickname when there is no saved one, and starts the engine. The user can then add rooms on [Home](home.md).

### Later launches

The app reuses the saved profile instead of creating a new identity, and restores the saved rooms.

## Leaving the app

When Hivee goes into the background, it asks the engine to suspend and closes its local storage. If a file, photo or video is still being sent or downloaded, it first keeps the engine running for as long as iOS allows an app that has just left the screen (about half a minute) and suspends as soon as those finish, so a send or download started just before leaving usually completes. Coming back before then just carries on. Leaving does not delete rooms. If iOS ends the app while it is away, the next opening is a fresh launch with the saved rooms.

## Returning to the foreground

The current screen stays visible; the blank startup cover is only used until the first successful startup of the session. Behind the scenes, the app reopens storage, reactivates the engine, and retries saving any room changes that could not be saved earlier, and re-reads the state of any room connection that is still in progress. Home stays usable while this happens. There is no “Back online” toast or connection banner.

## Failures and recovery

| Situation | What the user sees | What happens behind the scenes |
| --- | --- | --- |
| Startup cannot make the engine ready | The plain startup cover remains; no error text or retry button | Saved data is not reset to get past the failure. The next time the app becomes active again (for example, after leaving it or closing Control Center), startup is tried again; the cover disappears once it succeeds |
| Reactivation fails after the app has started | Home stays visible and usable | The next time the app becomes active again, the engine is started again |
| Some saved room records cannot be read | Those rooms are missing; valid rooms remain | Invalid or duplicate records are discarded |
| Room changes cannot be saved | Rooms stay available in the current session; no alert | The app retries on the next save or activation |

## Opening links

Hivee registers its own `hivee://` link type for room invitations. Opening an invite link launches Hivee or brings it forward and joins the room, as described in [Joining from a link](chat-room.md#joining-from-a-link); on a cold launch the new room appears once the app has started. Hivee links that are not invitations are ignored, and the app stays on its current screen. Hivee does not claim SimpleX links.

## Appearance, motion, and current limits

The startup cover follows light/dark appearance and has no text or animation. There is no troubleshooting screen, profile recovery flow, reconnect control, or automatic reset of unreadable storage.
