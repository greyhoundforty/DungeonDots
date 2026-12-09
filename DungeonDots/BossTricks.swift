//  BossTricks.swift
//  What a classic (dot-board) boss does on its turn (dd-kwj). Pure Foundation, so it is unit tested.
//
//  Until now each boss did the same one thing every 3rd move (Gloop: goo, Batty: swap two, Rocky: rubble, Boo: hide two).
//  Now every boss turn is a small roll between its own trick, a scramble of the board, and (only if a parent switched it
//  on) a little heal, so no two battles go quite the same way. Every trick is gentle:
//   - a scramble only re-deals the treasures' colours (like Batty's swap, but everywhere) and a move always still exists;
//   - a heal is opt-in (`BossHealSetting`, OFF by default) and shares the idle-recovery cap, so a win stays reachable.
//  The light-puzzle bosses have no board turns, so none of this applies to them.

import Foundation

enum BossTrick: Equatable {
    case signature      // the boss's own trick (goo / swap / rubble / hide)
    case scramble       // every ordinary treasure trades colours with another
    case heal           // the boss gets a little health back (parent opt-in)
}

enum BossTricks {
    /// How likely each trick is, before the rules below take some away. Relative weights, not percentages.
    static let signatureWeight = 5.0
    static let scrambleWeight = 3.0
    static let healWeight = 2.0

    /// Pick this turn's trick. `x` is a random number in 0..<1 (passed in so tests can choose it).
    /// - `healAllowed`: a parent switched boss healing on AND there is room left to heal (see `Recovery.canHeal`).
    /// - `last`: what the boss did last turn. A scramble or a heal is never done twice in a row, so the child gets a
    ///   breather; the boss's own trick can repeat.
    static func roll(_ x: Double, healAllowed: Bool, last: BossTrick?) -> BossTrick {
        let options: [(BossTrick, Double)] = [
            (.signature, signatureWeight),
            (.scramble, last == .scramble ? 0 : scrambleWeight),
            (.heal, healAllowed && last != .heal ? healWeight : 0),
        ]
        let total = options.reduce(0) { $0 + $1.1 }
        var point = min(max(x, 0), 0.999_999) * total
        for (trick, weight) in options where weight > 0 {
            if point < weight { return trick }
            point -= weight
        }
        return .signature
    }
}

extension BossTricks {
    /// The trick to actually do now, given the one that was rolled ahead of time. A heal that is no longer allowed (a parent
    /// switched it off, the boss is at full health, the cap is used up) becomes the boss's own trick instead.
    static func usable(_ trick: BossTrick, healAllowed: Bool) -> BossTrick {
        trick == .heal && !healAllowed ? .signature : trick
    }

    /// Should the picture cue ("the boss is about to scramble / heal") be showing? It appears after the move BEFORE the boss's
    /// turn and stays up until the boss acts, so the child always gets one whole move of warning. The boss's own trick has no
    /// cue (the boss's look already says what it does, and it never changes), only the two surprises do.
    static func tellShows(moves: Int, stompEvery: Int, next: BossTrick) -> Bool {
        next != .signature && moves % stompEvery == stompEvery - 1
    }
}

/// The parent's switch for bosses healing. Saved as `dd-bossheal`; OFF unless a parent turns it on in settings.
enum BossHealSetting {
    static let key = "dd-bossheal"

    /// `bool(forKey:)` is false for a missing or junk value, and reads the debug launch argument `-dd-bossheal YES`
    static func load(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }

    static func save(_ on: Bool, _ defaults: UserDefaults = .standard) { defaults.set(on, forKey: key) }
}
