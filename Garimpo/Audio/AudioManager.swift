import AVFoundation
import Foundation

/// Plays the synthesised effects and music through AVAudioEngine.
///
/// Audio is optional: if there is no output device or the engine fails to start, every call
/// becomes a no-op and the game keeps running silently. Set `GARIMPO_DISABLE_AUDIO=1` to force
/// that path.
@MainActor
final class AudioManager: NSObject {
    private(set) var isAvailable = false
    private(set) var statusMessage = "audio não iniciado"

    private let engine = AVAudioEngine()
    private var format: AVAudioFormat?
    private var effectPlayers: [AVAudioPlayerNode] = []
    private let musicPlayer = AVAudioPlayerNode()
    private var effectBuffers: [SoundEffect: AVAudioPCMBuffer] = [:]
    private var musicBuffers: [MusicTrack: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var lastPlayed: [SoundEffect: TimeInterval] = [:]
    private(set) var currentTrack: MusicTrack = .none
    private var musicPaused = false

    var preferences: GamePreferences {
        didSet { applyVolumes() }
    }

    static let effectVoices = 10

    init(preferences: GamePreferences) {
        self.preferences = preferences
        super.init()
        if ProcessInfo.processInfo.environment["GARIMPO_DISABLE_AUDIO"] == "1" {
            statusMessage = "audio desativado por GARIMPO_DISABLE_AUDIO"
            return
        }
        setUp()
    }

    private func setUp() {
        let output = engine.outputNode.outputFormat(forBus: 0)
        guard output.sampleRate > 0, output.channelCount > 0 else {
            statusMessage = "nenhum dispositivo de saída de áudio"
            return
        }
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: Synth.sampleRate, channels: 1) else {
            statusMessage = "formato de áudio indisponível"
            return
        }
        format = fmt
        for _ in 0..<Self.effectVoices {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: fmt)
            effectPlayers.append(player)
        }
        engine.attach(musicPlayer)
        engine.connect(musicPlayer, to: engine.mainMixerNode, format: fmt)

        for effect in SoundEffect.allCases {
            effectBuffers[effect] = makeBuffer(effect.render(), format: fmt)
        }
        for track in [MusicTrack.main, .hunt] {
            musicBuffers[track] = makeBuffer(MusicComposer.render(track), format: fmt)
        }

        NotificationCenter.default.addObserver(self, selector: #selector(engineConfigurationChanged(_:)),
                                               name: .AVAudioEngineConfigurationChange, object: engine)
        startEngine()
        applyVolumes()
    }

    private func startEngine() {
        do {
            engine.prepare()
            try engine.start()
            isAvailable = true
            statusMessage = "áudio ativo"
        } catch {
            isAvailable = false
            statusMessage = "falha ao iniciar o áudio: \(error.localizedDescription)"
            NSLog("Garimpo: %@", statusMessage)
        }
    }

    @objc private func engineConfigurationChanged(_ note: Notification) {
        // Output device changed (headphones, display audio...): restart and resume the music.
        let track = currentTrack
        currentTrack = .none
        startEngine()
        if isAvailable, track != .none {
            playMusic(track)
            if musicPaused { musicPlayer.pause() }
        }
    }

    private func makeBuffer(_ samples: [Float], format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            channel.update(from: src.baseAddress!, count: samples.count)
        }
        return buffer
    }

    private func applyVolumes() {
        guard format != nil else { return }
        let master = preferences.isMuted ? 0 : Float(preferences.masterVolume)
        engine.mainMixerNode.outputVolume = master
        for player in effectPlayers { player.volume = Float(preferences.effectsVolume) }
        musicPlayer.volume = preferences.musicEnabled ? Float(preferences.musicVolume) : 0
    }

    // MARK: - Effects

    func play(_ effect: SoundEffect) {
        guard isAvailable, !preferences.isMuted, let buffer = effectBuffers[effect], !effectPlayers.isEmpty else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastPlayed[effect], now - last < effect.minimumInterval { return }
        lastPlayed[effect] = now
        let player = effectPlayers[nextPlayer]
        nextPlayer = (nextPlayer + 1) % effectPlayers.count
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    // MARK: - Music

    func playMusic(_ track: MusicTrack) {
        guard isAvailable else {
            currentTrack = track
            return
        }
        if track == currentTrack, !musicPaused, musicPlayer.isPlaying { return }
        currentTrack = track
        musicPaused = false
        musicPlayer.stop()
        guard track != .none, let buffer = musicBuffers[track] else { return }
        musicPlayer.scheduleBuffer(buffer, at: nil, options: [.loops], completionHandler: nil)
        musicPlayer.play()
    }

    func stopMusic() {
        currentTrack = .none
        musicPaused = false
        guard isAvailable else { return }
        musicPlayer.stop()
    }

    func pauseMusic() {
        guard isAvailable, currentTrack != .none, !musicPaused else { return }
        musicPaused = true
        musicPlayer.pause()
    }

    func resumeMusic() {
        guard isAvailable, musicPaused else { return }
        musicPaused = false
        musicPlayer.play()
    }

    /// Stops every effect voice (used when pausing).
    func silenceEffects() {
        guard isAvailable else { return }
        effectPlayers.forEach { $0.stop() }
    }
}
