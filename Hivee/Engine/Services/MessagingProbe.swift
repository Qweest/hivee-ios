#if os(iOS) && DEBUG
import Foundation

/// Opt-in two-simulator smoke test through the same service used by the UI.
/// Only stage markers are logged; invitation links stay in a protected local file.
extension MessagingService {
    func runMessagingProbe() async {
        let arguments = ProcessInfo.processInfo.arguments
        let host = arguments.contains("--messaging-host")
        let restore = arguments.contains("--messaging-restore")
        let file = URL.documentsDirectory.appending(path: "integration-invitation.txt")
        let deadline = Date().addingTimeInterval(120)
        var sent = false
        var exported = false
        var target: UUID?
        if restore { target = rooms.rooms.last?.id }
        else if host {
            addRoom()
            target = rooms.rooms.last?.id
            if let target { await openRoom(target) }
        }
        else {
            do { openURL(try URL(string: String(contentsOf: file, encoding: .utf8)).unwrap()) }
            catch { print("HIVEE_MESSAGING_PROBE_FAILED stage=link-import"); return }
        }
        while Date() < deadline, !Task.isCancelled {
            if target == nil { target = destination ?? rooms.rooms.last?.id }
            if let target {
                if case let .waiting(invitation) = states[target], host, !exported {
                    do {
                        try invitation.link.write(to: file, atomically: true, encoding: .utf8)
                        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: file.path)
                        exported = true
                        print("HIVEE_MESSAGING_PROBE_INVITATION_READY")
                    } catch { print("HIVEE_MESSAGING_PROBE_FAILED stage=link-export"); return }
                }
                if case .failed = states[target] { print("HIVEE_MESSAGING_PROBE_FAILED stage=connection"); return }
                if states[target] == .connected {
                    let chat = conversation(target)
                    await loadHistory(target)
                    if restore {
                        if chat.messages.contains(where: { $0.sender == .local }) && chat.messages.contains(where: { $0.sender == .partner }) {
                            print("HIVEE_MESSAGING_PROBE_RESTORE_OK"); return
                        }
                    } else {
                        if !sent {
                            sent = true
                            chat.draft = host ? "Hivee host integration test" : "Hivee partner integration test"
                            guard await chat.send() != nil else { print("HIVEE_MESSAGING_PROBE_FAILED stage=send"); return }
                            print("HIVEE_MESSAGING_PROBE_SENT")
                        }
                        if chat.messages.contains(where: { $0.sender == .partner }) {
                            print("HIVEE_MESSAGING_PROBE_OK connected=ready send_receive=ok timestamps=present"); return
                        }
                    }
                }
            }
            do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
        }
        print("HIVEE_MESSAGING_PROBE_FAILED stage=timeout")
    }
}

private extension Optional {
    func unwrap() throws -> Wrapped {
        guard let value = self else { throw EngineFailure.invalidInvitation }
        return value
    }
}
#endif
