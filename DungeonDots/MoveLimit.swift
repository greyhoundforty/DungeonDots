import Foundation

/// A grown-up can opt into short challenges. Both players share one attempt.
/// The room's existing move count also remembers the budget across a relaunch.
struct MoveLimit: Equatable {
    static let key = "dd-move-limit"
    static let firstRoom = 13
    let total: Int
    let left: Int

    /// Allow about one move per 2.25 health: mostly pairs, with a few longer
    /// chains. Light boards allow a complete solution plus five extra strokes
    /// at the first capped boss, then three extra from room 24 onward.
    init?(enabled: Bool, room: Int, moves: Int) {
        guard enabled, room >= Self.firstRoom else { return nil }
        if FlowPuzzle.isLightBoss(room: room, bossEvery: GameRules.bossEvery) {
            total = FlowPuzzle.pairCount(forRoom: room) + (room < 24 ? 5 : 3)
        } else {
            let hp = GameRules.maxHp(forRoom: room, boss: room % GameRules.bossEvery == 0)
            total = (hp * 4 + 8) / 9   // round up, never down
        }
        left = max(0, total - max(0, moves))
    }

    /// Old installs have no preference, which UserDefaults reads as false.
    static func enabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: key)
    }
}
