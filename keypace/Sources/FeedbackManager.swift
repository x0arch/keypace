import AVFoundation
import CoreHaptics
import QuartzCore
import UIKit

@MainActor
enum FeedbackManager {
    private static let supportsHaptics: Bool = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private static var engine: CHHapticEngine?
    private static var tapPlayer: CHHapticPatternPlayer?
    private static var errorPlayer: CHHapticPatternPlayer?
    private static var isEngineRunning: Bool = false
    private static var isStartingEngine: Bool = false
    private static var lastTapTime: CFTimeInterval = 0

    private static let selectionGen = UISelectionFeedbackGenerator()
    private static let lightImpactGen = UIImpactFeedbackGenerator(style: .light)

    // Polyphonic AVAudioEngine pool for sub-2ms non-blocking mechanical key sounds
    private static var audioEngine: AVAudioEngine?
    private static var playerNodes: [AVAudioPlayerNode] = []
    private static var nextNodeIndex: Int = 0
    private static var clickBuffer: AVAudioPCMBuffer?
    private static var softBuffer: AVAudioPCMBuffer?
    private static var isAudioConfigured: Bool = false

    static func selectionTick() {
        selectionGen.selectionChanged()
        selectionGen.prepare()
    }

    static func lightImpact() {
        lightImpactGen.impactOccurred(intensity: 0.65)
        lightImpactGen.prepare()
    }

    static func prepare() {
        selectionGen.prepare()
        lightImpactGen.prepare()
        prepareHaptics()
    }

    static func prepareAudioIfNeeded() {
        if !isAudioConfigured {
            setupAudioEngine()
        }
        if let audioEngine, !audioEngine.isRunning {
            try? AVAudioSession.sharedInstance().setActive(true, options: [])
            try? audioEngine.start()
        }
    }

    static func previewSound(_ keySound: KeySound) {
        guard keySound != .off else { return }
        prepareAudioIfNeeded()
        playKeySound(keySound)
    }

    private static func prepareHaptics() {
        guard supportsHaptics else { return }

        if engine == nil {
            do {
                let haptics = try CHHapticEngine()
                haptics.playsHapticsOnly = true
                haptics.isAutoShutdownEnabled = true
                haptics.resetHandler = { [weak haptics] in
                    Task { @MainActor in
                        Self.isEngineRunning = false
                        Self.isStartingEngine = false
                        Self.rebuildPlayers(for: haptics)
                        haptics?.start { err in
                            Task { @MainActor in
                                Self.isEngineRunning = (err == nil)
                            }
                        }
                    }
                }
                haptics.stoppedHandler = { _ in
                    Task { @MainActor in
                        Self.isEngineRunning = false
                        Self.isStartingEngine = false
                    }
                }
                engine = haptics
                rebuildPlayers(for: haptics)
            } catch {
                engine = nil
            }
        }

        if let engine, !isEngineRunning && !isStartingEngine {
            isStartingEngine = true
            engine.start { err in
                Task { @MainActor in
                    Self.isStartingEngine = false
                    Self.isEngineRunning = (err == nil)
                }
            }
        }
    }

    static func stopHapticsIfRunning() {
        guard let engine, isEngineRunning || isStartingEngine else { return }
        isStartingEngine = false
        isEngineRunning = false
        engine.stop(completionHandler: nil)
    }

    private static func rebuildPlayers(for haptics: CHHapticEngine?) {
        guard let haptics else { return }
        do {
            let tapEvent = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.62),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.55)
                ],
                relativeTime: 0
            )
            let tapPattern = try CHHapticPattern(events: [tapEvent], parameters: [])
            tapPlayer = try haptics.makePlayer(with: tapPattern)

            let err1 = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.82)
                ],
                relativeTime: 0
            )
            let err2 = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.82)
                ],
                relativeTime: 0.045
            )
            let errPattern = try CHHapticPattern(events: [err1, err2], parameters: [])
            errorPlayer = try haptics.makePlayer(with: errPattern)
        } catch {
            tapPlayer = nil
            errorPlayer = nil
        }
    }

    private static func setupAudioEngine() {
        isAudioConfigured = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setPreferredIOBufferDuration(0.005)
        try? session.setActive(true, options: [])

        let sampleRate = 44100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        clickBuffer = makeClickBuffer(format: format, sampleRate: sampleRate)
        softBuffer = makeSoftBuffer(format: format, sampleRate: sampleRate)

        let avEngine = AVAudioEngine()
        let mixer = avEngine.mainMixerNode
        var nodes: [AVAudioPlayerNode] = []
        for _ in 0..<4 {
            let node = AVAudioPlayerNode()
            avEngine.attach(node)
            avEngine.connect(node, to: mixer, format: format)
            nodes.append(node)
        }
        avEngine.prepare()
        try? avEngine.start()

        self.audioEngine = avEngine
        self.playerNodes = nodes
    }

    private static func makeClickBuffer(format: AVAudioFormat, sampleRate: Double) -> AVAudioPCMBuffer? {
        let count = AVAudioFrameCount(441) // ~10 ms
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
              let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = count

        var seed: UInt32 = 0x12345678
        for i in 0..<Int(count) {
            let t = Double(i) / sampleRate
            seed = seed &* 1664525 &+ 1013904223
            let noise = (Double(seed >> 16) / 32768.0) - 1.0
            let sample = (sin(2.0 * .pi * 2400.0 * t) * exp(-t * 420.0) + noise * exp(-t * 650.0)) * 0.28
            data[i] = Float(max(-1.0, min(1.0, sample)))
        }
        return buffer
    }

    private static func makeSoftBuffer(format: AVAudioFormat, sampleRate: Double) -> AVAudioPCMBuffer? {
        let count = AVAudioFrameCount(617) // ~14 ms
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count),
              let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = count

        for i in 0..<Int(count) {
            let t = Double(i) / sampleRate
            let sample = (sin(2.0 * .pi * 260.0 * t) * exp(-t * 240.0)
                + sin(2.0 * .pi * 900.0 * t) * 0.25 * exp(-t * 480.0)) * 0.36
            data[i] = Float(max(-1.0, min(1.0, sample)))
        }
        return buffer
    }

    static func keyPressed(isError: Bool, settings: AppSettings) {
        if settings.hapticKeypress {
            if isError {
                playPlayer(errorPlayer, fallbackError: true)
            } else {
                let now = CACurrentMediaTime()
                if now - lastTapTime >= 0.026 {
                    lastTapTime = now
                    playPlayer(tapPlayer, fallbackError: false)
                }
            }
        }

        if settings.keySound != .off {
            playKeySound(settings.keySound)
        }
    }

    private static func playKeySound(_ mode: KeySound) {
        prepareAudioIfNeeded()
        guard !playerNodes.isEmpty else { return }
        let buf: AVAudioPCMBuffer?
        switch mode {
        case .off:
            return
        case .click:
            buf = clickBuffer
        case .soft:
            buf = softBuffer
        }
        guard let buf else { return }
        let node = playerNodes[nextNodeIndex]
        nextNodeIndex = (nextNodeIndex + 1) % playerNodes.count
        node.scheduleBuffer(buf, at: nil, options: .interrupts)
        if !node.isPlaying {
            node.play()
        }
    }

    static func playMasteryHaptic(enabled: Bool) {
        guard enabled else { return }
        guard supportsHaptics else {
            lightImpactGen.impactOccurred(intensity: 0.9)
            return
        }
        if engine == nil {
            prepareHaptics()
        }
        guard let engine, isEngineRunning else {
            lightImpactGen.impactOccurred(intensity: 0.9)
            return
        }
        do {
            let e1 = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.50)
                ],
                relativeTime: 0.0
            )
            let e2 = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.70),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.65)
                ],
                relativeTime: 0.09
            )
            let e3 = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
                ],
                relativeTime: 0.20
            )
            let pattern = try CHHapticPattern(events: [e1, e2, e3], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            lightImpactGen.impactOccurred(intensity: 0.9)
        }
    }

    private static func playPlayer(_ player: CHHapticPatternPlayer?, fallbackError: Bool) {
        guard supportsHaptics else {
            lightImpactGen.impactOccurred(intensity: fallbackError ? 0.9 : 0.55)
            return
        }
        if engine == nil {
            prepareHaptics()
        }
        guard let engine, let player else {
            lightImpactGen.impactOccurred(intensity: fallbackError ? 0.9 : 0.55)
            return
        }
        if !isEngineRunning {
            if !isStartingEngine {
                isStartingEngine = true
                engine.start { err in
                    Task { @MainActor in
                        Self.isStartingEngine = false
                        Self.isEngineRunning = (err == nil)
                    }
                }
            }
            lightImpactGen.impactOccurred(intensity: fallbackError ? 0.85 : 0.50)
            return
        }
        do {
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            isEngineRunning = false
            lightImpactGen.impactOccurred(intensity: fallbackError ? 0.85 : 0.50)
        }
    }
}
