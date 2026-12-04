//  GameState.swift
//  The bits of state that BOTH SwiftUI (cards, title, sound button) and the
//  SpriteKit scene (the game itself) need. @Observable makes SwiftUI redraw
//  automatically whenever one of these changes.

import SwiftUI
import Observation

@Observable
final class GameState {
    enum Screen: Equatable { case start, playing, won }

    var screen: Screen = .start

    /// Current room. Saved so he carries on where he left off.
    var level: Int {
        didSet { UserDefaults.standard.set(level, forKey: Self.levelKey) }
    }
    var muted: Bool {
        didSet {
            Synth.shared.muted = muted
            UserDefaults.standard.set(muted, forKey: Self.mutedKey)
        }
    }

    // Top title ("Room 3 · Rocky")
    var title = ""
    var bossRoom = false

    // Parchment card text
    var cardTitle = "Dungeon Dots"
    var cardBody = "Drag your finger to connect matching treasures. Every one you grab bonks the monster!"
    var cardNote = "Make a square to grab every treasure of that colour."
    var buttonText = "Play"
    var showReset = false

    /// Notch / home-indicator space, so the game keeps clear of them
    var insets = EdgeInsets()

    private static let levelKey = "dd-level"
    private static let mutedKey = "dd-muted"

    init() {
        let saved = UserDefaults.standard.integer(forKey: Self.levelKey)   // 0 if never saved
        level = max(1, saved)
        muted = UserDefaults.standard.bool(forKey: Self.mutedKey)
        Synth.shared.muted = muted
        if level > 1 {
            buttonText = "Play room \(level)"
            showReset = true
        }
    }

    /// Called by the scene whenever a new room is set up
    func enterRoom(_ monster: MonsterSpec) {
        title = monster.boss ? "BOSS · \(monster.name)" : "Room \(level) · \(monster.name)"
        bossRoom = monster.boss
    }

    /// Called by the scene once the monster is beaten (level has already gone up by 1)
    func roomCleared(beat: MonsterSpec, next: MonsterSpec) {
        cardTitle = beat.boss ? "Boss beaten!" : "Room cleared!"
        cardBody = "You bonked \(beat.name)! " + (beat.boss ? "The golden crown is yours." : "The treasure is yours.")
        cardNote = next.boss ? "Uh oh… a BOSS is next: \(next.name)!" : "Next up: \(next.name)"
        buttonText = "Next room"
        showReset = false
        screen = .won
    }
}
