//  GameState.swift
//  The bits of state that BOTH SwiftUI (cards, title, sound button) and the
//  SpriteKit scene (the game itself) need. @Observable makes SwiftUI redraw
//  automatically whenever one of these changes.

import SwiftUI
import Observation

@Observable
final class GameState {
    enum Screen: Equatable { case start, playing, retry, won }

    var screen: Screen = .start

    /// Spoken by VoiceOver for the game board, e.g. "Monster has 3 of 5 hearts left". The scene keeps it current.
    var healthSummary = ""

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

    /// Buzzing on iPhone. On unless a parent switches it off in settings.
    var haptics: Bool {
        didSet {
            Haptics.enabled = haptics
            UserDefaults.standard.set(haptics, forKey: Self.hapticsKey)
        }
    }

    /// Background music on/off (parents can switch it off in settings). Saved.
    var music: Bool {
        didSet {
            Synth.shared.musicEnabled = music
            UserDefaults.standard.set(music, forKey: Self.musicKey)
        }
    }

    /// How the monsters are drawn (cartoon / pixels / blocks). Saved; applies from the next monster built.
    var monsterStyle: MonsterStyle {
        didSet { monsterStyle.save() }
    }

    /// Opt-in "the monster heals a little if you take a very long time" (parents switch it on in settings). OFF by
    /// default, because the game otherwise has no timers. Saved as `dd-regen`. See `Recovery`.
    var recovery: Bool {
        didSet { RecoverySetting.save(recovery) }
    }

    /// Opt-in "bosses sometimes heal a little on their turn" (parents switch it on in settings, `dd-bossheal`). OFF by
    /// default. It shares the idle-recovery cap, so a room never gives back more than a quarter. See `BossTricks`.
    var bossHeal: Bool {
        didSet { BossHealSetting.save(bossHeal) }
    }

    /// Two-player pass-and-play (parents switch it on in settings): the players take turns, one move each. Saved.
    var twoPlayer: Bool {
        didSet {
            turns.setPlayers(twoPlayer ? 2 : 1)
            UserDefaults.standard.set(twoPlayer, forKey: Self.twoPlayerKey)
        }
    }
    /// Whose go it is (0 = player one, 1 = player two). Drives the badge in the top corner.
    private(set) var turns = TurnOrder()

    /// A move just finished: pass the device on. Does nothing in one-player games.
    func passTurn() { turns.next() }
    /// A new room: player one starts.
    func resetTurns() { turns.reset() }

    /// Which of Dad's boards a parent has switched off in settings. Saved (`dd-boards-off`).
    var boardSwitches: BoardSwitches {
        didSet { boardSwitches.save() }
    }

    /// Stickers he has found (one drops from every chest). Saved.
    var stickers: StickerBook {
        didSet { UserDefaults.standard.set(stickers.saved, forKey: Self.stickersKey) }
    }
    /// The sticker the latest chest dropped (shown on the map with a glow), if any
    var newSticker: Int?
    var showBook = false

    /// The parent settings card (opened by long-pressing the sound button)
    var moveLimitEnabled = MoveLimit.enabled() {
        didSet {
            UserDefaults.standard.set(moveLimitEnabled, forKey: MoveLimit.key)
            // A parent can take the limit off without losing the current board.
            if !moveLimitEnabled && screen == .retry { screen = .playing }
        }
    }
    var movesUsed = 0
    var moveLimit: MoveLimit? { MoveLimit(enabled: moveLimitEnabled, room: level, moves: movesUsed) }

    var showSettings = false

    // Top title ("Room 3 · Rocky")
    var title = ""
    var bossRoom = false

    // Parchment card text
    var cardTitle = "Dungeon Dots"
    var cardBody = "Drag your finger to connect matching treasures. Every one you grab bonks the monster!"
    var cardNote = "Make a square to grab every treasure of that colour."
    var buttonText = "Play"

    /// Notch / home-indicator space, so the game keeps clear of them
    var insets = EdgeInsets()

    private static let levelKey = "dd-level"
    private static let mutedKey = "dd-muted"
    private static let hapticsKey = "dd-haptics"
    private static let stickersKey = "dd-stickers"
    private static let musicKey = "dd-music"
    private static let twoPlayerKey = "dd-two"

    init() {
        let saved = UserDefaults.standard.integer(forKey: Self.levelKey)   // 0 if never saved
        level = max(1, saved)
        muted = UserDefaults.standard.bool(forKey: Self.mutedKey)
        // object(forKey:) is nil until it has been saved once, which means "never touched": default on
        haptics = UserDefaults.standard.object(forKey: Self.hapticsKey) as? Bool ?? true
        stickers = StickerBook(collected: Set(UserDefaults.standard.array(forKey: Self.stickersKey) as? [Int] ?? []))
        music = UserDefaults.standard.object(forKey: Self.musicKey) as? Bool ?? true
        monsterStyle = MonsterStyle.load()
        boardSwitches = BoardSwitches.load()
        recovery = RecoverySetting.load()
        bossHeal = BossHealSetting.load()
        twoPlayer = UserDefaults.standard.bool(forKey: Self.twoPlayerKey)
        turns = TurnOrder(players: twoPlayer ? 2 : 1)     // (property observers don't run inside init)
        Synth.shared.musicEnabled = music
        Synth.shared.muted = muted      // (every property must be set before self is used)
        Haptics.enabled = haptics
        if level > 1 { buttonText = "Play room \(level)" }
        #if DEBUG
        // Debug only: launch with `-dd-settings YES` to open the parent settings card straight away, so it can be
        // checked in a simulator without the 2-second long-press (the argument is read as a UserDefaults value).
        showSettings = UserDefaults.standard.bool(forKey: "dd-settings")
        // Likewise `-dd-book YES` opens the sticker book straight away
        showBook = UserDefaults.standard.bool(forKey: "dd-book")
        RoomLayouts.applyTestBoard(json: ProcessInfo.processInfo.environment["DD_TEST_BOARD"])   // UI tests only (see there)
        #endif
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
        newSticker = stickers.award(beating: beat, entering: level)     // the chest's prize (the outfit sticker, if the monster wore one)
        screen = .won
    }
}
