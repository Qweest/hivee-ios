import XCTest
@testable import HiveeEngineRuntime

final class HandoffLockTests: XCTestCase {
    private var url: URL!

    override func setUp() {
        url = FileManager.default.temporaryDirectory
            .appending(path: "handoff-\(UUID().uuidString)", directoryHint: .isDirectory)
            .appending(path: "test.lock")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    func testOneHolderAtATime() {
        let app = HandoffLock(url), extensionSide = HandoffLock(url)
        XCTAssertEqual(app.tryLock(), .taken)
        XCTAssertEqual(app.tryLock(), .taken, "holding it already counts as taken")
        XCTAssertEqual(extensionSide.tryLock(), .busy)
        XCTAssertTrue(extensionSide.isHeldElsewhere)
        XCTAssertFalse(app.isHeldElsewhere)
        app.unlock()
        XCTAssertFalse(extensionSide.isHeldElsewhere)
        XCTAssertEqual(extensionSide.tryLock(), .taken)
        XCTAssertEqual(app.tryLock(), .busy)
    }

    func testProbeDoesNotKeepTheLock() {
        let holder = HandoffLock(url), prober = HandoffLock(url)
        XCTAssertFalse(prober.isHeldElsewhere)
        XCTAssertEqual(holder.tryLock(), .taken)
    }

    func testLockWaitsForRelease() async {
        let first = HandoffLock(url), second = HandoffLock(url)
        XCTAssertEqual(first.tryLock(), .taken)
        Task {
            try? await Task.sleep(for: .milliseconds(200))
            first.unlock()
        }
        let attempt = await second.lock()
        XCTAssertEqual(attempt, .taken)
        XCTAssertTrue(first.isHeldElsewhere)
    }

    func testUnopenableFileCountsAsHeld() throws {
        // A regular file where the lock's folder should be makes the lock file unopenable.
        let blocker = url.deletingLastPathComponent()
        try Data().write(to: blocker)
        let lock = HandoffLock(url)
        XCTAssertEqual(lock.tryLock(), .unavailable)
        XCTAssertTrue(lock.isHeldElsewhere)
    }
}
