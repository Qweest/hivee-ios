import Foundation

/// Debug builds only: a short trace of what the extension did with each push, written to the shared
/// container, because an extension's own log is hard to read on a device. Steps and counts only,
/// never message content, keys or tokens.
nonisolated enum ExtensionTrace {
    /// A JSON value's structure for the trace: object keys and array lengths, with every value
    /// replaced by its kind, so no content or identifier is ever written.
    static func shape(_ data: Data, depth: Int = 5) -> String {
        guard let value = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) else { return "?" }
        return shape(value, depth: depth)
    }

    private static func shape(_ value: Any, depth: Int) -> String {
        switch value {
        case let object as [String: Any]:
            guard depth > 0 else { return "{…}" }
            return "{" + object.keys.sorted().map { "\($0):\(shape(object[$0]!, depth: depth - 1))" }.joined(separator: ",") + "}"
        case let array as [Any]:
            guard let first = array.first, depth > 0 else { return "[\(array.count)]" }
            return "[\(array.count)×\(shape(first, depth: depth - 1))]"
        case is String: return "s"
        case is NSNull: return "null"
        default: return "n"
        }
    }

    static func note(_ step: String) {
#if DEBUG
        // Library/Caches is the part of the shared container a Mac can copy files from.
        let url = SharedContainer.rooms.deletingLastPathComponent().appending(path: "Library/Caches/extension-trace.log")
        let line = Data("\(Date().formatted(.iso8601)) \(step)\n".utf8)
        if let handle = try? FileHandle(forWritingTo: url) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: line)
            try? handle.close()
        } else {
            try? line.write(to: url)
        }
#endif
    }
}
