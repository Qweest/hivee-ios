#if os(iOS)
import SafariServices
import UIKit

/// Opens web links without leaving Hivee, in the system's in-app Safari view. Hivee can't see what
/// is browsed there, and the view keeps its cookies apart from Safari's.
enum InAppBrowser {
    /// Opens a web link. One that belongs to an installed app (a video, a map) opens in that app,
    /// as it would from Safari; any other opens in the in-app browser.
    static func open(_ url: URL) {
        // The Safari view takes web links only, and stops the app for anything else.
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
        UIApplication.shared.open(url, options: [.universalLinksOnly: true]) { opened in
            guard !opened else { return }
            Task { @MainActor in present(url) }
        }
    }

    /// Over whatever the active window shows, as a sheet: it slides up over the room, which stays
    /// visible behind its top edge, and closes with its close button or a swipe down.
    private static func present(_ url: URL) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        guard var presenter = scene?.keyWindow?.rootViewController else { return }
        while let presented = presenter.presentedViewController, !presented.isBeingDismissed { presenter = presented }
        let browser = SFSafariViewController(url: url)
        // The Safari view's own presentation covers the screen and slides in from the side.
        browser.modalPresentationStyle = .pageSheet
        presenter.present(browser, animated: true)
    }
}
#endif
