#if os(iOS)
@preconcurrency import AVFAudio
import Foundation
import Observation

/// Where audio work that blocks runs: setting up the audio session and starting or stopping the
/// microphone each take a moment, which on the main thread made swiping to and from the voice page
/// stutter. One thing at a time, in the order asked.
nonisolated enum VoiceAudioQueue {
    static let queue = DispatchQueue(label: "com.midnightcat.hivee.voice-audio", qos: .userInitiated)
}

/// The one audio session the room's voice messages share, with one setup for both recording and
/// playing. It is turned on the first time the voice page listens or a voice message plays, which
/// pauses other apps' sound and wakes the microphone's hardware (the one slow step), and stays on
/// until the room closes or the app leaves the screen, so listening again only starts the
/// microphone. Changes run on `VoiceAudioQueue`, in order with the microphone's start and stop.
nonisolated final class VoiceSession: @unchecked Sendable {
    static let shared = VoiceSession()

    /// Touched only on the queue.
    private var isActive = false
    private let observers = NotificationTokens()

    /// The speaker rather than the earpiece, so a voice message played is heard; Bluetooth
    /// headphones stay in their high-quality mode, since the headset microphone's call mode would
    /// make everything played in the room sound like a phone call, and the phone's own microphone
    /// records.
    private static let options: AVAudioSession.CategoryOptions = [.defaultToSpeaker, .allowBluetoothA2DP]

    private init() {
        observers.tokens = [
            // The system turned it off (a call, another app, the app leaving the screen): it is
            // turned on again the next time it is needed.
            NotificationCenter.default.addObserver(forName: AVAudioSession.didBecomeInactiveNotification, object: nil,
                                                   queue: nil) { [weak self] note in
                let context = note.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                guard context?.source == .system else { return }
                VoiceAudioQueue.queue.async { self?.isActive = false }
            },
        ]
    }

    /// Turns it on if it isn't; false if it can't be. Call on `VoiceAudioQueue`.
    func activate() -> Bool {
        guard !isActive else { return true }
        let session = AVAudioSession.sharedInstance()
        do {
            if session.category != .playAndRecord || session.categoryOptions != Self.options {
                try session.setCategory(.playAndRecord, mode: .default, options: Self.options)
            }
            try session.setActive(true)
            isActive = true
        } catch {
            return false
        }
        return true
    }

    /// Turns it off, letting other apps' sound go on, once the room closes or the app leaves the
    /// screen. The microphone must be stopped first.
    func deactivate() {
        VoiceAudioQueue.queue.async { [self] in
            guard isActive else { return }
            isActive = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}

// MARK: - Listening

/// The voice page's microphone: while it is on, it hears everything and keeps what is worth
/// sending (see `VoiceCapture`), reporting how loud it is now for the wave and whether there is
/// something to send. Taking the recording encodes it and starts over. It runs only while the page
/// asks it to, which the page does while it shows in an active app. There is one microphone, so
/// there is one listener; the microphone itself starts and stops on `VoiceAudioQueue`.
@MainActor
@Observable
final class VoiceListener {
    static let shared = VoiceListener()

    enum Permission { case undetermined, denied, granted }

    private(set) var permission: Permission = VoiceListener.currentPermission
    /// How loud it is now, from 0 (a quiet room) to 1 (loud speech close by), rising at once and
    /// falling more slowly, for the wave. It changes ten times a second.
    private(set) var level: Double = 0
    /// Something worth sending has been heard since listening started or the last send.
    private(set) var hasSound = false

    @ObservationIgnored private let engine = VoiceEngine()
    @ObservationIgnored private let sink = VoiceSink(sampleRate: VoiceFile.sampleRate)
    @ObservationIgnored private let observers = NotificationTokens()
    /// The page wants it on: it is showing, in an active app.
    @ObservationIgnored private var wantsToRun = false
    /// A voice message is playing, which the microphone would hear.
    @ObservationIgnored private var isPaused = false
    /// Goes up each time what was heard is taken or dropped; updates from the audio thread made
    /// before that are ignored, so they can't bring back the Send button after sending.
    @ObservationIgnored private var generation = 0

    private var shouldRun: Bool { wantsToRun && !isPaused && permission == .granted }

    private init() {
        let center = NotificationCenter.default
        observers.tokens = [
            // A call or another app took the microphone (the system ending the session, not the
            // app): what was heard is dropped, and the microphone starts again once the system says
            // it may, or the next time the page asks.
            center.addObserver(forName: AVAudioSession.didBecomeInactiveNotification, object: nil, queue: .main) { [weak self] note in
                let context = note.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                guard context?.source == .system else { return }
                MainActor.assumeIsolated { self?.interrupted() }
            },
            center.addObserver(forName: AVAudioSession.resumptionRecommendationNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.sync() }
            },
            // A new route (headphones in or out) stops the engine; it starts afresh with the new input.
            center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine.engine, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.sync(restart: true) }
            },
        ]
    }

    private static var currentPermission: Permission {
        switch AVAudioApplication.shared.recordPermission {
        case .granted: .granted
        case .denied: .denied
        default: .undetermined
        }
    }

    /// Reads the permission again, after a visit to Settings.
    func refreshPermission() {
        permission = Self.currentPermission
        sync()
    }

    func requestPermission() async {
        _ = await AVAudioApplication.requestRecordPermission()
        refreshPermission()
    }

    /// Turns listening on or off, starting over either way: turning it off pauses the microphone,
    /// keeping its hardware so it starts again quickly, and anything still on its way from it is
    /// dropped with the rest.
    func setRunning(_ running: Bool) {
        wantsToRun = running
        discard()
        sync()
    }

    /// Stops listening and lets go of the microphone's hardware, before the session is turned off
    /// (the room closing or covered, the app leaving the screen).
    func stopMicrophone() {
        wantsToRun = false
        interrupted()
    }

    /// Stops hearing while a voice message plays, keeping what was heard, and goes on after.
    func setPaused(_ paused: Bool) {
        isPaused = paused
        sync()
    }

    /// The recording to send, encoded, or nil when nothing worth sending was heard. Listening
    /// starts over at once.
    func take() async -> PickedVoice? {
        generation += 1
        guard let samples = sink.take(generation: generation) else { return nil }
        hasSound = false
        let rate = VoiceFile.sampleRate
        guard let url = await Task.detached(priority: .userInitiated, operation: { VoiceFile.encode(samples, sampleRate: rate) }).value
        else { return nil }
        return PickedVoice(url: url, duration: VoiceCapture.duration(of: samples.count, sampleRate: rate))
    }

    private func discard() {
        generation += 1
        sink.reset(generation: generation)
        hasSound = false
        level = 0
    }

    /// The system stopped the microphone, or it is about to be let go: what was heard is dropped
    /// and the engine is cleared, so its next start sets it up afresh.
    private func interrupted() {
        discard()
        let engine = engine
        VoiceAudioQueue.queue.async { engine.reset() }
    }

    /// Starts or pauses the microphone to match what is wanted, off the main thread, turning the
    /// session on first if it isn't. Starting one that runs, or pausing one that doesn't, does
    /// nothing; one that can't start (during a call) is tried again the next time.
    private func sync(restart: Bool = false) {
        let run = shouldRun, engine = engine, sink = sink
        if !run { level = 0 }
        let report: @Sendable (VoiceSink.Update) -> Void = { [weak self] update in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.receive(update) } }
        }
        VoiceAudioQueue.queue.async {
            if restart { engine.reset() }
            if !run {
                engine.stop()
            } else if VoiceSession.shared.activate() {
                _ = engine.start(sink: sink, report: report)
            }
        }
    }

    private func receive(_ update: VoiceSink.Update) {
        guard shouldRun, update.generation == generation else { return }
        // -60 dBFS (silence) to -10 dBFS (loud speech close by), rising at once and halving each
        // tenth of a second.
        let decibels = 20 * log10(max(Double(update.loudness), 1e-6))
        let target = min(1, max(0, (decibels + 60) / 50))
        level = update.isFull ? 0 : target > level ? target : max(target, level * 0.5)
        if hasSound != update.hasSound { hasSound = update.hasSound }
    }
}

/// Block-based notification observers, removed when their owner goes.
nonisolated final class NotificationTokens: @unchecked Sendable {
    var tokens: [NSObjectProtocol] = []

    deinit {
        tokens.forEach(NotificationCenter.default.removeObserver)
    }
}

/// The microphone, started and stopped only on `VoiceAudioQueue`.
nonisolated final class VoiceEngine: @unchecked Sendable {
    let engine = AVAudioEngine()
    private var isRunning = false
    /// Started since it was last cleared. One never started is left alone: setting up its input
    /// could take the audio session, and with it other apps' sound.
    private var isSetUp = false

    /// Taps the microphone into the sink and starts, unless it runs already; false if it can't.
    func start(sink: VoiceSink, report: @escaping @Sendable (VoiceSink.Update) -> Void) -> Bool {
        guard !isRunning else { return true }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0, sink.prepare(from: format) else { return false }
        do {
            // A tenth of a second at a time, the shortest the system offers; the wave eases between.
            // The throwing tap (iOS 27) has no Swift overlay yet; it imports with an empty `error`.
            try input.__installTap(onBus: 0, bufferSize: AVAudioFrameCount(format.sampleRate / 10), format: format,
                                   error: (), block: sink.tapBlock(report: report))
        } catch {
            return false
        }
        do {
            try engine.start()
            isRunning = true
            isSetUp = true
            return true
        } catch {
            input.removeTap(onBus: 0)
            return false
        }
    }

    /// Paused rather than stopped, so it keeps its hardware set up and starts again quickly; nothing
    /// if it isn't running.
    func stop() {
        guard isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.pause()
        isRunning = false
    }

    /// Stopped for good (an interruption, a new route, the session about to be turned off):
    /// cleared so it starts afresh, set up for the microphone in use then.
    func reset() {
        guard isSetUp else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
        isSetUp = false
    }
}

/// Where the microphone's audio goes on the audio thread: turned into mono samples at the
/// recording's rate and added to the capture, under a lock, since the page takes it on the main
/// thread.
nonisolated final class VoiceSink: @unchecked Sendable {
    struct Update: Sendable {
        let loudness: Float
        let hasSound: Bool
        let isFull: Bool
        /// Which capture it describes; see `VoiceListener.generation`.
        let generation: Int
    }

    private let lock = NSLock()
    private var capture: VoiceCapture
    private var generation = 0
    private var converter: AVAudioConverter?
    private let target: AVAudioFormat

    init(sampleRate: Double) {
        capture = VoiceCapture(sampleRate: sampleRate)
        target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false)!
    }

    /// Sets up the conversion from the microphone's format; false if it can't be.
    func prepare(from format: AVAudioFormat) -> Bool {
        lock.withLock {
            if converter?.inputFormat != format { converter = AVAudioConverter(from: format, to: target) }
            return converter != nil
        }
    }

    func take(generation: Int) -> [Float]? {
        lock.withLock {
            self.generation = generation
            return capture.take()
        }
    }

    func reset(generation: Int) {
        lock.withLock {
            self.generation = generation
            capture.reset()
        }
    }

    /// The tap's block, made here so it runs on the audio thread rather than the main actor.
    func tapBlock(report: @escaping @Sendable (Update) -> Void) -> AVAudioNodeTapBlock {
        { [self] buffer, _ in
            guard let samples = convert(buffer) else { return }
            let update = lock.withLock {
                let loudness = capture.append(samples)
                return Update(loudness: loudness, hasSound: capture.hasSound, isFull: capture.isFull, generation: generation)
            }
            report(update)
        }
    }

    private func convert(_ buffer: AVAudioPCMBuffer) -> [Float]? {
        guard let converter = lock.withLock({ converter }) else { return nil }
        let ratio = target.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return nil }
        var given = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if given {
                status.pointee = .noDataNow
                return nil
            }
            given = true
            status.pointee = .haveData
            return buffer
        }
        guard error == nil, let channel = output.floatChannelData?[0] else { return nil }
        return Array(UnsafeBufferPointer(start: channel, count: Int(output.frameLength)))
    }
}

// MARK: - Files

/// Voice recordings as files: written as SimpleX's apps record them (AAC in an M4A file, mono,
/// 16 kHz, about 32 kbps, so a minute is about 240 KB), and read back as a waveform for bubbles.
nonisolated enum VoiceFile {
    static let sampleRate: Double = 16_000

    /// Writes the samples to a new temporary file and returns it; nil if it can't be written.
    static func encode(_ samples: [Float], sampleRate: Double) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "voice-\(UUID().uuidString).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 32_000,
        ]
        guard let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false),
              let file = try? AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        else { return nil }
        let chunk = Int(sampleRate)
        var start = 0
        do {
            while start < samples.count {
                let count = min(chunk, samples.count - start)
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
                      let channel = buffer.floatChannelData?[0] else { return nil }
                samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress! + start, count: count) }
                buffer.frameLength = AVAudioFrameCount(count)
                try file.write(from: buffer)
                start += count
            }
            file.close()
            return url
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    /// How loud each of `count` equal stretches of the recording is, from 0 to 1, scaled so its
    /// loudest stretch is 1; nil if it can't be read. It reads a second at a time, so a long
    /// recording in a rich format from another app never sits in memory whole.
    static func waveform(of url: URL, count: Int = 48) -> [Float]? {
        guard let file = try? AVAudioFile(forReading: url), file.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                            frameCapacity: AVAudioFrameCount(max(1, file.processingFormat.sampleRate)))
        else { return nil }
        let total = file.length
        var sums = [Float](repeating: 0, count: count)
        var counts = [Int](repeating: 0, count: count)
        var position: Int64 = 0
        while position < total {
            guard (try? file.read(into: buffer)) != nil, buffer.frameLength > 0,
                  let channel = buffer.floatChannelData?[0] else { break }
            for frame in 0..<Int(buffer.frameLength) {
                let bucket = min(count - 1, Int((position + Int64(frame)) * Int64(count) / total))
                sums[bucket] += channel[frame] * channel[frame]
                counts[bucket] += 1
            }
            position += Int64(buffer.frameLength)
        }
        var levels = zip(sums, counts).map { sum, frames in frames > 0 ? (sum / Float(frames)).squareRoot() : 0 }
        let loudest = levels.max() ?? 0
        guard loudest > 0 else { return levels }
        // A square root lifts quiet parts, so speech reads as a shape rather than a few spikes.
        levels = levels.map { ($0 / loudest).squareRoot() }
        return levels
    }
}

/// Waveforms read from voice recordings, kept while the app runs, by file. A bubble reads its own
/// when it appears, so measuring rows or loading a room reads nothing; one that can't be read is
/// kept as empty, so it isn't read again.
@MainActor
enum VoiceWaveforms {
    private static var known: [URL: [Float]] = [:]

    /// The waveform already read, if it has been: empty when it couldn't be.
    static func cached(_ url: URL) -> [Float]? { known[url] }

    /// The waveform, read in the background the first time it's asked for.
    static func levels(for url: URL) async -> [Float] {
        if let levels = known[url] { return levels }
        let levels = await Task.detached(priority: .utility) { VoiceFile.waveform(of: url) ?? [] }.value
        known[url] = levels
        return levels
    }
}

// MARK: - Playing

/// Plays voice messages in their bubbles, one at a time: starting one stops another. Bubbles read
/// which is playing and how far it has got.
@MainActor
@Observable
final class VoicePlayer: NSObject, AVAudioPlayerDelegate {
    static let shared = VoicePlayer()

    /// The message playing or paused part way; nil when none is.
    private(set) var messageID: String?
    private(set) var isPlaying = false
    /// How far it has got, in seconds.
    private(set) var elapsed: TimeInterval = 0
    private(set) var duration: TimeInterval = 0

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Timer?
    @ObservationIgnored private let observers = NotificationTokens()

    private override init() {
        super.init()
        observers.tokens = [
            // A call or another app took the sound, which pauses the player without a word: it
            // shows as paused where it was, to play on with a tap.
            NotificationCenter.default.addObserver(forName: AVAudioSession.didBecomeInactiveNotification, object: nil,
                                                   queue: .main) { [weak self] note in
                let context = note.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                guard context?.source == .system else { return }
                MainActor.assumeIsolated { self?.pause() }
            },
            // Headphones unplugged or disconnected: it pauses, as iOS apps do, rather than going
            // on out loud from the speaker.
            NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil,
                                                   queue: .main) { [weak self] note in
                let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                    .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
                guard reason == .oldDeviceUnavailable else { return }
                MainActor.assumeIsolated { self?.pause() }
            },
        ]
    }

    /// Plays the message's recording, or pauses it if it is the one playing.
    func toggle(_ id: String, url: URL) {
        if messageID == id {
            isPlaying ? pause() : resume()
        } else {
            play(id, url: url, from: 0)
        }
    }

    /// Plays from a point given as a fraction of its length; starts it if it isn't the current one.
    func seek(_ id: String, url: URL, to fraction: Double) {
        guard messageID == id, let player else {
            play(id, url: url, from: fraction)
            return
        }
        player.currentTime = fraction * player.duration
        elapsed = player.currentTime
        if !isPlaying { resume() }
    }

    func stop() {
        player?.stop()
        player = nil
        messageID = nil
        elapsed = 0
        setPlaying(false)
    }

    private func play(_ id: String, url: URL, from fraction: Double) {
        stop()
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.delegate = self
        self.player = player
        messageID = id
        duration = player.duration
        player.currentTime = fraction * player.duration
        elapsed = player.currentTime
        resume()
    }

    private func resume() {
        guard player != nil else { return }
        setPlaying(true)
        // Once the session is on, which happens in order on the audio queue. If it can't be (during
        // a call) or the player won't start, it shows as paused again.
        VoiceAudioQueue.queue.async {
            let isOn = VoiceSession.shared.activate()
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard self.isPlaying else { return }
                    if !isOn || self.player?.play() != true { self.pause() }
                }
            }
        }
    }

    private func pause() {
        player?.pause()
        setPlaying(false)
    }

    private func setPlaying(_ playing: Bool) {
        isPlaying = playing
        ticker?.invalidate()
        ticker = nil
        guard playing else { return }
        let ticker = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let player = self.player else { return }
                self.elapsed = player.currentTime
            }
        }
        // In every run loop mode, so progress keeps moving while the conversation scrolls.
        RunLoop.main.add(ticker, forMode: .common)
        self.ticker = ticker
    }

    nonisolated func audioPlayerDidFinishPlaying(_ finished: AVAudioPlayer, successfully flag: Bool) {
        stopIfCurrent(finished)
    }

    /// A recording that can't be decoded stops as if it had ended.
    nonisolated func audioPlayerDecodeErrorDidOccur(_ failed: AVAudioPlayer, error: (any Error)?) {
        stopIfCurrent(failed)
    }

    nonisolated private func stopIfCurrent(_ ended: AVAudioPlayer) {
        let id = ObjectIdentifier(ended)
        Task { @MainActor in
            // Only the player still current: another message may have started meanwhile.
            guard let player = self.player, ObjectIdentifier(player) == id else { return }
            self.stop()
        }
    }
}
#endif
