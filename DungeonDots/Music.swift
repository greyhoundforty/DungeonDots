//  Music.swift
//  The background tune, composed in code (no audio files). `MusicScore.render` turns a tiny
//  score (a chord per bar, a soft arpeggio, a sparse bell melody) into one buffer of samples.
//  The player that loops it lives in Audio.swift. Foundation only, so it can be unit tested.

import Foundation

enum MusicScore {
    static let bpm = 72.0
    static let beatsPerBar = 4
    static var secondsPerBeat: Double { 60 / bpm }

    /// One chord per bar (A minor, F, C, G, A minor, F, G, A minor): a warm, slow, slightly mysterious loop.
    /// `root` is a MIDI note for the bass pad; `tones` are the chord notes the arpeggio walks through.
    private static let bars: [(root: Int, tones: [Int])] = [
        (45, [57, 60, 64]),   // Am
        (41, [53, 57, 60]),   // F
        (48, [55, 60, 64]),   // C
        (43, [55, 59, 62]),   // G
        (45, [57, 60, 64]),   // Am
        (41, [53, 57, 60]),   // F
        (43, [55, 59, 62]),   // G
        (45, [57, 60, 64]),   // Am
    ]

    /// A sparse little bell tune that floats over the top: (bar, beat, MIDI note, length in beats).
    private static let melody: [(bar: Int, beat: Double, note: Int, beats: Double)] = [
        (1, 0, 76, 2), (1, 2, 72, 2),
        (3, 0, 74, 1), (3, 1, 71, 1), (3, 2, 67, 2),
        (5, 0, 76, 2), (5, 2, 77, 1), (5, 3, 76, 1),
        (7, 0, 69, 4),
    ]

    static var totalSeconds: Double { Double(bars.count * beatsPerBar) * secondsPerBeat }

    static func frequency(midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }

    /// Render the whole loop. Notes that ring past the end wrap around to the start, so the loop is seamless.
    static func render(sampleRate: Double = 44_100) -> [Float] {
        let n = Int(totalSeconds * sampleRate)
        var out = [Double](repeating: 0, count: n)

        /// Add one soft note (a sine plus a quiet octave) with a gentle attack and an exponential fade.
        func addNote(startSeconds: Double, midi: Int, seconds: Double, volume: Double, attack: Double, brightness: Double) {
            let f = frequency(midi: midi)
            let start = Int(startSeconds * sampleRate)
            let length = Int(seconds * sampleRate)
            for i in 0..<length {
                let t = Double(i) / sampleRate
                let env = min(1, t / attack) * exp(-4.5 * t / seconds)
                let s = sin(2 * .pi * f * t) + brightness * sin(4 * .pi * f * t)
                out[(start + i) % n] += s * env * volume
            }
        }

        for (b, bar) in bars.enumerated() {
            let barStart = Double(b * beatsPerBar) * secondsPerBeat
            // bass pad: one long soft note per bar
            addNote(startSeconds: barStart, midi: bar.root, seconds: Double(beatsPerBar) * secondsPerBeat * 1.25,
                    volume: 0.5, attack: 0.25, brightness: 0.15)
            // arpeggio: eight gentle eighth notes up and down the chord
            let pattern = [0, 1, 2, 1, 0, 1, 2, 1]
            for (k, idx) in pattern.enumerated() {
                addNote(startSeconds: barStart + Double(k) * secondsPerBeat / 2, midi: bar.tones[idx],
                        seconds: secondsPerBeat * 1.4, volume: 0.16, attack: 0.02, brightness: 0.3)
            }
        }
        for m in melody {
            addNote(startSeconds: (Double(m.bar * beatsPerBar) + m.beat) * secondsPerBeat, midi: m.note,
                    seconds: m.beats * secondsPerBeat * 1.1, volume: 0.2, attack: 0.01, brightness: 0.5)
        }

        // Soft-limit and scale so it never clips, whatever the notes add up to
        let peak = out.map { abs($0) }.max() ?? 1
        let gain = peak > 0 ? 0.8 / peak : 1
        return out.map { Float(tanh($0 * gain * 1.1)) }
    }
}
