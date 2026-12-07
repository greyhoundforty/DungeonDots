import Foundation

/// The sentence VoiceOver reads for the game board, so a blind player can tell how close the win is. Pure
/// (no SpriteKit), so it is unit tested. A heart counts as "left" while any red remains in it, the same way the
/// hearts on screen drain.
enum HealthSummary {
    static func text(hp: Int, maxHp: Int, hearts: Int) -> String {
        guard maxHp > 0 else { return "" }                 // no room yet: nothing to say
        let total = max(1, hearts)
        let perHeart = Double(maxHp) / Double(total)
        let left = min(total, max(0, Int((Double(hp) / perHeart).rounded(.up))))
        return "Monster has \(left) of \(total) hearts left"
    }
}
