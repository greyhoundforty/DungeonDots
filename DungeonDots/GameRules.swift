//  GameRules.swift
//  The tunable numbers of the game in one pure place, so `GameScene` and the unit tests (the play-through soak test in
//  PlaythroughTests) read the SAME values instead of each keeping a copy that could drift apart (dd-zdz).

import Foundation

enum GameRules {
    static let boardSize = 6     // the board is N x N
    static let bossEvery = 4     // every 4th room is a boss
    static let stompEvery = 3    // a boss takes a turn after every 3rd move
    static let maxRocks = 8      // never more rubble than this
    static let maxGoo = 4        // never more goo-covered treasures than this (the slime boss's attack)
    static let keyChance = 0.03  // chance each new treasure is a key (one at a time)
    static let bombChain = 6     // a chain this long leaves a bomb behind
    /// How many treasures one boss attack touches (goo covers 2, rubble makes 2, the ghost hides 2)
    static let attackCount = 2

    /// A monster's health in hits: grows with the room, and a boss has half as much again.
    static func maxHp(forRoom room: Int, boss: Bool) -> Int {
        Int((Double(12 + room * 6) * (boss ? 1.5 : 1)).rounded())
    }
}
