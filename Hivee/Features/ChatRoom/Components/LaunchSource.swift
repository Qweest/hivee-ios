#if os(iOS)
import SwiftUI

/// Where a message just sent here starts: the control it was sent from, as that control reports
/// itself (its frame on screen and its corner radius), and how the message's contents arrive.
/// The bubble starts over the control, at its size and corners, and grows into its own place; it
/// does not know which control it came from.
struct LaunchSource: Equatable {
    var frame: CGRect
    var cornerRadius: CGFloat
    var contents: Contents

    enum Contents: Equatable {
        /// Already visible at the source, like the composer's typed text: the bubble's text starts
        /// lined up with it, given where it sits inside the source, and travels with the bubble.
        case aligned(insets: EdgeInsets)
        /// Not shown at the source, like a picked file: the contents fade in, clipped to the
        /// growing shape.
        case fadeIn
        /// A picture, like a picked photo: shown from the start, clipped to the growing shape, which
        /// it fills at any size.
        case fill
    }
}

/// Messages just sent here, and the control they left from. Several from one action (files from
/// one pick) leave one after another, in order.
struct SendLaunch: Equatable {
    let messageIDs: [String]
    let source: LaunchSource
}
#endif
