import Foundation

/// An exclusive lock on a file, shared between processes through `flock`. The kernel releases it
/// when its holder closes it or dies, so a crashed or killed process never leaves it behind. Two
/// instances on the same file exclude each other even within one process.
nonisolated final class HandoffLock: @unchecked Sendable {
    enum Attempt: Equatable { case taken, busy, unavailable }

    private let url: URL
    private let mutex = NSLock()
    private var descriptor: Int32 = -1

    init(_ url: URL) {
        self.url = url
    }

    /// Takes the lock unless someone else holds it. Holding it already counts as taken.
    func tryLock() -> Attempt {
        mutex.withLock {
            if descriptor >= 0 { return .taken }
            let fd = openFile()
            guard fd >= 0 else { return .unavailable }
            guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
                close(fd)
                return .busy
            }
            descriptor = fd
            return .taken
        }
    }

    /// Takes the lock, checking again every 50 ms while someone else holds it.
    func lock() async -> Attempt {
        while true {
            let attempt = tryLock()
            if attempt != .busy { return attempt }
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    func unlock() {
        mutex.withLock {
            guard descriptor >= 0 else { return }
            close(descriptor)
            descriptor = -1
        }
    }

    var isHeld: Bool { mutex.withLock { descriptor >= 0 } }

    /// Whether someone other than this instance holds the lock. A file that can't be opened counts
    /// as held, so a caller that backs off when it is held stays safe.
    var isHeldElsewhere: Bool {
        if isHeld { return false }
        let fd = openFile()
        guard fd >= 0 else { return true }
        defer { close(fd) }
        // A shared probe, released at once by closing.
        return flock(fd, LOCK_SH | LOCK_NB) != 0
    }

    private func openFile() -> Int32 {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return open(url.path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
    }
}
