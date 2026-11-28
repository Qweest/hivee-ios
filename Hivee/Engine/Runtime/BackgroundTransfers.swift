#if os(iOS)
import Combine
import UIKit

/// Leaving the app suspends the engine, which stops an upload or download mid-file until the app
/// is back. While a file, photo or video is still being sent or downloaded, the engine is kept
/// running in the background instead, with extra time asked of iOS (about 30 seconds), and suspended as soon as
/// the transfers finish or the time runs out, whichever comes first. A suspend with a grace period
/// (`/_app suspend <time>`) would not do: it lets the chunk in flight finish but starts no new
/// one, so the transfer still stalls. Returning to the app before then cancels the wait. A push
/// arriving meanwhile ends the wait too: the notification extension needs the database, and the
/// transfers carry on the next time the app is opened.
@MainActor
final class BackgroundTransfers {
    private var backgroundTask = UIBackgroundTaskIdentifier.invalid
    private var waiting: AnyCancellable?
    private var suspending: Task<Void, Never>?
    private weak var runtime: EngineRuntime?

    init() {
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), observer, { _, observer, _, _, _ in
            guard let observer else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    Unmanaged<BackgroundTransfers>.fromOpaque(observer).takeUnretainedValue().extensionIsWaiting()
                }
            }
        }, EngineHandoff.extensionWaitingName, nil, .deliverImmediately)
    }

    deinit {
        CFNotificationCenterRemoveObserver(CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque(),
                                           CFNotificationName(EngineHandoff.extensionWaitingName), nil)
    }

    /// The notification extension wants the database: stop waiting for transfers, if waiting.
    private func extensionIsWaiting() {
        guard backgroundTask != .invalid, let runtime else { return }
        suspend(runtime)
    }

    /// The app left the screen: suspend the engine now, or once `pending` turns false.
    func appDidEnterBackground(runtime: EngineRuntime, pending: Published<Bool>.Publisher) {
        cancel()
        self.runtime = runtime
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Finish transfers") { [weak self] in
            // Out of time: suspend now, before iOS freezes the app with the store open.
            MainActor.assumeIsolated { self?.suspend(runtime) }
        }
        // Published replays its current value, so with nothing pending this suspends at once.
        waiting = pending.first { !$0 }.sink { [weak self] _ in self?.suspend(runtime) }
    }

    /// The app is back: stop waiting, and give the background time back.
    func appWillEnterForeground() {
        cancel()
    }

    private func suspend(_ runtime: EngineRuntime) {
        waiting = nil
        guard suspending == nil else { return }
        suspending = Task {
            await runtime.suspendAndWait()
            suspending = nil
            endBackgroundTask()
        }
    }

    private func cancel() {
        waiting = nil
        // A suspend already under way finishes; the app activates the engine again after it.
        if suspending == nil { endBackgroundTask() }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}
#endif
