//  MusicScoreTests.swift
//  The background tune is composed in code, so we can check its basic health without listening to it.

import XCTest
@testable import DungeonDots

final class MusicScoreTests: XCTestCase {
    /// A low sample rate keeps the test quick; the rules don't depend on it.
    let rate = 8_000.0
    lazy var samples = MusicScore.render(sampleRate: rate)

    func testLengthMatchesTheScore() {
        XCTAssertEqual(samples.count, Int(MusicScore.totalSeconds * rate))
        XCTAssertEqual(MusicScore.totalSeconds, 8 * 4 * 60 / 72, accuracy: 0.001, "8 bars of 4 beats at 72 bpm")
    }

    func testNoBadValuesAndNeverClips() {
        XCTAssertTrue(samples.allSatisfy { $0.isFinite && abs($0) <= 1 })
        XCTAssertGreaterThan(samples.map { abs($0) }.max() ?? 0, 0.3, "it is actually audible")
    }

    func testItLoopsWithoutAClick() {
        // Checked at the real sample rate: at a low rate high notes legitimately jump between samples
        let real = MusicScore.render(sampleRate: 44_100)
        // notes that ring past the end wrap to the start, so the last sample flows into the first
        XCTAssertLessThan(abs(real[real.count - 1] - real[0]), 0.05)
        // and no sudden jump anywhere (a click would be a big step between neighbouring samples)
        var biggestStep: Float = 0
        for i in 1..<real.count { biggestStep = max(biggestStep, abs(real[i] - real[i - 1])) }
        XCTAssertLessThan(biggestStep, 0.1)
    }

    func testFrequenciesAreRight() {
        XCTAssertEqual(MusicScore.frequency(midi: 69), 440, accuracy: 0.001)
        XCTAssertEqual(MusicScore.frequency(midi: 57), 220, accuracy: 0.001)
    }
}
