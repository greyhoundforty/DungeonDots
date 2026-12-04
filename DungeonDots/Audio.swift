//  Audio.swift
//  Sound effects made by a tiny synthesizer (no sound files) + iPhone haptics.

import AVFoundation
import UIKit

/// Makes short "blip" sounds by computing the waveform ourselves and playing it
/// through AVAudioEngine. Each distinct sound is generated once and cached.
final class Synth {
    static let shared = Synth()

    enum Wave { case triangle, square, saw }

    var muted = false
    /// A pentatonic scale always sounds happy, in any order — perfect for random chains.
    let scale: [Double] = [523, 587, 659, 784, 880, 1047, 1175, 1319, 1568, 1760, 2093]

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []   // several voices so sounds can overlap
    private var nextPlayer = 0
    private var cache: [String: AVAudioPCMBuffer] = [:]

    private init() {
        // .ambient = mixes with other audio and respects the silent switch
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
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

    // MARK: Named sounds

    func note(_ i: Int) { tone(scale[min(max(i, 0), scale.count - 1)], 0.16) }
    func chime() { for (n, k) in [2, 4, 6].enumerated() { tone(scale[k], 0.18, vol: 0.12, delay: Double(n) * 0.06) } }
    func loopChord() { for (n, k) in [3, 5, 7].enumerated() { tone(scale[k], 0.4, vol: 0.14, delay: Double(n) * 0.05) } }
    func hit() { tone(200 + Double(Int.random(in: 0..<4)) * 15, 0.14, .square, vol: 0.07, slideTo: 90) }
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
    func crumble() { tone(300, 0.12, .square, vol: 0.05, slideTo: 120) }
    func roar() { tone(130, 0.55, .saw, vol: 0.12, slideTo: 55); tone(98, 0.55, .square, vol: 0.06, delay: 0.05, slideTo: 45) }
    func fanfare(delay: Double = 0) {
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
