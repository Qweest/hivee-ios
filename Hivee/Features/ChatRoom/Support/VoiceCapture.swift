import Foundation

/// What the voice page has heard since it started listening or last sent, as mono samples, and
/// which of it is worth sending. Sound is anything louder than a quiet room, speech or not.
/// Silence before the first sound is never kept beyond a short lead-in, and silence after the last
/// sound is cut down to the same length when the recording is taken; pauses in between stay as
/// they are, unless keeping one would carry the recording past the longest a voice message can be:
/// then it is shortened, so silence alone never uses up the time. Once the recording, lead-in
/// included, reaches that length, nothing more is added.
nonisolated struct VoiceCapture {
    /// Samples per second.
    let sampleRate: Double
    /// Silence kept before the first sound and after the last one.
    static let edge: TimeInterval = 1
    /// The longest voice message, as in SimpleX's apps.
    static let maxDuration: TimeInterval = 300
    /// Loudness, as root mean square of samples between -1 and 1, above which a stretch counts as
    /// sound: -42 dBFS, above a quiet room's hum and below speech or a street a phone's length away.
    static let soundThreshold: Float = 0.0079

    /// Everything kept: the lead-in before the first sound (at most `edge`, since silence before
    /// any sound is trimmed as it comes), the sound and pauses, and whatever came after the last.
    private(set) var samples: [Float] = []
    /// Where the last sound in `samples` ends; nil until something is heard.
    private(set) var lastSound: Int?

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
    }

    /// Something worth sending has been heard.
    var hasSound: Bool { lastSound != nil }

    /// The sound has reached the end of the longest a voice message can be.
    var isFull: Bool { lastSound.map { $0 >= limit } ?? false }

    private var edgeCount: Int { Int(Self.edge * sampleRate) }
    /// The most samples kept: the longest message, lead-in included.
    private var limit: Int { Int(Self.maxDuration * sampleRate) }

    /// Adds the next stretch of samples and returns its loudness (root mean square).
    @discardableResult
    mutating func append(_ chunk: [Float]) -> Float {
        let loudness = Self.loudness(chunk)
        guard !isFull, !chunk.isEmpty else { return loudness }
        samples.append(contentsOf: chunk)
        if loudness >= Self.soundThreshold { lastSound = samples.count }
        // Before any sound, only the lead-in is kept.
        if lastSound == nil, samples.count > edgeCount {
            samples.removeFirst(samples.count - edgeCount)
        }
        // At most the longest message. Silence past it could only be a pause before more sound
        // that wouldn't fit, so the pause is cut back to a second after the last sound and
        // listening goes on; sound past it is cut off, and the capture is full.
        if samples.count > limit {
            if let last = lastSound, last + edgeCount < limit, loudness < Self.soundThreshold {
                samples.removeLast(samples.count - (last + edgeCount))
            } else {
                samples.removeLast(samples.count - limit)
            }
        }
        if let last = lastSound { lastSound = min(last, samples.count) }
        return loudness
    }

    /// What to send: from the lead-in before the first sound to a second after the last, or nil
    /// when nothing was heard. Taking it starts over, handing over what was kept rather than
    /// copying it.
    mutating func take() -> [Float]? {
        var sent = samples
        let last = lastSound
        self = VoiceCapture(sampleRate: sampleRate)
        guard let last else { return nil }
        sent.removeLast(max(0, sent.count - (last + edgeCount)))
        return sent
    }

    /// Starts over, dropping everything heard.
    mutating func reset() {
        self = VoiceCapture(sampleRate: sampleRate)
    }

    /// A length in whole seconds, as a voice message carries it: at least one.
    static func duration(of count: Int, sampleRate: Double) -> Int {
        max(1, Int((Double(count) / sampleRate).rounded()))
    }

    static func loudness(_ chunk: [Float]) -> Float {
        guard !chunk.isEmpty else { return 0 }
        let sum = chunk.reduce(Float(0)) { $0 + $1 * $1 }
        return (sum / Float(chunk.count)).squareRoot()
    }
}
