import Foundation

/// Whose go it is in two-player pass-and-play. Pure rules (no SpriteKit or SwiftUI) so they can be unit tested.
///
/// Players take turns bonking the same monster: one move each, then the device is passed on. There is no
/// scoring and nobody loses (design rule 1), so this only has to answer "whose turn is it?".
struct TurnOrder: Equatable {
    /// 1 = ordinary play (the turn never changes), 2 = pass-and-play
    private(set) var players: Int
    /// 0-based: 0 is player one, 1 is player two
    private(set) var current = 0

    init(players: Int = 1) { self.players = min(2, max(1, players)) }

    /// A move is finished: hand over to the next player. With one player nothing changes.
    mutating func next() { current = (current + 1) % players }

    /// A new room starts with player one.
    mutating func reset() { current = 0 }

    /// Switch between one and two players (also starts again from player one).
    mutating func setPlayers(_ n: Int) {
        players = min(2, max(1, n))
        current = 0
    }
}
