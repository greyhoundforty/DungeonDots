import Foundation

/// The OPT-IN rule that lets a monster heal a little when the child has been idle for a long time.
///
/// This bends design rule 1 ("no timers, no punishment"), so it is OFF unless a parent switches it on in
/// settings (`RecoverySetting`), and it is built so a win is always reachable:
///  - it starts well AFTER the 5 second hint (`grace`), so the child is helped before anything happens;
///  - it only trickles (`step` hp every `interval` seconds), far slower than one chain of treasures hurts it;
///  - it can give back at most a quarter of the room's health (`cap`), so the monster can never out-heal a child;
///  - touching the screen starts the wait again.
/// Pure Foundation, so it is unit tested. `GameScene.update` feeds it each frame and calls `heal` with what it returns.
struct Recovery: Equatable {
    /// Seconds of doing nothing before the monster starts to recover. The hint comes at 5 s; this is well after it.
    static let grace: TimeInterval = 15
    /// Once past the grace, seconds between each little heal
    static let interval: TimeInterval = 4
    /// How much one heal gives back, as a share of the monster's full health (at least 1 hp)
    static let stepFraction = 0.04
    /// The most a room can give back in total, as a share of the monster's full health
    static let capFraction = 0.25
    /// The longest time step we believe. A giant step (the app was in the background) must not turn into a heal.
    static let maxTick: TimeInterval = 0.5

    let maxHp: Int
    /// How much has been given back in this room so far (counts toward the cap)
    private(set) var regained = 0
    /// Seconds spent past the grace since the last heal
    private var waited: TimeInterval = 0

    /// `regained` lets a resumed room carry on from what it had already given back, so closing and reopening the
    /// app can't hand out another quarter. It is trimmed into 0...cap.
    init(maxHp: Int, regained: Int = 0) {
        self.maxHp = max(0, maxHp)
        self.regained = min(max(0, regained), Self.cap(maxHp: max(0, maxHp)))
    }

    /// hp that one heal gives back for a monster with this much health: about 4%, never less than 1
    static func step(maxHp: Int) -> Int { max(1, Int((Double(maxHp) * stepFraction).rounded())) }

    /// hp a whole room can give back for a monster with this much health: a quarter, never less than 1
    static func cap(maxHp: Int) -> Int { max(1, Int(Double(maxHp) * capFraction)) }

    /// Can the boss still heal? (Used to decide whether a heal is even on the menu this turn.)
    func canHeal(hp: Int) -> Bool {
        hp > 0 && hp < maxHp && regained < Self.cap(maxHp: maxHp)
    }

    /// A boss's own heal (dd-kwj, parent opt-in via `BossHealSetting`): twice an idle step, about 8%. It counts toward the
    /// SAME cap as idle recovery, so however the two are mixed a room never gives back more than a quarter of its health.
    /// Returns how much to heal (0 if the cap is used up, the monster is full, or already beaten).
    mutating func bossHeal(hp: Int) -> Int {
        guard canHeal(hp: hp) else { return 0 }
        let amount = min(Self.step(maxHp: maxHp) * 2, maxHp - hp, Self.cap(maxHp: maxHp) - regained)
        regained += amount
        return amount
    }

    /// Should the recovery clock run at all right now? Only when a parent turned it on, it is an ordinary
    /// dot-board room (light-puzzle beams are paid once per colour, so they never heal), the room isn't won,
    /// the game is being played (not the start card or the map) and no finger is on the board.
    static func allowed(enabled: Bool, lightBoss: Bool, won: Bool, playing: Bool, dragging: Bool) -> Bool {
        enabled && !lightBoss && !won && playing && !dragging
    }

    /// Move the clock on by `dt` seconds. `idle` is how long since the child last touched the screen, `hp` the
    /// monster's health now and `active` comes from `allowed`. Returns how much to heal right now (usually 0).
    mutating func tick(dt: TimeInterval, idle: TimeInterval, hp: Int, active: Bool) -> Int {
        // not allowed, or the child is (or was just) busy: forget the wait, so the next one starts fresh
        guard active, idle > Self.grace else { waited = 0; return 0 }
        waited += min(max(dt, 0), Self.maxTick)
        guard waited >= Self.interval else { return 0 }
        waited -= Self.interval
        // never past full health, never past the room's cap, and a beaten monster stays beaten
        let room = min(maxHp - hp, Self.cap(maxHp: maxHp) - regained)
        guard hp > 0, room > 0 else { return 0 }
        let amount = min(Self.step(maxHp: maxHp), room)
        regained += amount
        return amount
    }
}

/// The parent's switch for `Recovery`. Saved as `dd-regen`; a game that never saved it has it OFF.
enum RecoverySetting {
    static let key = "dd-regen"

    /// `bool(forKey:)` is false for a missing or junk value, and reads the debug launch argument `-dd-regen YES`
    static func load(_ defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }

    static func save(_ on: Bool, _ defaults: UserDefaults = .standard) { defaults.set(on, forKey: key) }
}
