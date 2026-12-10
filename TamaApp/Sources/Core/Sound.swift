import AVFoundation
import QuartzCore
import UIKit

/// Tama's sounds: soft little chiptune beeps (square and triangle waves, rounded off so they never
/// shrill), made by tools/make_sounds.py. "Ambient": they mix with your music and go quiet with
/// the silent switch. Settings › Sounds turns them off.
@MainActor
final class Sound {
    static let shared = Sound()

    private let engine = AVAudioEngine()
    private var voices: [AVAudioPlayerNode] = []
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var nextVoice = 0
    private var lastPlayed: [String: CFTimeInterval] = [:]
    private let musicVoice = AVAudioPlayerNode()
    private var song: String?
    /// Silences everything for a moment (catching up on time spent away).
    var muted = false
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
        for _ in 0..<8 {
            let voice = AVAudioPlayerNode()
            engine.attach(voice)
            engine.connect(voice, to: engine.mainMixerNode, format: format)
            voices.append(voice)
        }
        engine.attach(musicVoice)
        engine.connect(musicVoice, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.5
        for url in Bundle.main.urls(forResourcesWithExtension: "wav", subdirectory: nil) ?? [] {
            guard let file = try? AVAudioFile(forReading: url),
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
                  (try? file.read(into: buffer)) != nil else { continue }
            buffers[url.deletingPathExtension().lastPathComponent] = buffer
        }
        try? engine.start()
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restart() }
        }
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restart() }
        }
    }

    private static var onScreen: Bool { UIApplication.shared.applicationState == .active }

    private func restart() {
        guard !engine.isRunning, Self.onScreen else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
    }

    func prepare() { _ = buffers.count }

    /// Plays a sound by name; the same one won't stack more than once every `gap` seconds.
    /// Some sounds come in a few takes (pat, pat2, pat3): one is picked at random.
    func play(_ name: String, volume: Float = 1, gap: Double = 0.05) {
        var take = name
        if buffers[name + "2"] != nil {
            let n = buffers[name + "3"] != nil ? 3 : 2
            let i = Int.random(in: 1...n)
            if i > 1 { take = name + "\(i)" }
        }
        // Never from the background: iOS stops the audio engine there, and starting a sound on a
        // stopped engine ends the app.
        guard Prefs.shared.sound, !muted, Self.onScreen, let buffer = buffers[take] else { return }
        let now = CACurrentMediaTime()
        if let last = lastPlayed[name], now - last < gap { return }
        lastPlayed[name] = now
        if !engine.isRunning { restart() }
        guard engine.isRunning else { return }
        let voice = voices[nextVoice]
        nextVoice = (nextVoice + 1) % voices.count
        voice.stop()
        voice.volume = volume
        voice.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        voice.play()
    }

    /// Plays a music loop quietly under the sounds (nil stops it). Follows Settings › Sounds.
    func music(_ name: String?, volume: Float = 0.35) {
        if name == song, musicVoice.isPlaying { return }
        musicVoice.stop()
        song = name
        guard let name, Prefs.shared.sound, !muted, Self.onScreen, let buffer = buffers[name] else { return }
        if !engine.isRunning { restart() }
        guard engine.isRunning else { return }
        musicVoice.volume = volume
        musicVoice.scheduleBuffer(buffer, at: nil, options: [.loops], completionHandler: nil)
        musicVoice.play()
    }
}
