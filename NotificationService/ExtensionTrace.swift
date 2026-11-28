import Foundation

/// Debug builds only: a short trace of what the extension did with each push, written to the shared
/// container, because an extension's own log is hard to read on a device. Steps and counts only,
/// never message content, keys or tokens.
nonisolated enum ExtensionTrace {
    /// The process's memory footprint now and at its peak, in MB, as iOS counts it against the
    /// extension's limit.
    static var memory: String {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        guard result == KERN_SUCCESS else { return "?" }
        return "\(info.phys_footprint / 1_048_576) MB, peak \(info.ledger_phys_footprint_peak / 1_048_576) MB"
    }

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

    static func note(_ step: @autoclosure () -> String) {
#if DEBUG
        // Library/Caches is the part of the shared container a Mac can copy files from.
        let url = SharedContainer.rooms.deletingLastPathComponent().appending(path: "Library/Caches/extension-trace.log")
        let line = Data("\(Date().formatted(.iso8601)) \(step())\n".utf8)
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
