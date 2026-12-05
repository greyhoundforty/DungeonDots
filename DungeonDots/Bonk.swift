//  Bonk.swift
//  How the floating "-N" number for a hit looks. Pure (no SpriteKit) so it can be unit tested.
//  The number is a bonus for the grown-up reading along: the monster, hearts and effects tell the story.

import Foundation

struct BonkStyle: Equatable {
    enum Tone { case plain, gold }
    let text: String
    let tone: Tone
    /// Font size as a fraction of the monster's size: bigger hits get a bigger number
    let scale: Double

    /// A normal hit is a small white "-1"; bigger hits (a boss's weakness, a beam) turn gold and grow.
    /// The growth is capped so even a huge beam share can't cover the screen.
    static func make(damage: Int) -> BonkStyle {
        let d = max(1, damage)
        let tone: Tone = d > 1 ? .gold : .plain
        let scale = min(0.5, 0.26 + 0.05 * Double(d - 1))
        return BonkStyle(text: "-\(d)", tone: tone, scale: scale)
    }
}
