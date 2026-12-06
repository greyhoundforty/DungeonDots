import CoreGraphics

/// How battered a monster looks for a given amount of health. Pure (no SpriteKit), so it is unit tested.
///
/// There are four looks: 0 fresh, 1 a plaster (at or below 3/4 health), 2 a second plaster and a worried face
/// (1/2), 3 dizzy stars and tears (1/4). Taking damage shows the marks straight away. Healing takes them off
/// again, but only once health is a little ABOVE the line (`healMargin`). Without that gap, a heal that lands
/// just over a line followed by a bonk just under it would pop a plaster off and on again, which looks jittery.
enum HurtStage {
    /// Health (0...1) at or below which stage 1, 2 and 3 begin
    static let thresholds: [CGFloat] = [0.75, 0.5, 0.25]
    /// How far above its line health has to climb before a stage goes away
    static let healMargin: CGFloat = 0.03

    /// The look for this health, ignoring what the monster looked like before
    static func raw(forHealth f: CGFloat) -> Int {
        thresholds.filter { f <= $0 }.count
    }

    /// The look the monster should have now, given the look it has (`current`). Going up is immediate and can
    /// skip stages; going down waits for the margin, and can clear several stages at once.
    static func next(forHealth f: CGFloat, from current: Int) -> Int {
        let target = raw(forHealth: f)
        if target >= current { return target }
        var stage = current
        while stage > target, f > thresholds[stage - 1] + healMargin { stage -= 1 }
        return stage
    }
}
