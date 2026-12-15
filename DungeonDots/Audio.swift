//  Audio.swift
//  Sound effects made by a tiny synthesizer (no sound files) + iPhone haptics.

import AVFoundation
import UIKit

/// Makes short "blip" sounds by computing the waveform ourselves and playing it
/// through AVAudioEngine. Each distinct sound is generated once and cached.
final class Synth {
    static let shared = Synth()

    enum Wave { case triangle, square, saw }

    var muted = false { didSet { updateMusicVolume() } }
    /// Background music has its own switch (parents can turn it off in settings) and its own volume.
    var musicEnabled = true { didSet { updateMusicVolume() } }
    /// How loud the tune is next to the sound effects (0...1). Kept low: it is a background tune.
    let musicVolume: Float = 0.3
    /// A pentatonic scale always sounds happy, in any order — perfect for random chains.
    let scale: [Double] = [523, 587, 659, 784, 880, 1047, 1175, 1319, 1568, 1760, 2093]

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []   // several voices so sounds can overlap
    private var nextPlayer = 0
    private var cache: [String: AVAudioPCMBuffer] = [:]
    private let musicPlayer = AVAudioPlayerNode()
    private var musicBuffer: AVAudioPCMBuffer?
    private var musicStarted = false
    private var duckLevel: Float = 1            // 1 = full, <1 while ducked under a fanfare
    private var duckToken = 0

    private init() {
        // .ambient = mixes with other audio and respects the silent switch
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        engine.attach(musicPlayer)
        engine.connect(musicPlayer, to: engine.mainMixerNode, format: format)
        for _ in 0..<12 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        // iOS stops the engine when the app goes to the background, headphones change, etc.
        let nc = NotificationCenter.default
        _ = nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            self?.wake()
        }
        _ = nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            self?.wake()
        }
    }

    /// Start (or restart) the engine. Cheap to call often.
    func wake() {
        if engine.isRunning { return }
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            players.forEach { $0.play() }
            if musicStarted { musicPlayer.play() }       // the engine restarted: pick the tune back up
        } catch {
            print("Audio failed to start: \(error)")
        }
    }

    /// Play one note. `slideTo` bends the pitch toward another frequency (used for thumps and roars).
    func tone(_ freq: Double, _ dur: Double = 0.15, _ wave: Wave = .triangle,
              vol: Float = 0.18, delay: Double = 0, slideTo: Double? = nil) {
        guard !muted else { return }
        wake()
        guard engine.isRunning, let buf = buffer(freq, dur, wave, vol, slideTo) else { return }
        let p = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        let play = {
            p.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
            if !p.isPlaying { p.play() }
        }
        if delay > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: play) } else { play() }
    }

    /// Build the samples for one note: a waveform shaped by a fast fade-out ("envelope").
    private func buffer(_ freq: Double, _ dur: Double, _ wave: Wave, _ vol: Float, _ slideTo: Double?) -> AVAudioPCMBuffer? {
        let key = "\(freq)-\(dur)-\(wave)-\(vol)-\(slideTo ?? 0)"
        if let cached = cache[key] { return cached }
        let rate = format.sampleRate
        let frames = AVAudioFrameCount(dur * rate)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        var phase = 0.0
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            let f = slideTo.map { freq * pow($0 / freq, t / dur) } ?? freq   // smooth pitch bend
            phase += 2 * .pi * f / rate
            let s: Double
            switch wave {
            case .triangle: s = 2 / .pi * asin(sin(phase))
            case .square:   s = sin(phase) >= 0 ? 0.6 : -0.6
            case .saw:      let x = phase / (2 * .pi); s = 2 * (x - floor(x + 0.5)) * 0.7
            }
            let attack = min(1, t / 0.004)              // 4ms fade-in stops a click
            let fade = exp(-6.9 * t / dur)              // falls to ~0.1% by the end
            data[i] = Float(s * attack * fade) * vol
        }
        cache[key] = buf
        return buf
    }

    // MARK: Background music

    /// Start the looping tune (safe to call more than once). The score is rendered off the main thread.
    func startMusic() {
        #if targetEnvironment(simulator)
        // The Simulator plays through the Mac's speakers, and the same tune on a loop gets old during testing, so it stays
        // silent there. Sound effects still play. Launch with `SIMCTL_CHILD_DD_MUSIC=1` to hear the tune on a simulator.
        guard ProcessInfo.processInfo.environment["DD_MUSIC"] != nil else { return }
        #endif
        guard !musicStarted else { return }
        musicStarted = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let samples = MusicScore.render(sampleRate: 44_100)
            DispatchQueue.main.async {
                guard let self,
                      let buf = AVAudioPCMBuffer(pcmFormat: self.format, frameCapacity: AVAudioFrameCount(samples.count)),
                      let data = buf.floatChannelData?[0] else { return }
                buf.frameLength = AVAudioFrameCount(samples.count)
                for (i, s) in samples.enumerated() { data[i] = s }
                self.musicBuffer = buf
                self.wake()
                self.musicPlayer.scheduleBuffer(buf, at: nil, options: .loops, completionHandler: nil)
                self.updateMusicVolume()
                if self.engine.isRunning { self.musicPlayer.play() }
            }
        }
    }

    private func updateMusicVolume() {
        musicPlayer.volume = (muted || !musicEnabled) ? 0 : musicVolume * duckLevel
    }

    /// Dip the tune under a fanfare (or any big sound), then bring it back up smoothly.
    func duckMusic(for seconds: Double, to level: Float = 0.15) {
        duckToken += 1
        let token = duckToken
        duckLevel = level
        updateMusicVolume()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self, self.duckToken == token else { return }   // a later duck took over
            self.rampDuck(to: 1, over: 0.8, token: token)
        }
    }

    private func rampDuck(to target: Float, over seconds: Double, token: Int) {
        let steps = 16
        let start = duckLevel
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds * Double(i) / Double(steps)) { [weak self] in
                guard let self, self.duckToken == token else { return }
                self.duckLevel = start + (target - start) * Float(i) / Float(steps)
                self.updateMusicVolume()
            }
        }
    }

    // MARK: Named sounds

    func note(_ i: Int) { tone(scale[min(max(i, 0), scale.count - 1)], 0.16) }
    func chime() { for (n, k) in [2, 4, 6].enumerated() { tone(scale[k], 0.18, vol: 0.12, delay: Double(n) * 0.06) } }
    func loopChord() { for (n, k) in [3, 5, 7].enumerated() { tone(scale[k], 0.4, vol: 0.14, delay: Double(n) * 0.05) } }
    func hit() { tone(200 + Double(Int.random(in: 0..<4)) * 15, 0.14, .square, vol: 0.07, slideTo: 90) }
    /// A soft rising "all better" tune for when the monster heals (gentler than `chime`)
    func heal() { for (n, k) in [1, 3, 5].enumerated() { tone(scale[k], 0.16, .triangle, vol: 0.08, delay: Double(n) * 0.07) } }
    /// Three rising bells announce the helper before the impact sound.
    func starfall() {
        for (i, pitch) in [659.25, 987.77, 1318.51].enumerated() {
            tone(pitch, 0.24, vol: 0.07, delay: Double(i) * 0.08)
        }
    }

    func zing() { tone(880, 0.2, .square, vol: 0.06, delay: 0.03, slideTo: 1400) }
    /// A bomb going off: a low boom with a bright crack on top
    func boom() {
        tone(110, 0.5, .saw, vol: 0.14, slideTo: 40)
        tone(70, 0.45, .square, vol: 0.08, delay: 0.02, slideTo: 30)
        tone(1200, 0.1, .square, vol: 0.05, slideTo: 300)
    }
    /// Bat wings flapping as two treasures swap places
    func flap() { for (n, f) in [700.0, 900, 700, 950].enumerated() { tone(f, 0.07, .triangle, vol: 0.07, delay: Double(n) * 0.06, slideTo: f * 0.8) } }
    /// A ghost sneaking up: a wobbly falling "ooOOoo"
    /// A soft two-note "watch out!" (a happy one, not a scary one): the boss is about to do something
    func tell() { tone(scale[5], 0.1, .triangle, vol: 0.07); tone(scale[2], 0.16, .triangle, vol: 0.07, delay: 0.11) }
    /// A jumbled little run of notes: the boss re-dealing the board
    func scramble() { for (n, k) in [4, 1, 5, 2, 6].enumerated() { tone(scale[k], 0.09, .triangle, vol: 0.07, delay: Double(n) * 0.05) } }
    func spook() { tone(700, 0.5, .triangle, vol: 0.08, slideTo: 300); tone(520, 0.5, .triangle, vol: 0.05, delay: 0.08, slideTo: 250) }
    /// The ghost's treasures popping back into view: a bright little rising ping
    func peek() { tone(scale[3], 0.12, vol: 0.09); tone(scale[6], 0.18, vol: 0.09, delay: 0.08) }
    /// Goo landing on a treasure: a wet squelch
    func splat() { tone(260, 0.16, .triangle, vol: 0.09, slideTo: 90); tone(180, 0.2, .square, vol: 0.04, delay: 0.04, slideTo: 70) }
    /// Goo wiping off: a quick bright pop
    func wipe() { tone(500, 0.1, .triangle, vol: 0.07, slideTo: 900) }
    /// A key turning in a lock: two rising clinks, then a sparkle
    func unlock() {
        tone(660, 0.1, .square, vol: 0.06)
        tone(990, 0.12, .square, vol: 0.06, delay: 0.1)
        for (n, k) in [4, 6, 8].enumerated() { tone(scale[min(k, scale.count - 1)], 0.2, vol: 0.1, delay: 0.25 + Double(n) * 0.07) }
    }
    /// A bomb appearing on the board
    func fuse() { tone(500, 0.25, .triangle, vol: 0.07, slideTo: 1100); tone(1100, 0.12, .square, vol: 0.04, delay: 0.2) }
    /// A pair of lights joining up: a bright rising two-note ping
    func lightOn() { tone(scale[4], 0.2, vol: 0.12); tone(scale[7], 0.35, vol: 0.12, delay: 0.09) }
    /// The beam leaving a finished path for the monster
    func beam() { tone(500, 0.4, .saw, vol: 0.06, slideTo: 1700); tone(1000, 0.3, .triangle, vol: 0.08, delay: 0.1, slideTo: 2000) }
    /// A monster landing after its drop-in: a soft thump
    func land() { tone(150, 0.14, .triangle, vol: 0.12, slideTo: 70) }
    /// A boss's footstep: heavy and low
    func step() { tone(90, 0.1, .square, vol: 0.07, slideTo: 55) }
    /// A friendly little "hello!" as the monster waves
    func hello() { tone(scale[2], 0.1, vol: 0.1); tone(scale[5], 0.16, vol: 0.1, delay: 0.1) }
    func crumble() { tone(300, 0.12, .square, vol: 0.05, slideTo: 120) }
    func roar() { tone(130, 0.55, .saw, vol: 0.12, slideTo: 55); tone(98, 0.55, .square, vol: 0.06, delay: 0.05, slideTo: 45) }
    func fanfare(delay: Double = 0) {
        duckMusic(for: 1.4 + delay)            // the tune steps back so the fanfare shines
        for (n, k) in [0, 2, 4, 5, 7, 10].enumerated() { tone(scale[k], 0.3, vol: 0.16, delay: delay + Double(n) * 0.1) }
    }
}

/// Little buzzes on iPhone (iPads don't have a haptic motor, so these do nothing there).
enum Haptics {
    /// Parents can switch buzzing off in settings (GameState keeps this in sync and saves it)
    static var enabled = true
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let notify = UINotificationFeedbackGenerator()

    static func tick() { if enabled { light.impactOccurred(intensity: 0.7) } }      // each dot you add
    static func pop() { if enabled { medium.impactOccurred() } }                    // a chain clears
    static func thump() { if enabled { heavy.impactOccurred() } }                   // boss stomp, weakness hit
    static func success() { if enabled { notify.notificationOccurred(.success) } }  // room cleared
}
