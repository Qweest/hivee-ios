import Foundation

struct InvitationDetails: Equatable {
    let link: String
}

enum InvitationPresentation: Equatable {
    case creating, joining, connected
    case waiting(InvitationDetails)
    case failed

    static let joinFailureMessage = "Couldn’t join this chat. Please try again later."
}
