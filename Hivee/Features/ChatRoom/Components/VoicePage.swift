#if os(iOS)
import SwiftUI
import UIKit

/// The bottom bar's voice page. While it is showing in an active app, it listens: where the field
/// would be, a wave that drifts gently in a quiet room and swells with any sound, speech or not.
/// Once something worth sending has been heard, a round Send button grows in beside it, like the
/// one for typed text, and sends what was heard, without the silence before the first sound or
/// after the last (a second is kept at each end). Sending starts over, so the button goes until
/// there is sound again, and for at least a second, so it can't be tapped again and again in a loud
/// place. Leaving the page, the app or the room, something covering the room (Quick Look), or a
/// call drops what was heard. Without the microphone, it says so in a line that asks for it, or
/// opens Settings once it has been turned off.
struct VoicePage: View {
    /// The bar is on this page: it listens only then.
    let isShowing: Bool
    var send: (PickedVoice) -> Void = { _ in }
    /// Where the Send button is, so a voice message sent from it starts there.
    var sourceChanged: (LaunchSource) -> Void = { _ in }
    /// Just sent: Send stays away until the recording is written, and for at least `cooldown`.
    @State private var isCoolingDown = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    private var listener: VoiceListener { .shared }

    /// The least time Send stays away after sending.
    private static let cooldown: Duration = .seconds(1)

    var body: some View {
        VoiceControls(permission: listener.permission, canSend: listener.hasSound && !isCoolingDown,
                      isShowing: isShowing, level: { listener.level },
                      ask: askForMicrophone, send: sendHeard, sourceChanged: sourceChanged)
            // Also when the room is uncovered again (Quick Look closing), which turned it off.
            .onAppear(perform: updateListening)
            .onChange(of: isShowing) { updateListening() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { listener.refreshPermission() }
                // The system turns the session off for an app off screen; turning it off first lets
                // other apps' sound go on.
                if phase == .background { turnOff() }
                updateListening()
            }
            // The microphone would hear a voice message playing; it stops while one plays.
            .onChange(of: VoicePlayer.shared.isPlaying) { _, playing in listener.setPaused(playing) }
            .onDisappear(perform: turnOff)
    }

    private func updateListening() {
        listener.setRunning(isShowing && scenePhase == .active)
    }

    /// Stops the microphone and any voice message, and turns the session off, letting other apps'
    /// sound go on.
    private func turnOff() {
        VoicePlayer.shared.stop()
        listener.stopMicrophone()
        VoiceSession.shared.deactivate()
    }

    private func askForMicrophone() {
        if listener.permission == .denied {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        } else {
            Task { await listener.requestPermission() }
        }
    }

    private func sendHeard() {
        guard !isCoolingDown else { return }
        isCoolingDown = true
        Task {
            let start = ContinuousClock.now
            if let voice = await listener.take() { send(voice) }
            try? await Task.sleep(until: start + Self.cooldown, clock: .continuous)
            isCoolingDown = false
        }
    }
}

/// What the voice page shows, from what the listener knows: the line asking for the microphone,
/// or the wave, with Send once there is something to send.
struct VoiceControls: View {
    let permission: VoiceListener.Permission
    let canSend: Bool
    /// The page is showing: the wave drifts only then.
    let isShowing: Bool
    /// How loud it is now, read by the wave alone, so only the wave redraws as it changes.
    let level: () -> Double
    var ask: () -> Void = {}
    var send: () -> Void = {}
    var sourceChanged: (LaunchSource) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let height: CGFloat = 44
        static let spacing: CGFloat = 8
    }

    var body: some View {
        Group {
            switch permission {
            case .granted: listening
            case .undetermined: askLine("Allow the microphone to send voice messages", hint: "Asks for the microphone")
            case .denied: askLine("Turn on the microphone in Settings to send voice messages", hint: "Opens Settings")
            }
        }
        .frame(maxWidth: .infinity, minHeight: Metrics.height)
    }

    /// Two lines at most, smaller when it must be, so at the largest text sizes it stays about as
    /// tall as the composer rather than making the whole bar taller.
    private func askLine(_ text: String, hint: String) -> some View {
        Button(action: ask) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, minHeight: Metrics.height)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint)
    }

    private var listening: some View {
        HStack(spacing: Metrics.spacing) {
            LevelWave(level: level, isShowing: isShowing)
                .frame(maxWidth: .infinity, minHeight: Metrics.height, maxHeight: Metrics.height)
                .accessibilityElement()
                .accessibilityLabel("Listening")
                .accessibilityValue(canSend ? "Sound heard" : "Quiet")
            if canSend {
                sendButton
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.5).combined(with: .opacity))
            }
        }
        .animation(Motion.spring(reduceMotion: reduceMotion), value: canSend)
    }

    private var sendButton: some View {
        Button(action: send) {
            Image(systemName: "arrow.up")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: Metrics.height, height: Metrics.height)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(.accentColor).interactive(), in: .circle)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            sourceChanged(LaunchSource(frame: frame, cornerRadius: Metrics.height / 2, contents: .fadeIn))
        }
        .accessibilityLabel("Send voice message")
    }
}

/// The wave at the listener's loudness, in a view of its own, so only it redraws ten times a
/// second as the loudness changes.
private struct LevelWave: View {
    let level: () -> Double
    let isShowing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let level = level()
        VoiceWave(level: level, isActive: isShowing, reduceMotion: reduceMotion)
            .animation(Motion.gentle(reduceMotion: reduceMotion), value: level)
    }
}

/// A few thin lines across the field that always drift in slow, shallow curves, and swell and
/// quicken with sound: each a smooth wave, tallest in the middle and tapering to nothing at the
/// ends, shaded from the accent blue to purple. They overlap, fainter one after another, so loud
/// sound looks layered. The drift stops while the page isn't showing. With Reduce Motion they hold
/// a still, shallow curve that only rises and falls with the sound.
struct VoiceWave: View, Animatable {
    /// How loud it is, from 0 to 1.
    var level: Double
    /// The page is showing: the lines drift only then.
    var isActive = true
    var reduceMotion = false

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    private struct Line {
        /// Its height, as a share of the most.
        let height: Double
        /// The quiet drift: cycles across the field and speed.
        let idleCycles: Double
        let idleSpeed: Double
        /// The movement sound adds: cycles across the field and speed.
        let soundCycles: Double
        let soundSpeed: Double
        let colors: [Color]
        let opacity: Double
    }

    private static let lines = [
        Line(height: 1, idleCycles: 1.1, idleSpeed: 0.9, soundCycles: 1.6, soundSpeed: 3.2,
             colors: [.blue, .indigo, .purple], opacity: 0.95),
        Line(height: 0.7, idleCycles: 1.6, idleSpeed: -0.7, soundCycles: 2.3, soundSpeed: -4.1,
             colors: [.indigo, .purple, .blue], opacity: 0.6),
        Line(height: 0.45, idleCycles: 2.1, idleSpeed: 1.2, soundCycles: 3.2, soundSpeed: 5.0,
             colors: [.purple, .blue], opacity: 0.4),
    ]

    private enum Metrics {
        static let inset: CGFloat = 18
        static let lineWidth: CGFloat = 2
        static let steps = 64
        /// How tall the quiet drift is, as a share of the most.
        static let idle: Double = 0.14
    }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !isActive)) { timeline in
            Canvas { context, size in
                let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                let width = size.width - 2 * Metrics.inset
                let middle = size.height / 2
                let reach = size.height / 2 - Metrics.lineWidth
                for line in reduceMotion ? Array(Self.lines.prefix(1)) : Self.lines {
                    var path = Path()
                    for step in 0...Metrics.steps {
                        let x = Double(step) / Double(Metrics.steps)
                        // Zero at both ends, one in the middle, with no corners.
                        let envelope = pow(sin(.pi * x), 2)
                        let turn: Double = 2 * .pi * x
                        let drift: Double = sin(turn * line.idleCycles + line.idleSpeed * time)
                        let sound: Double = sin(turn * line.soundCycles + line.soundSpeed * time)
                        let wave = Metrics.idle * drift + (1 - Metrics.idle) * level * sound
                        let point = CGPoint(x: Metrics.inset + width * x, y: middle - reach * line.height * envelope * wave)
                        step == 0 ? path.move(to: point) : path.addLine(to: point)
                    }
                    let shading = GraphicsContext.Shading.linearGradient(
                        Gradient(colors: line.colors.map { $0.opacity(line.opacity) }),
                        startPoint: CGPoint(x: Metrics.inset, y: middle),
                        endPoint: CGPoint(x: Metrics.inset + width, y: middle))
                    context.stroke(path, with: shading,
                                   style: StrokeStyle(lineWidth: Metrics.lineWidth, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#if DEBUG
/// The recorder at the bottom of a room: quiet, hearing sound, asking for the microphone, and
/// with the microphone turned off.
struct VoicePageGallery: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                controls(level: 0)
                controls(level: 0.7)
                controls(permission: .undetermined)
                controls(permission: .denied)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 24)
        }
        .background(PreviewRoomColor())
    }

    private func controls(level: Double = 0, permission: VoiceListener.Permission = .granted) -> some View {
        VoiceControls(permission: permission, canSend: level > 0, isShowing: true, level: { level })
    }
}

#Preview("States") { VoicePageGallery() }
#Preview("Dark, large text", traits: .darkLargeText(.accessibility5)) { VoicePageGallery() }
#endif

#endif
