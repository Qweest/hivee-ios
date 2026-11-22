import XCTest
@testable import ChatRoomCore

final class VoiceCaptureTests: XCTestCase {
    /// Ten samples a second keeps the arithmetic readable: a second is ten samples.
    private let rate = 10.0
    private let quiet = [Float](repeating: 0.001, count: 10)
    private let loud = [Float](repeating: 0.2, count: 10)

    func testNothingHeardGivesNothingToSend() {
        var capture = VoiceCapture(sampleRate: rate)
        for _ in 0..<5 { capture.append(quiet) }
        XCTAssertFalse(capture.hasSound)
        XCTAssertNil(capture.take())
        // Before any sound, only the lead-in is kept.
        for _ in 0..<5 { capture.append(quiet) }
        XCTAssertEqual(capture.samples.count, 10)
    }

    func testSilenceAtTheEndsIsCutToASecond() throws {
        var capture = VoiceCapture(sampleRate: rate)
        for _ in 0..<6 { capture.append(quiet) }
        capture.append(loud)
        XCTAssertTrue(capture.hasSound)
        for _ in 0..<10 { capture.append(quiet) }
        let sent = try XCTUnwrap(capture.take())
        // A second before, the sound, a second after.
        XCTAssertEqual(sent.count, 30)
        XCTAssertEqual(Array(sent[10..<20]), loud)
        // Taking starts over.
        XCTAssertFalse(capture.hasSound)
        XCTAssertTrue(capture.samples.isEmpty)
    }

    func testPausesBetweenSoundsStay() throws {
        var capture = VoiceCapture(sampleRate: rate)
        capture.append(loud)
        for _ in 0..<5 { capture.append(quiet) }
        capture.append(loud)
        let sent = try XCTUnwrap(capture.take())
        // The first sound starts the recording with no lead-in to keep; the pause stays; nothing
        // was heard after the last sound.
        XCTAssertEqual(sent.count, 70)
    }

    func testStopsAddingOnceFull() {
        var capture = VoiceCapture(sampleRate: rate)
        capture.append(loud)
        // Full once the sound reaches the longest a message can be.
        let full = Int(VoiceCapture.maxDuration * rate)
        while !capture.isFull { capture.append(loud) }
        XCTAssertEqual(capture.samples.count, full)
        capture.append(loud)
        XCTAssertEqual(capture.samples.count, full)
    }

    func testSilenceNeverFillsIt() throws {
        var capture = VoiceCapture(sampleRate: rate)
        capture.append(loud)
        // Far longer than a message can be, all silence.
        for _ in 0..<400 { capture.append(quiet) }
        XCTAssertFalse(capture.isFull)
        capture.append(loud)
        let sent = try XCTUnwrap(capture.take())
        // The first sound, a pause cut short, then the second sound, which ends it.
        XCTAssertEqual(Array(sent.prefix(10)), loud)
        XCTAssertEqual(Array(sent.suffix(10)), loud)
        XCTAssertLessThanOrEqual(sent.count, Int(VoiceCapture.maxDuration * rate))
    }

    func testNeverLongerThanTheLongestMessage() throws {
        var capture = VoiceCapture(sampleRate: rate)
        // A lead-in, sound to just short of the end, a pause, then more sound: the lead-in counts.
        capture.append(quiet)
        for _ in 0..<298 { capture.append(loud) }
        for _ in 0..<2 { capture.append(quiet) }
        capture.append(loud)
        XCTAssertTrue(capture.isFull)
        let sent = try XCTUnwrap(capture.take())
        XCTAssertEqual(sent.count, Int(VoiceCapture.maxDuration * rate))
        XCTAssertEqual(VoiceCapture.duration(of: sent.count, sampleRate: rate), 300)
    }

    func testDurationIsAtLeastASecond() {
        XCTAssertEqual(VoiceCapture.duration(of: 3, sampleRate: rate), 1)
        XCTAssertEqual(VoiceCapture.duration(of: 126, sampleRate: rate), 13)
    }
}
