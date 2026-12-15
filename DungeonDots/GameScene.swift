//  GameScene.swift
//  The game itself: the board, dragging chains, gravity, the monster fight and boss rooms.
//
//  SpriteKit coordinates: (0, 0) is the BOTTOM-left of the screen and y grows UP.
//  The board's row 0 is the TOP row, so `center(c, r)` flips rows into screen y.

import SpriteKit
import SwiftUI

/// The picture of one `Tile`: its sprite, and where on screen it's drawn right now.
/// The rules live in `Board`; a Dot only knows how to look and fall.
final class Dot {
    let tile: Tile
    var type: Int { tile.type }
    var rock: Bool { tile.rock }
    var bomb: Bool { tile.bomb }
    var key: Bool { tile.key }
    var ghosted: Bool { tile.ghosted }
    /// The slime-boss goo sitting on top of this treasure, if any (a child of `node` so it falls along with it)
    private(set) var gooSprite: SKSpriteNode?
    var y: CGFloat          // the row it's DRAWN at; falls toward its real row (can start above the board)
    var vy: CGFloat = 0     // falling speed, in rows per second
    let node = SKNode()     // moves around; grows a little while it's part of your chain
    let sprite: SKSpriteNode   // the picture; squashes on landing and hops for hints

    init(tile: Tile, y: CGFloat) {
        self.tile = tile
        self.y = y
        sprite = SKSpriteNode()
        node.addChild(sprite)
        refresh()
    }
    /// Show or hide the goo to match the tile (and keep it the same size as the treasure)
    func syncGoo() {
        if tile.goo {
            if gooSprite == nil {
                let g = SKSpriteNode(texture: Art.gooTexture)
                g.zPosition = 1
                node.addChild(g)
                gooSprite = g
            }
            // Only size it at normal scale: SpriteKit stores `size / scale` when you set size on a scaled node,
            // which made a goo that was mid-splat shrink to 1/1.8 of its size.
            if let g = gooSprite, g.xScale == 1, g.yScale == 1 { g.size = sprite.size }

        } else if let g = gooSprite {
            g.removeFromParent()
            gooSprite = nil
        }
    }

    /// Show a ghosted treasure as a faint shimmer, and bring it back to full when the ghost lets go
    func syncGhost() {
        if tile.ghosted {
            if sprite.action(forKey: "ghost") == nil {
                let shimmer = SKAction.sequence([.fadeAlpha(to: 0.12, duration: 0.5), .fadeAlpha(to: 0.38, duration: 0.5)])
                sprite.run(.repeatForever(shimmer), withKey: "ghost")
            }
        } else if sprite.action(forKey: "ghost") != nil {
            sprite.removeAction(forKey: "ghost")
            sprite.run(.fadeAlpha(to: 1, duration: 0.3))
        }
    }

    /// The goo got wiped off: it swells, fades away, and the treasure underneath is free again
    func wipeGoo() {
        guard let g = gooSprite else { return }
        gooSprite = nil
        g.run(.sequence([.group([.scale(to: 1.4, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
    }
    /// Swap the picture after the tile's `type`, `rock` or `bomb` changes. Bombs also bounce gently
    /// (on the node, so it doesn't fight the sprite's landing squash or the hint hop) so they read as "tap me".
    func refresh() {
        sprite.texture = key ? Art.keyTexture : (bomb ? Art.bombTexture : (rock ? Art.rockTexture : Art.itemTextures[type]))
        syncGoo()
        syncGhost()
        if key, node.action(forKey: "key") == nil {
            // a gentle wiggle so the key stands out from the treasures
            let wiggle = SKAction.sequence([.rotate(toAngle: 0.14, duration: 0.5), .rotate(toAngle: -0.14, duration: 0.5)])
            node.run(.repeatForever(wiggle), withKey: "key")
        }
        if bomb, node.action(forKey: "bomb") == nil {
            let bounce = SKAction.sequence([.scale(to: 1.1, duration: 0.45), .scale(to: 0.95, duration: 0.45)])
            node.run(.repeatForever(bounce), withKey: "bomb")
        }
    }
}

final class GameScene: SKScene {
    let state: GameState

    // Rules you might want to tweak
    static let boardSize = GameRules.boardSize     // board is N x N (static so SwiftUI settings can draw board previews)
    let N = GameScene.boardSize
    static let bossEvery = GameRules.bossEvery     // every 4th room is a boss (static so the settings board list can spot light-boss rooms)
    let bossEvery = GameScene.bossEvery
    let stompEvery = GameRules.stompEvery           // a boss stomps after every 3rd move
    let maxRocks = GameRules.maxRocks             // never more rubble than this
    let keyChance = GameRules.keyChance         // chance each new treasure is a key (one at a time); drop it to the bottom row for a bonus chest
    let maxGoo = GameRules.maxGoo               // never more goo-covered treasures than this (the slime boss's attack)
    let bombChain = GameRules.bombChain            // a chain this long leaves a bomb behind (tap it: clears the 3x3 around it)
    let hintDelay: TimeInterval = 5

    // Layers, back to front. `world` holds them all so screen shake moves everything.
    private let world = SKNode()
    private let bgNode = SKSpriteNode()
    private let torchLayer = SKNode()
    private let monsterLayer = SKNode()
    private let hudLayer = SKNode()
    private let boardNode = SKSpriteNode()
    private let flashNode = SKShapeNode()
    private let lineInk = SKShapeNode(), lineColor = SKShapeNode()
    private let dotLayer = SKNode()
    private let lightLayer = LightLayer()   // the boss light puzzle (hidden in normal rooms)
    private let fxLayer = SKNode()

    // Layout (worked out in layout() for the current screen)
    private var bx: CGFloat = 0, by: CGFloat = 0     // board's bottom-left corner
    private var bs: CGFloat = 300, cs: CGFloat = 50  // board size, cell size
    private var mx: CGFloat = 0, my: CGFloat = 0, ms: CGFloat = 60   // monster centre + size
    private var hpW: CGFloat = 200, hpH: CGFloat = 20, hpY: CGFloat = 0
    private var torchSpread: CGFloat = 100
    private var boardTop: CGFloat { by + bs }
    private var dotSize: CGFloat { cs * 0.86 }

    // Game state
    private var board: Board                   // the rules and the tiles (no pictures)
    private var dots: [Int: Dot] = [:]         // the picture for each tile, by Tile.id
    private var path: [Cell] = []
    private var loop = false, dragging = false
    private var pointer = CGPoint.zero
    private var colors = 3
    private var spec = MonsterSpec.all[0]
    private var monster: MonsterNode?
    private var chest: SKNode?
    private var bubble: SKNode?
    private var hp = 10 { didSet { saveDirty = true } }
    private var maxHp = 10
    private var shownHp: CGFloat = 10          // health bar slides toward hp smoothly
    private var won = false
    private var moves = 0 { didSet { saveDirty = true; state.movesUsed = moves } }

    /// Input closes immediately, but a key chest or the last beam can still win.
    private var outOfMoves: Bool { state.moveLimit?.left == 0 }
    private var awaitingDamage: Bool { fxLayer.childNode(withName: "pendingDamage") != nil }
    /// Something changed since the room was last saved (see `saveRoomIfNeeded`)
    private var saveDirty = false
    /// The opt-in idle healing for this room (see `Recovery`). Rebuilt for every room; only ticks when a parent switched it on.
    private var recovery = Recovery(maxHp: 10)
    private var idle: TimeInterval = 0
    /// What the boss did on its last turn (so a scramble or heal never happens twice in a row). Reset for every room.
    private var lastTrick: BossTrick?
    /// What the boss will do on its NEXT turn, rolled ahead of time so the picture cue can warn about it (see `BossTricks.tellShows`).
    private var nextTrick: BossTrick = .signature
    /// The warning bubble over the boss's other shoulder (opposite the weakness bubble), and which trick it shows.
    private var tell: SKNode?
    private var tellKind: BossTrick?
    /// Debug only: `DD_TRICK=scramble|heal|signature` forces the boss's roll, to see each trick on a simulator.
    private let forcedTrick: BossTrick? = {
        #if DEBUG
        switch ProcessInfo.processInfo.environment["DD_TRICK"] {
        case "signature": return .signature
        case "scramble": return .scramble
        case "heal": return .heal          // (becomes the boss's own trick when healing isn't allowed: see `BossTricks.usable`)
        default: return nil
        }
        #else
        return nil
        #endif
    }()
    private var lastTime: TimeInterval = 0
    private var hint: [Cell]?
    private var bonkLabels: [String: SKTexture] = [:]       // "-1" etc. drawn once, then reused for every hit
    private var lightMode = false              // this room is a light-puzzle boss
    private var bolts: [Int] = []              // how much damage each pair's beam does (adds up to maxHp)
    private var boltsFired = 0

    // Health bar pieces
    // Health hearts: each heart is an empty heart with a full heart on top, cropped by a
    // mask that shrinks from the top down, so hearts visibly drain as the monster gets hurt.
    private let heartRow = SKNode()
    private var hearts: [(node: SKNode, mask: SKSpriteNode)] = []
    private var heartsLeft = 0                 // hearts that still have some red in them
    private var heartCount: Int { spec.boss ? 7 : 5 }
    private var torches: [SKNode] = []
    private var drawnSize = CGSize.zero      // screen size the wall was last drawn for
    private var drawnBoard: CGFloat = 0      // board size the slab was last drawn for
    private var drawnWorld: World?           // world the wall and slab were last drawn for (a new world = redraw)

    private let lookout = SKSpriteNode()
    private let buddy = SKNode()
    private let preview = SKSpriteNode(texture: Art.friend)

    // MARK: - Setup

    init(state: GameState) {
        self.state = state
        board = Board(n: N, colors: 3, maxRocks: maxRocks)
        super.init(size: CGSize(width: 390, height: 844))    // SpriteView resizes us right away
        scaleMode = .resizeFill
        anchorPoint = .zero
        backgroundColor = UIColor(hex: 0x17111f)

        addChild(world)
        let layers: [SKNode] = [bgNode, lookout, torchLayer, monsterLayer, hudLayer, boardNode, flashNode,
                                lineInk, lineColor, dotLayer, lightLayer, fxLayer]
        for (i, layer) in layers.enumerated() {
            layer.zPosition = CGFloat(i)
            world.addChild(layer)
        }
        bgNode.anchorPoint = .zero

        flashNode.lineWidth = 0
        flashNode.alpha = 0
        for line in [lineInk, lineColor] {
            line.lineCap = .round
            line.lineJoin = .round
        }
        lineInk.strokeColor = Palette.ink

        hudLayer.addChild(heartRow)
        hudLayer.addChild(buddy)
        preview.isHidden = true
        world.addChild(preview)
        preview.zPosition = dotLayer.zPosition + 0.5
        lightLayer.onConnected = { [weak self] pair, at in self?.fireBeam(pair: pair, from: at) }

        for _ in 0..<2 {
            let t = makeTorch()
            torchLayer.addChild(t)
            torches.append(t)
            // layout() may already have run (resizing the scene calls it) before the torches existed
            tintTorch(t, World.forRoom(state.level, bossEvery: bossEvery))
        }
        startLevel(intro: false, resume: true)    // build the board (or the saved one) behind the start card
        #if DEBUG
        // Debug only: DD_PLAY=1 skips the start card and starts playing straight away (there is no tap tool in a
        // simulator), so things that only happen while playing, like the idle recovery, can be watched.
        if ProcessInfo.processInfo.environment["DD_PLAY"] != nil { startLevel(resume: true) }
        #if DEBUG
        // With DD_TRICK set, a boss shows its warning cue 1 s into play and takes one forced turn at 6 s, so each trick can be seen without making 3 moves first
        if forcedTrick != nil {
            run(.sequence([.wait(forDuration: 1), .run { [weak self] in
                guard let self, self.spec.boss, !self.lightMode else { return }
                self.showTell(self.nextTrick)                   // the warning cue 1 s in...
            }, .wait(forDuration: 5), .run { [weak self] in self?.stomp() }]))   // ...and the trick itself at 6 s
        }
        #endif
        #endif
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    override func didChangeSize(_ oldSize: CGSize) {
        layout()
    }

    // MARK: - Layout

    /// Fit everything to the current screen. Portrait: monster above the board.
    /// Landscape (iPad on its side): monster on the left, board on the right.
    func layout() {
        guard size.width > 50, size.height > 50 else { return }
        let W = size.width, H = size.height, ins = state.insets
        let top = ins.top + 64                  // room for the SwiftUI title bar
        let bottom = max(18, ins.bottom + 10)
        hpH = max(28, min(46, H * 0.042))      // height of the heart row

        if W > H * 1.15 {
            bs = min(H - top - bottom, W * 0.52, 680)
            cs = bs / CGFloat(N)
            bx = W - bs - max(32, ins.trailing + 24)
            by = bottom + (H - top - bottom - bs) / 2
            let left = max(32, ins.leading + 24)
            let areaW = bx - left - cs * 0.5
            mx = left + areaW / 2
            hpW = min(areaW * 0.75, 340)
            my = by + bs * 0.56
            hpY = my - min(areaW * 0.24, 150) * 1.05 - 24
            ms = max(30, min(areaW * 0.24, (H - top - my) / 1.55, (my - hpY - hpH) / 1.05, 150))
            torchSpread = min(ms * 2.1, areaW / 2 - 20)
        } else {
            bs = min(W * 0.88, H * 0.58, 680)
            cs = bs / CGFloat(N)
            bx = (W - bs) / 2
            by = bottom
            mx = W / 2                          // monster sits centred above the board
            hpW = min(W * 0.62, 340)
            hpY = boardTop + cs * 0.22 + 16 + hpH / 2
            let low = hpY + hpH / 2 + 12            // monster's feet go above the health bar
            let avail = H - top - low
            ms = max(28, min(avail / 2.5, W * 0.2, 140))
            my = low + ms * 1.0 + max(0, (avail - ms * 2.45) / 2)
            torchSpread = W * 0.4
        }

        // Redraw the wall and slab only when the screen size actually changed (rotation),
        // not every time a room starts — they're the biggest pictures in the game.
        let pad = cs * 0.18, slab = bs + pad * 2
        // The look depends on the world too: beating a boss changes it, so the cache key is
        // (screen size, world), not just the size.
        let world = World.forRoom(state.level, bossEvery: bossEvery)
        let worldChanged = world != drawnWorld
        if size != drawnSize || worldChanged {
            let previous = bgNode.texture, hadWorld = drawnWorld != nil
            drawnSize = size
            bgNode.texture = Art.bricks(CGSize(width: W + 24, height: H + 24), world: world)   // extra edge for shaking
            backgroundColor = world.theme.mortar
            // Gentle transition: the old wall sits on top for a moment and fades away.
            if worldChanged, hadWorld, let previous { fadeOldWall(previous) }
        }
        if bs != drawnBoard || worldChanged {
            drawnBoard = bs
            boardNode.texture = Art.boardSlab(side: slab, cell: cs, pad: pad, n: N, world: world)
        }
        if worldChanged {
            lookout.texture = Art.lookout(world)
            drawnWorld = world
            for t in torches { tintTorch(t, world) }
        }
        bgNode.size = CGSize(width: W + 24, height: H + 24)
        bgNode.position = CGPoint(x: -12, y: -12)

        boardNode.size = CGSize(width: slab, height: slab)
        boardNode.position = CGPoint(x: bx + bs / 2, y: by + bs / 2)
        flashNode.path = Art.roundRect(bx - pad, by - pad, slab, slab, cs * 0.32)

        layoutHearts()
        let span = min(torchSpread * 2.15, ms * 4.1)
        lookout.size = CGSize(width: span, height: ms * 2.8)
        lookout.position = CGPoint(x: mx, y: my + ms * 0.1)
        layoutBuddy()

        let ts = max(12, ms * 0.32) / Art.torchS
        for (i, t) in torches.enumerated() {
            t.setScale(ts)
            t.position = CGPoint(x: mx + (i == 0 ? -torchSpread : torchSpread), y: my + ms * 0.15)
        }

        monster?.position = CGPoint(x: mx, y: my)
        monster?.setScale(monsterScale)
        chest?.position = CGPoint(x: mx, y: my - ms * 0.2)
        chest?.setScale(ms * 0.9 / MonsterArt.S)
        positionBubble()
        positionTell()

        for d in dots.values { d.sprite.size = CGSize(width: dotSize, height: dotSize); d.syncGoo() }
        lightLayer.layout(bx: bx, by: by, cs: cs)
        lineInk.lineWidth = cs * 0.26
        lineColor.lineWidth = cs * 0.15
        updateLine()
    }

    /// Lay the previous world's wall over the new one and fade it out (about a second), so the
    /// new world arrives softly instead of popping in.
    private func fadeOldWall(_ old: SKTexture) {
        let ghost = SKSpriteNode(texture: old)
        ghost.anchorPoint = .zero
        ghost.size = CGSize(width: size.width + 24, height: size.height + 24)
        ghost.zPosition = 1                       // above the new wall, still below everything else (child of bgNode)
        bgNode.addChild(ghost)
        ghost.run(.sequence([.fadeOut(withDuration: 1.1), .removeFromParent()]))
    }

    /// Swap a torch's flame and glow pictures to the world's colours.
    private func tintTorch(_ t: SKNode, _ world: World) {
        (t.childNode(withName: "glow") as? SKSpriteNode)?.texture = Art.glow(world)
        (t.childNode(withName: "flame") as? SKSpriteNode)?.texture = Art.flame(world)
    }

    private var monsterScale: CGFloat { ms / MonsterArt.S * (spec.boss ? 1.15 : 1) }

    /// Screen position of column c, row r (r can be fractional while falling)
    private func center(_ c: Int, _ r: CGFloat) -> CGPoint {
        CGPoint(x: bx + cs * (CGFloat(c) + 0.5), y: boardTop - cs * (r + 0.5))
    }

    // MARK: - Levels

    /// `resume`: pick up the half-played room saved by `saveRoomIfNeeded` (same room only). Anything else
    /// (the map door, jumping rooms in settings) is a fresh start and forgets the old save.
    func startLevel(intro: Bool = true, resume: Bool = false, retry: Bool = false) {
        removeAction(forKey: "bossTurn")
        let room = state.level
        colors = RoomLayout.colours(forRoom: room)     // room 1 is extra easy: only 3 treasure types
        spec = MonsterSpec.forRoom(room, bossEvery: bossEvery)
        if spec.boss { spec.weak = Int.random(in: 0..<colors) }   // the treasure this boss hates
        maxHp = GameRules.maxHp(forRoom: room, boss: spec.boss)
        hp = maxHp
        recovery = Recovery(maxHp: maxHp)          // a fresh room starts with nothing healed yet
        lastTrick = nil
        shownHp = CGFloat(hp)
        buildHearts()
        won = false; moves = 0; idle = 0
        state.resetTurns()                          // every room starts with player one
        path = []; loop = false; dragging = false; hint = nil
        lightMode = FlowPuzzle.isLightBoss(room: room, bossEvery: bossEvery)
        dotLayer.isHidden = lightMode
        lightLayer.isHidden = !lightMode
        boltsFired = 0
        if lightMode {
            // Every second boss is beaten with the light puzzle instead: one beam per connected pair
            let pairs = FlowPuzzle.pairCount(forRoom: room)
            var rng = SystemRandomNumberGenerator()
            // On retry keep the same lights so the child can use what they learned.
            if retry {
                let previous = lightLayer.puzzle
                lightLayer.configure(FlowPuzzle(n: previous.n, pairs: previous.pairs, solution: previous.solution))
            } else {
                lightLayer.configure(FlowPuzzle.generate(n: FlowPuzzle.gridSize, pairs: pairs, tier: FlowPuzzle.tier(forRoom: room), using: &rng))
            }
            bolts = FlowPuzzle.split(maxHp, into: pairs)
        } else {
            lightLayer.configure(FlowPuzzle(n: FlowPuzzle.gridSize, pairs: [], solution: []))
        }

        fxLayer.removeAllChildren()
        dotLayer.removeAllChildren()
        dots = [:]
        board = Board(n: N, colors: colors, maxRocks: maxRocks, maxGoo: maxGoo, keyChance: keyChance,
                      scatter: Board.scatter(forRoom: room))   // later rooms open with fewer easy pairs (dd-rks)
        var resumed = false
        if resume, !lightMode, let saved = RoomSave.read(),
           saved.isValid(level: room, n: N, colors: colors, maxHp: maxHp), board.restore(saved.tiles) {
            hp = saved.hp; moves = saved.moves; spec.weak = saved.weak
            recovery = Recovery(maxHp: maxHp, regained: saved.regained ?? 0)   // the cap carries over a relaunch
            shownHp = CGFloat(hp)
            heartsLeft = Int((Double(hp) / (Double(maxHp) / Double(max(1, hearts.count)))).rounded(.up))
            updateHealthSummary()
            resumed = true
        }
        if !resumed {
            RoomSave.clear()
            // Dad's hand-designed board for this room, if there is one (see RoomLayout)
            // (a board a parent switched off in settings is skipped, so the room fills randomly as usual)
            if !lightMode,
               let layout = RoomLayouts.load(from: RoomLayouts.folder, n: N, disabled: state.boardSwitches.disabled).layouts[room],
               let tiles = try? layout.tiles(n: N) {
                board.restore(tiles)
            }
        }
        saveDirty = false
        // every dot starts above the board so they all rain down into place
        for c in 0..<N {
            for r in 0..<N { addDot(for: board.grid[c][r], y: CGFloat(r - N - 1) - CGFloat(c) * 0.3) }
        }

        monster?.removeFromParent()
        chest?.removeFromParent(); chest = nil
        bubble?.removeFromParent(); bubble = nil
        tell?.removeFromParent(); tell = nil; tellKind = nil
        let m = MonsterNode(spec: spec, style: state.monsterStyle)
        monsterLayer.addChild(m)
        monster = m
        #if DEBUG
        // UI tests can exercise the last move without spending a whole room.
        if !retry, let total = state.moveLimit?.total, ProcessInfo.processInfo.environment["DD_LAST_MOVE"] == "1" {
            moves = total - 1
        }
        // Debug only: launch with DD_HP=0.45 to start the room already damaged to 45% health, so the
        // bandage / worried / dizzy stages can be checked without playing (see `simctl launch`).
        if let raw = ProcessInfo.processInfo.environment["DD_HP"], let f = Double(raw) {
            hp = max(1, Int((Double(maxHp) * f).rounded()))
            shownHp = CGFloat(hp)
            m.setHealth(CGFloat(hp) / CGFloat(maxHp))
            updateHealthSummary()
        }
        // Debug only: DD_HEAL=1.5 (with DD_HP=0.2) heals about a tenth of the health every 1.5 s until full, so the
        // reverse of the damage stages (plasters peeling, hearts refilling, sparkle) can be watched on a simulator.
        if let raw = ProcessInfo.processInfo.environment["DD_HEAL"], let secs = Double(raw), secs > 0 {
            let step = SKAction.sequence([.wait(forDuration: secs), .run { [weak self] in
                guard let self else { return }
                self.heal(max(1, self.maxHp / 10))
            }])
            run(.repeat(step, count: 40), withKey: "debug-heal")
        }
        #endif
        if spec.boss && !lightMode {            // the x3 weakness bubble belongs to the classic boss
            let b = makeBubble()
            hudLayer.addChild(b)
            bubble = b
        }
        if resumed { m.setHealth(CGFloat(hp) / CGFloat(maxHp)) }
        rollNextTrick()                         // (after the health is final: a resumed or debug-damaged boss can heal)
        updateTell()                            // a resumed room may be one move from a boss turn
        state.enterRoom(spec)
        layout()

        guard intro else { return }
        // the monster arrives: drops in (bosses walk in). Play isn't blocked while it does.
        monster?.enter(EntrancePlan.make(boss: spec.boss), fromRight: Bool.random(),
                       onStep: { [weak self] in self?.shake(0.12); Haptics.tick() },
                       onLand: { [weak self] in if self?.spec.boss == true { self?.shake(0.3); Haptics.thump() } })
        state.screen = .playing
        if spec.boss {
            showBanner("BOSS!")
            shake(0.5)
            Haptics.thump()
            run(.sequence([.wait(forDuration: 0.2), .run { Synth.shared.roar() }]))
        }
    }

    /// Make the picture for a tile and put it on the board layer (hidden until it falls into view)
    @discardableResult
    private func addDot(for tile: Tile, y: CGFloat) -> Dot {
        let d = Dot(tile: tile, y: y)
        d.sprite.size = CGSize(width: dotSize, height: dotSize)
        d.syncGoo()
        d.node.isHidden = true
        dotLayer.addChild(d.node)
        dots[tile.id] = d
        return d
    }

    private func dot(_ cell: Cell) -> Dot { dots[board[cell].id]! }

    /// Redraw every picture after the board re-coloured or re-rocked itself
    private func refreshDots() { for d in dots.values { d.refresh() } }

    /// Have all the dots landed?
    private var settled: Bool {
        for c in 0..<N { for r in 0..<N where dot(Cell(c: c, r: r)).y != CGFloat(r) { return false } }
        return true
    }

    // MARK: - Frame update

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 1.0 / 60 : min(0.05, currentTime - lastTime)
        lastTime = currentTime
        idle += dt
        // While the parent settings card is open nobody is playing, so the idle clock stands still at zero. Without
        // this, a grown-up reading settings for half a minute would close the card to a monster that starts healing
        // (and a hint that fires) straight away, instead of getting the usual quiet wait.
        if state.showSettings { idle = 0 }

        // Falling: speed up until a dot reaches its row, then a little squash on landing
        for c in 0..<N {
            for r in 0..<N {
                let d = dot(Cell(c: c, r: r))
                let target = CGFloat(r)
                if d.y < target {
                    d.vy += CGFloat(dt) * 45
                    d.y = min(target, d.y + d.vy * CGFloat(dt))
                    if d.y == target {
                        d.vy = 0
                        d.sprite.run(.sequence([.scaleX(to: 1.15, y: 0.8, duration: 0.06), .scale(to: 1, duration: 0.12)]))
                    }
                }
                d.node.position = center(c, d.y)
                d.node.isHidden = d.y < -0.6       // still above the board
            }
        }

        // Opt-in idle recovery: if a parent switched it on and the child has done nothing for a long while, the monster
        // heals a little (see `Recovery` for the grace, rate and cap). The settings card counts as "not playing", so a
        // grown-up reading it doesn't make the monster heal behind it.
        let recoveryOn = Recovery.allowed(enabled: state.recovery, lightBoss: lightMode, won: won,
                                          playing: state.screen == .playing && !state.showSettings, dragging: dragging)
        let healed = recovery.tick(dt: dt, idle: idle, hp: hp, active: recoveryOn)
        if healed > 0 { heal(healed) }          // (raising hp also marks the room to be saved)

        shownHp += (CGFloat(hp) - shownHp) * min(1, CGFloat(dt) * 10)
        updateHearts()

        // Hint: after a few quiet seconds, two matching dots start hopping
        if lightMode, state.screen == .playing, !won { lightLayer.tick(dt) }
        if !lightMode, hint == nil, idle > hintDelay, !dragging, !won, state.screen == .playing, settled, let pair = board.findPair() {
            hint = pair
            let hop = SKAction.sequence([.scale(to: 1.15, duration: 0.15), .scale(to: 1, duration: 0.15)])
            for cell in pair { dot(cell).sprite.run(.repeatForever(hop), withKey: "hint") }
        }

        // A key that has dropped onto the bottom row (and everything has landed) opens a bonus chest
        if !lightMode, !won, !dragging, state.screen == .playing, settled, let opened = board.collectKeys() {
            openBonusChest(opened)
        }

        // Check after opening keys: their coins count even on the last turn.
        // Saving earlier could strand a resumed room with zero moves mid-flight.
        if !awaitingDamage {
            saveRoomIfNeeded()
            if outOfMoves, !won, state.screen == .playing, !state.showSettings,
               !dragging, (lightMode || settled), !saveDirty || lightMode {
                state.screen = .retry
                Synth.shared.note(2)
                Haptics.tick()
            }
        }
        monster?.look(at: pointer)
    }

    private func clearHint() {
        for cell in hint ?? [] {
            let d = dot(cell)
            d.sprite.removeAction(forKey: "hint")
            d.sprite.setScale(1)
        }
        hint = nil
    }

    // MARK: - Health hearts

    private func buildHearts() {
        heartRow.removeAllChildren()
        hearts = []
        for _ in 0..<heartCount {
            let node = SKNode()
            node.addChild(SKSpriteNode(texture: Art.emptyHeartTexture))
            let mask = SKSpriteNode(color: .white, size: CGSize(width: 60, height: 60))
            mask.anchorPoint = CGPoint(x: 0.5, y: 0)        // grows up from the bottom...
            mask.position = CGPoint(x: 0, y: -30)           // ...so shrinking it drains from the top
            let crop = SKCropNode()
            crop.maskNode = mask
            crop.addChild(SKSpriteNode(texture: Art.heartTexture))
            node.addChild(crop)
            heartRow.addChild(node)
            hearts.append((node, mask))
        }
        heartsLeft = heartCount
        layoutHearts()
        updateHealthSummary()
    }

    /// Lay the hearts out in a centred row that fits the space under the monster
    private func layoutHearts() {
        guard !hearts.isEmpty else { return }
        let size = min(hpH, hpW / (CGFloat(hearts.count) * 1.1))
        let gap = size * 1.1
        let x0 = mx - gap * CGFloat(hearts.count - 1) / 2
        for (i, h) in hearts.enumerated() {
            h.node.position = CGPoint(x: x0 + gap * CGFloat(i), y: hpY)
            h.node.setScale(size / 44)                      // the heart drawing is about 44pt wide
        }
    }

    /// Every frame: fill each heart according to the (smoothly sliding) health
    private func updateHearts() {
        let perHeart = CGFloat(maxHp) / CGFloat(max(1, hearts.count))
        for (i, h) in hearts.enumerated() {
            let fill = min(1, max(0, shownHp / perHeart - CGFloat(i)))   // 0 = empty, 1 = full
            h.mask.yScale = fill
        }
    }

    /// After a bonk: if any hearts just ran out, pop them so it's obvious
    private func popEmptiedHearts() {
        let perHeart = Double(maxHp) / Double(max(1, hearts.count))
        let left = Int((Double(hp) / perHeart).rounded(.up))
        guard left < heartsLeft else { return }
        for i in left..<heartsLeft where i < hearts.count {
            let node = hearts[i].node
            let k = node.xScale
            node.run(.sequence([.scale(to: k * 1.5, duration: 0.08), .scale(to: k, duration: 0.2)]))
            burst(at: node.position, color: Palette.items[0].base, count: 8)
        }
        heartsLeft = left
    }

    // MARK: - Touch: drag to connect

    /// Which cell is under a point? strict = the finger must be near the dot's middle,
    /// so a sloppy diagonal swipe doesn't grab the wrong neighbour.
    private func cellAt(_ p: CGPoint, strict: Bool) -> Cell? {
        let c = Int(floor((p.x - bx) / cs)), r = Int(floor((boardTop - p.y) / cs))
        guard c >= 0, r >= 0, c < N, r < N else { return nil }
        if strict {
            let m = center(c, CGFloat(r))
            if hypot(p.x - m.x, p.y - m.y) > cs * 0.44 { return nil }
        }
        return Cell(c: c, r: r)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !outOfMoves, !state.showSettings else { return }
        guard let t = touches.first else { return }
        pointer = t.location(in: world)
        idle = 0
        clearHint()
        Synth.shared.wake()
        if lightMode {
            if state.screen == .playing, !won { lightLayer.touchDown(pointer) }
            return
        }
        guard state.screen == .playing, !won, settled,
              let cell = cellAt(pointer, strict: false) else { return }
        if dot(cell).bomb {                      // tapping a bomb sets it off straight away
            detonate(cell)
            return
        }
        guard dot(cell).tile.plain else { return }   // rubble, keys and goo-covered treasures can't start a chain
        path = [cell]
        loop = false
        dragging = true
        dot(cell).node.setScale(1.14)
        Synth.shared.note(0)
        Haptics.tick()
        updateLine()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        if lightMode {
            if state.screen == .playing, !won, !outOfMoves { lightLayer.touchMoved(t.location(in: world)) }
            pointer = t.location(in: world)
            return
        }
        pointer = t.location(in: world)
        guard dragging, let last = path.last else { return }
        defer { updateLine() }
        guard let cell = cellAt(pointer, strict: true), cell != last else { return }

        // Going backwards un-picks the last dot
        if path.count >= 2, cell == path[path.count - 2] {
            let removed = path.removeLast()
            if !path.contains(removed) { dot(removed).node.setScale(1) }
            loop = false
            Synth.shared.note(path.count - 1)
            return
        }
        if loop { return }                                                   // a finished square can't grow
        guard abs(cell.c - last.c) + abs(cell.r - last.r) == 1 else { return } // up/down/left/right only
        let d = dot(cell)
        guard d.tile.plain, d.type == dot(last).type else { return }         // same treasure; never rubble, bombs, keys or goo

        path.append(cell)
        d.node.setScale(1.14)
        Haptics.tick()
        if path.dropLast(2).contains(cell) {                                 // back to an earlier dot = SQUARE!
            loop = true
            Synth.shared.loopChord()
        } else {
            Synth.shared.note(path.count - 1)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if lightMode {
            if lightLayer.touchUp(), !won, state.screen == .playing { moves += 1 }
            return
        }
        release()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if lightMode {
            if lightLayer.touchUp(), !won, state.screen == .playing { moves += 1 }
            return
        }
        for cell in path { dot(cell).node.setScale(1) }
        path = []; loop = false; dragging = false
        updateLine()
    }

    private func release() {
        guard dragging else { return }
        dragging = false
        for cell in path { dot(cell).node.setScale(1) }
        let chain = path, wasLoop = loop
        path = []; loop = false
        updateLine()

        if wasLoop {
            // a square grabs EVERY treasure of that colour on the board
            let t = dot(chain[0]).type
            flash(Palette.items[t].base)
            clear(board.cells(ofType: t))
        } else if chain.count >= 2 {
            // a long chain leaves a bomb where the finger lifted
            let makeBomb = board.earnsBomb(chainLength: chain.count, needed: bombChain)
            clear(chain, bombAt: makeBomb ? chain.last : nil)
        } else {
            return       // a single tap isn't a move
        }
        finishMove(chain: chain.count)
    }

    /// Two-player pass-and-play: a move is over, so it's the other player's go (a soft blip and the badge flips).
    private func passTurn() {
        guard state.twoPlayer else { return }
        state.passTurn()
        Synth.shared.peek()
    }

    /// Nest the helper beside the hearts, away from the boss's two speech bubbles.
    private func layoutBuddy(firing: Bool = false) {
        buddy.removeAllChildren()
        buddy.isHidden = lightMode || won
        let space = mx - hpW / 2
        let side = min(hpH * 1.55, space * 0.85)
        buddy.position = CGPoint(x: mx - hpW / 2 - side * 0.58, y: hpY + side * 0.1)
        let face = SKSpriteNode(texture: Art.friend)
        face.size = CGSize(width: side, height: side)
        buddy.addChild(face)
        let charge = Starfall(moves: moves).lights
        if charge == 2 && !Self.reduceMotion {
            face.run(.repeatForever(.sequence([.rotate(toAngle: 0.16, duration: 0.32),
                                               .rotate(toAngle: -0.16, duration: 0.32)])))
        }
        for i in 0..<3 {
            let lamp = SKShapeNode(circleOfRadius: side * 0.082)
            lamp.position = CGPoint(x: CGFloat(i-1) * side * 0.24, y: -side * 0.47)
            lamp.strokeColor = Palette.gold.light
            lamp.fillColor = i < charge ? Palette.gold.base : Palette.ink
            lamp.lineWidth = side * 0.025
            if firing {
                // Let all three lights shine through the launch before resetting.
                // A new move replaces the lamps, so this can't erase new progress.
                lamp.fillColor = Palette.gold.light
                lamp.run(.sequence([.wait(forDuration: 0.4), .run { [weak lamp] in
                    lamp?.fillColor = Palette.ink
                }]))
            }
            buddy.addChild(lamp)
        }
    }

    /// Use the same impact as a beam so the last star can win a room normally.
    /// Keeping the flight on fxLayer cancels it if the player restarts mid-arc.
    private func chargeStar(chain: Int) {
        let turn = Starfall(moves: moves)
        let damage = turn.damage(chain: chain)
        layoutBuddy(firing: damage > 0)
        guard damage > 0 else {
            Synth.shared.note(3 + turn.lights)
            if !Self.reduceMotion {
                buddy.run(.sequence([.scale(to: 1.22, duration: 0.09), .scale(to: 1, duration: 0.16)]), withKey: "hop")
            }
            return
        }
        Synth.shared.starfall()
        burst(at: buddy.position, color: Palette.gold.light, count: 10)
        if Self.reduceMotion {
            bonk(damage, beam: Palette.gold.base)
            return
        }
        let comet = SKSpriteNode(texture: Art.friend)
        comet.position = buddy.position
        comet.size = CGSize(width: ms * 0.82, height: ms * 0.82)
        fxLayer.addChild(comet)
        let arc = CGMutablePath()
        arc.move(to: buddy.position)
        arc.addQuadCurve(to: CGPoint(x: mx, y: my), control: CGPoint(x: buddy.position.x, y: my + ms * 1.65))
        // Stagger the translucent copies so the tail follows the same curved path.
        for i in 1...5 {
            let echo = SKSpriteNode(texture: Art.friend)
            echo.size = comet.size
            echo.position = buddy.position
            echo.alpha = 0.42 - CGFloat(i) * 0.06
            echo.setScale(1 - CGFloat(i) * 0.13)
            echo.zPosition = -0.1
            fxLayer.addChild(echo)
            echo.run(.sequence([.wait(forDuration: Double(i) * 0.024),
                                .follow(arc, asOffset: false, orientToPath: false, duration: 0.4), .removeFromParent()]))
        }
        comet.run(.sequence([.follow(arc, asOffset: false, orientToPath: false, duration: 0.4),
                             .run { [weak self] in self?.bonk(damage, beam: Palette.gold.base) }, .removeFromParent()]))
    }

    /// Count the move; bosses stomp after every few
    private func finishMove(chain: Int) {
        revealGhosts()                              // anything the ghost hid last time is back now
        moves += 1
        chargeStar(chain: chain)
        passTurn()
        // Roll the boss's next turn one move into the cycle: late enough that a heal sees the health the boss really has now,
        // early enough that the cue can go up after the move after this one.
        if spec.boss && moves % stompEvery == 1 { rollNextTrick() }
        updateTell()
        if spec.boss && !outOfMoves && moves % stompEvery == 0 {
            anticipate()                            // the last moments of the warning, then the boss acts
            run(.sequence([.wait(forDuration: 0.7), .run { [weak self] in self?.stomp() }]), withKey: "bossTurn")
        }
    }

    /// Tap on a bomb: boom, and the 3x3 around it clears (every treasure still bonks the monster)
    private func detonate(_ cell: Cell) {
        let centre = center(cell.c, CGFloat(cell.r))
        let result = board.detonate(at: cell)
        Synth.shared.boom()
        Haptics.thump()
        shake(0.3)
        burst(at: centre, color: Palette.gold.base, count: 18, power: 1.6)
        burst(at: centre, color: UIColor(hex: 0xff7a2a), count: 12, power: 1.2)
        play(result)
        finishMove(chain: 1)
    }

    /// The chain line: an ink line underneath a coloured line, plus a stretch to your finger
    private func updateLine() {
        // On the finishing move a little star rides the chain. It grows until
        // the bonus is full, and shrinks if the child backs up over a treasure.
        preview.isHidden = true
        if let last = path.last, Starfall(moves: moves).lights == 2 {
            let power = Starfall(moves: moves + 1).damage(chain: path.count)
            let side = cs * (0.32 + CGFloat(power) * 0.042)
            preview.size = CGSize(width: side, height: side)
            let point = center(last.c, CGFloat(last.r))
            preview.position = CGPoint(x: point.x + cs * 0.26, y: point.y + cs * 0.26)
            preview.isHidden = false
        }
        guard let first = path.first else {
            lineInk.path = nil; lineColor.path = nil; return
        }
        let p = CGMutablePath()
        for (i, cell) in path.enumerated() {
            let q = center(cell.c, CGFloat(cell.r))
            i == 0 ? p.move(to: q) : p.addLine(to: q)
        }
        if dragging && !loop { p.addLine(to: pointer) }
        lineInk.path = p
        lineColor.path = p
        lineColor.strokeColor = Palette.items[dot(first).type].base
    }

    // MARK: - Clearing

    /// The Board decides what clears and how the columns refill; this just plays it out.
    private func clear(_ chosen: [Cell], bombAt: Cell? = nil) {
        play(board.clear(chosen, bombAt: bombAt))
    }

    /// Animate whatever the Board just did: tiles fly to the monster, columns refill, a new bomb pops in.
    private func play(_ result: ClearResult) {
        if result.cracked > 0 { Synth.shared.crumble() }

        for (order, gone) in result.removed.enumerated() {
            let d = dots.removeValue(forKey: gone.tile.id)!
            let p = center(gone.cell.c, CGFloat(gone.cell.r))
            let t = gone.tile.bomb ? -2 : (gone.tile.rock ? -1 : gone.tile.type)   // -1 rubble, -2 bomb
            let tint = t == -2 ? Palette.gold.base : (t == -1 ? Palette.stone.light : Palette.items[t].base)
            burst(at: p, color: tint, count: 7)
            fly(type: t, from: p, delay: Double(order) * 0.07)   // one after another = rapid bonks
            d.node.removeFromParent()
        }
        // New treasures start above the board and fall into the gaps
        for s in result.spawned { addDot(for: s.tile, y: CGFloat(s.offset) - 0.6) }
        if result.rerolled { refreshDots() }
        for tile in result.cleaned {
            guard let d = dots[tile.id], let at = columnCell(of: tile) else { continue }
            d.wipeGoo()
            burst(at: center(at.c, CGFloat(at.r)), color: Palette.goo.base, count: 6)
        }
        if !result.cleaned.isEmpty { Synth.shared.wipe() }
        if let tile = result.newBomb, let d = dots[tile.id], let at = columnCell(of: tile) {
            d.refresh()                                       // swap the picture for the bomb
            d.sprite.setScale(1.6)                            // pops in big, then settles
            d.sprite.run(.scale(to: 1, duration: 0.3))
            burst(at: center(at.c, CGFloat(at.r)), color: Palette.gold.base, count: 8)
            Synth.shared.fuse()
        }
        Synth.shared.chime()
        Haptics.pop()
    }

    /// The key reached the bottom: it turns, a bonus chest pops up over the board and spills gold coins
    /// that fly to the monster (2 bonks each).
    private func openBonusChest(_ result: ClearResult) {
        clearHint()
        guard let gone = result.removed.first, let keyDot = dots.removeValue(forKey: gone.tile.id) else { return }
        let at = center(gone.cell.c, CGFloat(gone.cell.r))
        keyDot.node.run(.sequence([.group([.scale(to: 1.8, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
        for s in result.spawned { addDot(for: s.tile, y: CGFloat(s.offset) - 0.6) }   // the column refills
        if result.rerolled { refreshDots() }
        Synth.shared.unlock()
        Haptics.success()
        burst(at: at, color: Palette.gold.base, count: 12, power: 1.3)

        let chest = SKNode()
        chest.addChild(SKSpriteNode(texture: Art.chestBase))
        let lid = SKSpriteNode(texture: Art.chestLid)
        lid.anchorPoint = Art.chestLidAnchor
        lid.position = CGPoint(x: 0, y: 0.1 * MonsterArt.S)
        chest.addChild(lid)
        chest.addChild(SKSpriteNode(texture: Art.chestLock))
        let spot = CGPoint(x: bx + bs / 2, y: by + bs / 2)
        chest.position = spot
        chest.zPosition = 8
        chest.setScale(0.01)
        chest.name = "pendingDamage"
        fxLayer.addChild(chest)
        let full = cs * 1.3 / MonsterArt.S
        let pop = SKAction.scale(to: full, duration: 0.3)
        pop.timingMode = .easeOut
        lid.run(.sequence([.wait(forDuration: 0.35), .rotate(toAngle: 0.5, duration: 0.4)]))
        chest.run(.sequence([
            pop,
            .wait(forDuration: 0.3),
            .run { [weak self] in
                guard let self else { return }
                self.burst(at: spot, color: Palette.gold.base, count: 14, power: 1.4)
                for i in 0..<4 { self.fly(type: -3, from: spot, delay: Double(i) * 0.12) }
            },
            .wait(forDuration: 0.8),
            .group([.fadeOut(withDuration: 0.3), .scale(to: full * 0.6, duration: 0.3)]),
            .removeFromParent(),
        ]))
    }

    /// Where on the board a tile is right now
    private func columnCell(of tile: Tile) -> Cell? {
        for c in 0..<N { for r in 0..<N where board.grid[c][r] === tile { return Cell(c: c, r: r) } }
        return nil
    }

    /// Send a treasure flying in an arc up to the monster; it bonks when it lands
    private func fly(type t: Int, from start: CGPoint, delay: TimeInterval) {
        let s = SKSpriteNode(texture: t == -3 ? Art.itemTextures[3] : (t == -2 ? Art.bombTexture : (t < 0 ? Art.rockTexture : Art.itemTextures[t])))
        s.size = CGSize(width: dotSize, height: dotSize)
        s.position = start
        s.zPosition = 5
        s.name = "pendingDamage"
        fxLayer.addChild(s)
        let end = CGPoint(x: mx, y: my)
        let control = CGPoint(x: (start.x + end.x) / 2 + (start.x < end.x ? -80 : 80), y: max(start.y, end.y) + 60)
        let arc = CGMutablePath()
        arc.move(to: start)
        arc.addQuadCurve(to: end, control: control)
        let follow = SKAction.follow(arc, asOffset: false, orientToPath: false, duration: 0.45)
        let shrink = SKAction.scale(to: 0.5, duration: 0.45)
        follow.timingMode = .easeIn; shrink.timingMode = .easeIn
        s.run(.sequence([
            .wait(forDuration: delay),
            .group([follow, shrink]),
            .run { [weak self] in
                guard let self else { return }
                self.bonk(self.spec.boss && t == self.spec.weak ? 3 : (t == -3 ? 2 : 1))   // -3 = a bonus-chest coin
            },
            .removeFromParent(),
        ]))
    }

    /// A finished light path fires a beam from where it ended up to the boss; it bonks when it lands.
    /// Each pair does an equal share of the boss's hearts (the last one takes the remainder), and a
    /// pair only ever fires once, so re-drawing a path never hurts or heals anyone.
    private func fireBeam(pair: Int, from start: CGPoint) {
        guard !won, boltsFired < bolts.count else { return }
        let dmg = bolts[boltsFired]
        boltsFired += 1
        passTurn()                                  // in the light puzzle each beam is one turn
        let colour = Palette.items[lightLayer.puzzle.pairs[pair].color]
        Synth.shared.beam()
        burst(at: start, color: colour.light, count: 10, power: 1.2)

        let orb = SKSpriteNode(texture: Art.glow(.dungeon))     // a bright ball of light (tinted below)...
        orb.color = colour.base
        orb.colorBlendFactor = 1
        orb.blendMode = .add
        orb.size = CGSize(width: cs * 3, height: cs * 3)
        orb.position = start
        orb.zPosition = 6
        let core = SKSpriteNode(texture: Art.itemTextures[lightLayer.puzzle.pairs[pair].color])
        core.size = CGSize(width: cs * 0.8, height: cs * 0.8)
        orb.addChild(core)
        orb.name = "pendingDamage"
        fxLayer.addChild(orb)
        let end = CGPoint(x: mx, y: my)
        let control = CGPoint(x: (start.x + end.x) / 2 + (start.x < end.x ? -60 : 60), y: max(start.y, end.y) + 50)
        let arc = CGMutablePath()
        arc.move(to: start)
        arc.addQuadCurve(to: end, control: control)
        let follow = SKAction.follow(arc, asOffset: false, orientToPath: false, duration: 0.55)
        follow.timingMode = .easeIn
        orb.run(.sequence([
            .wait(forDuration: 0.25),
            .group([follow, .scale(to: 0.6, duration: 0.55)]),
            .run { [weak self] in self?.bonk(dmg, beam: colour.base) },
            .removeFromParent(),
        ]))
    }

    /// dmg = how many bonks this hit is worth (3 for the boss's weakness; `beam` marks a light beam)
    private func bonk(_ dmg: Int, beam: UIColor? = nil) {
        guard !won, let m = monster else { return }
        hp = max(0, hp - dmg)
        m.hit()
        m.setHealth(CGFloat(hp) / CGFloat(maxHp))      // bandages, worried face, dizzy stars, shrinking
        popEmptiedHearts()
        updateHealthSummary()
        Synth.shared.hit()
        floatNumber(for: dmg)
        let top = CGPoint(x: mx, y: my + ms * 0.2)
        if let beam {
            Synth.shared.zing()
            Haptics.thump()
            shake(0.2)
            burst(at: top, color: beam, count: 14, power: 1.4)
            burst(at: top, color: .white, count: 6, power: 1)
        } else if dmg > 1 {
            Synth.shared.zing()
            Haptics.thump()
            shake(0.15)
            burst(at: top, color: Palette.gold.base, count: 3 * dmg, power: 1.4)
        } else {
            burst(at: top, color: .white, count: 3)
        }
        if hp == 0 { win() }
    }

    /// The monster recovers `amount` hp (never above full). It grows back, the plasters peel off, the hearts refill
    /// (`updateHearts` redraws them from `shownHp` every frame, so they climb back by themselves) and a little
    /// sparkle and a soft tune play. In a normal game the only caller is the opt-in idle recovery (`update` ticks
    /// `Recovery` when a parent switched it on); the debug switch `DD_HEAL` also drives it. Light-puzzle bosses never
    /// heal: each beam is paid once per colour, so redrawing "never hurts or heals".
    private func heal(_ amount: Int) {
        guard !won, !lightMode, let m = monster, amount > 0, hp < maxHp else { return }
        hp = min(maxHp, hp + amount)
        m.setHealth(CGFloat(hp) / CGFloat(maxHp))
        // keep `heartsLeft` in step, so the next bonk only pops hearts that really ran out then
        let perHeart = Double(maxHp) / Double(max(1, hearts.count))
        heartsLeft = max(heartsLeft, Int((Double(hp) / perHeart).rounded(.up)))
        m.healSparkle()
        Synth.shared.heal()
        Haptics.tick()
        updateHealthSummary()
    }

    /// A small "-1" / "-3" that pops up above the monster and floats away. Each hit lands a little to one side
    /// so a rapid chain of bonks makes a fountain of numbers instead of one unreadable pile.
    private func floatNumber(for damage: Int) {
        let style = BonkStyle.make(damage: damage)
        let key = "\(style.text)-\(Int(ms * style.scale))"
        let texture: SKTexture
        if let cached = bonkLabels[key] {
            texture = cached
        } else {
            texture = Art.label(style.text, size: max(16, ms * CGFloat(style.scale)),
                                fill: style.tone == .gold ? Palette.gold.light : .white, outline: 4)
            bonkLabels[key] = texture
        }
        let n = SKSpriteNode(texture: texture)
        let side: CGFloat = Bool.random() ? -1 : 1
        n.position = CGPoint(x: mx + side * CGFloat.random(in: 0.3...0.6) * ms, y: my + ms * 0.65)
        n.zPosition = 12
        n.setScale(0.5)
        fxLayer.addChild(n)
        let pop = SKAction.scale(to: 1.15, duration: 0.09)
        pop.timingMode = .easeOut
        n.run(.sequence([
            pop,
            .group([
                .moveBy(x: 0, y: ms * 0.55, duration: 0.7),
                .sequence([.wait(forDuration: 0.3), .fadeOut(withDuration: 0.4)]),
                .scale(to: 1, duration: 0.2),
            ]),
            .removeFromParent(),
        ]))
    }

    /// Write the room to disk once things have gone quiet after a change (a move, a bonk, a boss attack).
    /// Waiting for `settled` means we never save a board that is mid-fall, and a saved hp is the real one.
    /// Light-puzzle bosses aren't saved (they restart fresh), and a won room has nothing to resume.
    private func saveRoomIfNeeded() {
        guard saveDirty, !won, !lightMode, state.screen == .playing, !dragging, settled,
              abs(shownHp - CGFloat(hp)) < 0.5 else { return }
        saveDirty = false
        RoomSave.write(RoomSnapshot(level: state.level, colors: colors, hp: hp, maxHp: maxHp,
                                    moves: moves, weak: spec.weak, tiles: board.snapshotTiles(),
                                    regained: recovery.regained))
    }

    private func win() {
        won = true
        buddy.isHidden = true
        RoomSave.clear()
        let beat = spec
        bubble?.run(.sequence([.fadeOut(withDuration: 0.2), .removeFromParent()]))
        bubble = nil
        hideTell()
        state.level += 1
        let next = MonsterSpec.forRoom(state.level, bossEvery: bossEvery)
        run(.sequence([
            .wait(forDuration: 0.3),
            .run { [weak self] in
                guard let self else { return }
                let at = CGPoint(x: self.mx, y: self.my)
                for k in 0..<(beat.boss ? 4 : 2) {
                    self.burst(at: at, color: k % 2 == 0 ? beat.tone.base : Palette.gold.base, count: 22, power: 2)
                }
                self.monster?.poof()
                self.monster = nil
                self.showChest(crown: beat.boss)
                Synth.shared.fanfare()
                if beat.boss { Synth.shared.fanfare(delay: 0.45) }
                Haptics.success()
            },
            .wait(forDuration: 1.4),
            .run { [weak self] in self?.state.roomCleared(beat: beat, next: next) },
        ]))
    }

    // MARK: - Boss stuff

    /// Every few moves the boss stomps and 2 dots turn into rubble.
    /// Rubble can't be connected; clear a dot next to it to crack it.
    private func stomp() {
        guard !won, spec.boss else { return }
        // Each turn is a roll between the boss's own trick, a scramble, and (if a parent allows it) a heal. The roll was made
        // a move or two ago (see `finishMove`) so the picture cue could warn about it; check a heal is still allowed.
        let trick = BossTricks.usable(nextTrick, healAllowed: bossHealAllowed)
        lastTrick = trick
        hideTell()
        switch trick {
        case .scramble: scrambleAttack(); return
        case .heal: bossHeal(); return
        case .signature: break
        }
        switch spec.attack {
        case .goo:   slimeAttack(); return
        case .swap:  batAttack(); return
        case .ghost: ghostAttack(); return
        case .stomp: break
        }
        shake(0.45)
        Synth.shared.roar()
        Haptics.thump()
        let rocked = board.addRubble(count: 2, avoiding: path)
        for cell in rocked {
            let d = dot(cell)
            d.refresh()
            d.sprite.setScale(1.7)                       // pops in big, then settles
            d.sprite.run(.scale(to: 1, duration: 0.25))
            burst(at: center(cell.c, CGFloat(cell.r)), color: Palette.stone.light, count: 8)
        }
        refreshDots()        // ensureMove may have re-coloured the board
    }

    /// The boss re-deals the board: every ordinary treasure trades colours with another, popping back in with a little
    /// whoosh. Nothing is lost and a move always exists. (The screen shake respects Reduce Motion; the pop is small.)
    private func scrambleAttack() {
        shake(0.25)
        let moved = board.scramble(avoiding: path)
        guard !moved.isEmpty else { return }
        Synth.shared.scramble()
        Haptics.pop()
        refreshDots()
        for cell in moved {
            let d = dot(cell)
            d.sprite.setScale(0.2)
            d.sprite.run(.sequence([.wait(forDuration: Double(cell.c) * 0.03), .scale(to: 1, duration: 0.25)]))
        }
        burst(at: center(N / 2, CGFloat(N / 2)), color: UIColor(hex: 0xcfd8ff), count: Self.reduceMotion ? 6 : 14)
        saveDirty = true
    }

    /// Is a boss heal on the menu right now? (A parent switched it on, and there is health and cap left to give.)
    private var bossHealAllowed: Bool { state.bossHeal && recovery.canHeal(hp: hp) }

    /// Roll what the boss does on its next turn.
    private func rollNextTrick() {
        if let forced = forcedTrick { nextTrick = forced; return }
        nextTrick = BossTricks.roll(Double.random(in: 0..<1), odds: spec.odds, healAllowed: bossHealAllowed, last: lastTrick)
    }

    // MARK: The warning cue

    /// Show or hide the picture warning, depending on how close the boss's next turn is.
    private func updateTell() {
        guard spec.boss, !lightMode, !won else { hideTell(); return }
        if nextTrick == .heal && !bossHealAllowed { rollNextTrick() }     // never warn about a heal that can no longer happen
        if BossTricks.tellShows(moves: moves, stompEvery: stompEvery, next: nextTrick) {
            showTell(nextTrick)
        } else if moves % stompEvery != 0 {
            hideTell()                          // (right after the 3rd move it stays up until the boss acts)
        }
    }

    /// Picture-only bubble: two treasures swapping places (scramble) or a heart with a plus (heal). Opposite the weakness bubble.
    private func makeTell(_ kind: BossTrick) -> SKNode {
        let node = SKNode()
        let inner = SKNode()                    // the pop-in and pulse run on this one, so they can't fight `positionTell`'s scale
        let r: CGFloat = 40
        let bg = SKSpriteNode(texture: Art.bubble(r))
        bg.xScale = -1                          // the tail points to the boss, who is on the right
        inner.addChild(bg)
        func icon(_ t: SKTexture, _ side: CGFloat, at x: CGFloat) {
            let s = SKSpriteNode(texture: t)
            s.size = CGSize(width: side, height: side * t.size().height / max(1, t.size().width))
            s.position = CGPoint(x: x, y: 0)
            inner.addChild(s)
        }
        switch kind {
        case .scramble:
            icon(Art.itemTextures[0], r * 0.7, at: -r * 0.7)
            icon(Art.swapArrows(r * 0.62), r * 0.62, at: 0)
            icon(Art.itemTextures[1], r * 0.7, at: r * 0.7)
        case .heal:
            icon(Art.heartTexture, r * 1.25, at: -r * 0.35)
            icon(Art.plusSign(r * 0.62), r * 0.62, at: r * 0.62)
        case .signature:
            break
        }
        node.addChild(inner)
        inner.alpha = 0
        inner.setScale(0.3)
        inner.run(.group([.fadeIn(withDuration: 0.15), .sequence([.scale(to: 1.15, duration: 0.2), .scale(to: 1, duration: 0.1)])]))
        if !Self.reduceMotion {
            let grow = SKAction.scale(by: 1.06, duration: 0.3)
            inner.run(.sequence([.wait(forDuration: 0.4), .repeatForever(.sequence([grow, grow.reversed()]))]))
        }
        return node
    }

    private func showTell(_ kind: BossTrick) {
        guard kind != .signature, !won, !lightMode else { return }
        if tell != nil && tellKind == kind { return }             // already showing it
        hideTell(animated: false)
        let t = makeTell(kind)
        hudLayer.addChild(t)
        tell = t; tellKind = kind
        positionTell()
        Synth.shared.tell()
        Haptics.tick()
    }

    private func hideTell(animated: Bool = true) {
        if animated { tell?.run(.sequence([.fadeOut(withDuration: 0.15), .removeFromParent()])) } else { tell?.removeFromParent() }
        tell = nil; tellKind = nil
    }

    /// Opposite shoulder from the weakness bubble, kept on the screen.
    private func positionTell() {
        guard let t = tell else { return }
        let k = max(0.7, ms / 90)
        t.setScale(k)
        let halfW = 40 * 1.45 * k
        t.position = CGPoint(x: max(halfW + 6, mx - ms * 1.5), y: my + ms * 0.85)
    }

    /// The last moments before the boss acts (the cue is already up): a scramble makes every treasure wobble, a heal makes the
    /// boss breathe in. Skipped under Reduce Motion (the bubble alone is the warning).
    private func anticipate() {
        guard !Self.reduceMotion else { return }
        switch BossTricks.usable(nextTrick, healAllowed: bossHealAllowed) {
        case .scramble:
            let wiggle = SKAction.sequence([.rotate(toAngle: 0.14, duration: 0.07), .rotate(toAngle: -0.14, duration: 0.14),
                                            .rotate(toAngle: 0.14, duration: 0.14), .rotate(toAngle: -0.14, duration: 0.14),
                                            .rotate(toAngle: 0, duration: 0.07)])
            for d in dots.values { d.sprite.run(wiggle, withKey: "wiggle") }
        case .heal:
            monster?.inhale()
        case .signature:
            break
        }
    }

    /// The boss gets a little health back (only when a parent switched it on; shares the idle-recovery cap).
    private func bossHeal() {
        let amount = recovery.bossHeal(hp: hp)
        guard amount > 0 else { return }
        heal(amount)                                  // sparkle, sound and hearts; raising hp also marks the room to be saved
    }

    /// The bat boss's turn: two treasures swap places. The pictures slide across to each other's cell.
    private func batAttack() {
        shake(0.2)
        guard let (a, b) = board.swapTwo(avoiding: path) else { return }
        Synth.shared.flap()
        Haptics.pop()
        refreshDots()
        for (from, to) in [(b, a), (a, b)] {                  // each dot's picture starts at the other's cell
            let d = dot(to)
            let start = CGPoint(x: center(from.c, CGFloat(from.r)).x - center(to.c, CGFloat(to.r)).x,
                                y: center(from.c, CGFloat(from.r)).y - center(to.c, CGFloat(to.r)).y)
            d.sprite.position = start
            d.sprite.zPosition = 3
            let slide = SKAction.move(to: .zero, duration: 0.4)
            slide.timingMode = .easeInEaseOut
            d.sprite.run(.sequence([slide, .run { d.sprite.zPosition = 0 }]), withKey: "swap")
            burst(at: center(to.c, CGFloat(to.r)), color: UIColor(hex: 0x9b7ff0), count: 5)
        }
    }

    /// The ghost boss's turn: two treasures fade to a shimmer until the next move.
    private func ghostAttack() {
        shake(0.15)
        Synth.shared.spook()
        for cell in board.ghostify(count: 2, avoiding: path) {
            dot(cell).refresh()                               // starts the shimmer
            burst(at: center(cell.c, CGFloat(cell.r)), color: UIColor(hex: 0xcfd8ff), count: 6)
        }
    }

    /// The move is over: the ghost's treasures pop back into view.
    private func revealGhosts() {
        let back = board.revealGhosts()
        guard !back.isEmpty else { return }
        Synth.shared.peek()
        for tile in back {
            guard let d = dots[tile.id], let at = columnCell(of: tile) else { continue }
            d.refresh()                                       // stops the shimmer and fades back in
            burst(at: center(at.c, CGFloat(at.r)), color: .white, count: 4)
        }
    }

    /// The slime boss's turn: 2 treasures get covered in goo. Wipe it off by clearing anything next to it.
    private func slimeAttack() {
        shake(0.3)
        Synth.shared.splat()
        Haptics.thump()
        let covered = board.addGoo(count: 2, avoiding: path)
        for cell in covered { dot(cell).refresh() }      // shows the goo (sized while it is still at normal scale)
        refreshDots()                                     // ensureMove may have re-coloured the board
        for cell in covered {                             // then the splat: it lands big and settles
            let d = dot(cell)
            d.gooSprite?.setScale(1.8)
            d.gooSprite?.run(.scale(to: 1, duration: 0.25))
            burst(at: center(cell.c, CGFloat(cell.r)), color: Palette.goo.base, count: 8)
        }
    }

    /// Speech bubble showing the boss's weakness as a picture + "x3" (no reading needed)
    private func makeBubble() -> SKNode {
        let node = SKNode()
        let r: CGFloat = 40
        node.addChild(SKSpriteNode(texture: Art.bubble(r)))
        let item = SKSpriteNode(texture: Art.itemTextures[spec.weak])
        item.size = CGSize(width: r * 1.2, height: r * 1.2)
        item.position = CGPoint(x: -r * 0.38, y: 0)
        node.addChild(item)
        let x3 = SKSpriteNode(texture: Art.label("x3", size: r * 0.62, fill: UIColor(hex: 0xd63a3a), outline: 0))
        x3.position = CGPoint(x: r * 0.5, y: 0)
        node.addChild(x3)
        let grow = SKAction.scale(by: 1.06, duration: 0.3), shrinkBack = grow.reversed()
        node.run(.repeatForever(.sequence([grow, shrinkBack])))
        return node
    }

    private func positionBubble() {
        guard let b = bubble else { return }
        let k = max(0.7, ms / 90)                    // scale with the monster
        b.setScale(k)
        let halfW = 40 * 1.45 * k
        b.position = CGPoint(x: min(size.width - halfW - 6, mx + ms * 1.5), y: my + ms * 0.85)
    }

    /// Big "BOSS!" that zooms in and fades
    private func showBanner(_ text: String) {
        let s = SKSpriteNode(texture: Art.label(text, size: min(96, size.width * 0.2), fill: UIColor(hex: 0xff5a3c), outline: 7))
        s.position = CGPoint(x: bx + bs / 2, y: by + bs * 0.7)
        s.zRotation = 0.06
        s.zPosition = 20
        s.setScale(0.3)
        fxLayer.addChild(s)
        let pop = SKAction.scale(to: 1.1, duration: 0.2)
        pop.timingMode = .easeOut
        s.run(.sequence([pop, .group([.scale(to: 1.3, duration: 1.4), .sequence([.wait(forDuration: 1.0), .fadeOut(withDuration: 0.4)])]), .removeFromParent()]))
    }

    // MARK: - Accessibility

    /// The system "Reduce Motion" switch (Settings > Accessibility > Motion)
    static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    /// Keep the text VoiceOver reads for the board in step with the monster's health.
    /// It has to be called whenever `hp` changes (a bonk, a heal, a resumed room), or VoiceOver keeps saying the
    /// monster is at full health.
    private func updateHealthSummary() {
        state.healthSummary = HealthSummary.text(hp: hp, maxHp: maxHp, hearts: hearts.count)
    }

    // MARK: - Effects

    /// Burst of little cel stars. They're white stars tinted to `color` (the ink outline stays dark).
    private func burst(at p: CGPoint, color: UIColor, count originalCount: Int, power originalPower: CGFloat = 1) {
        // Reduce Motion: a few stars drifting gently instead of a big spray
        let count = Self.reduceMotion ? max(2, originalCount / 3) : originalCount
        let power = Self.reduceMotion ? min(originalPower, 1) * 0.5 : originalPower
        let e = SKEmitterNode()
        e.particleTexture = Art.starTexture
        e.particleBirthRate = 4000
        e.numParticlesToEmit = count
        e.particleLifetime = 0.7
        e.particleLifetimeRange = 0.25
        e.emissionAngleRange = .pi * 2
        e.particleSpeed = 220 * power
        e.particleSpeedRange = 160 * power
        e.yAcceleration = -900
        e.particleAlphaSpeed = -1.3
        e.particleScale = 0.3 * max(0.7, cs / 60)
        e.particleScaleRange = 0.15
        e.particleRotationRange = .pi * 2
        e.particleRotationSpeed = 6
        e.particleColor = color
        e.particleColorBlendFactor = 1
        e.position = p
        e.zPosition = 10
        fxLayer.addChild(e)
        e.run(.sequence([.wait(forDuration: 1.3), .removeFromParent()]))
    }

    /// The board flashes the colour of the square you just made
    private func flash(_ color: UIColor) {
        flashNode.fillColor = color
        flashNode.removeAllActions()
        flashNode.alpha = 0.35
        flashNode.run(.fadeOut(withDuration: 0.5))
    }

    private func shake(_ duration: TimeInterval) {
        guard !Self.reduceMotion else { return }      // Reduce Motion: the screen never jolts
        let steps = max(2, Int(duration / 0.04))
        var moves: [SKAction] = []
        for i in 0..<steps {
            let k = 10 * (1 - CGFloat(i) / CGFloat(steps))       // shakes less and less
            moves.append(.move(to: CGPoint(x: .random(in: -k...k), y: .random(in: -k...k)), duration: 0.04))
        }
        moves.append(.move(to: .zero, duration: 0.04))
        world.removeAction(forKey: "shake")
        world.run(.sequence(moves), withKey: "shake")
    }

    /// Treasure chest that pops up where the monster was (with the crown floating out after a boss)
    private func showChest(crown: Bool) {
        let node = SKNode()
        node.addChild(SKSpriteNode(texture: Art.chestBase))
        let lid = SKSpriteNode(texture: Art.chestLid)
        lid.anchorPoint = Art.chestLidAnchor
        lid.position = CGPoint(x: 0, y: 0.1 * MonsterArt.S)
        node.addChild(lid)
        node.addChild(SKSpriteNode(texture: Art.chestLock))
        lid.run(.sequence([.wait(forDuration: 0.25), .rotate(toAngle: 0.5, duration: 0.6)]))
        if crown {
            let c = SKSpriteNode(texture: Art.crown)
            c.position = CGPoint(x: 0, y: 0.4 * MonsterArt.S)
            c.alpha = 0
            node.addChild(c)
            c.run(.sequence([.wait(forDuration: 0.4), .group([.fadeIn(withDuration: 0.3), .moveBy(x: 0, y: 0.6 * MonsterArt.S, duration: 0.8)])]))
        }
        node.position = CGPoint(x: mx, y: my - ms * 0.2)
        node.setScale(0.01)
        monsterLayer.addChild(node)
        let full = ms * 0.9 / MonsterArt.S
        let pop = SKAction.scale(to: full, duration: 0.3)
        pop.timingMode = .easeOut
        node.run(pop)
        // gold sparkles while the chest is open
        let at = node.position
        node.run(.repeatForever(.sequence([.wait(forDuration: 0.25), .run { [weak self] in
            self?.burst(at: CGPoint(x: at.x + .random(in: -40...40), y: at.y + 20), color: Palette.gold.base, count: 2, power: 0.6)
        }])))
        chest = node
    }

    /// Wall torch: warm additive glow + wooden handle + flickering flame
    private func makeTorch() -> SKNode {
        let t = SKNode()
        let glow = SKSpriteNode(texture: Art.glow(.dungeon))
        glow.name = "glow"
        glow.blendMode = .add
        glow.position = CGPoint(x: 0, y: Art.torchS)
        glow.run(.repeatForever(.sequence([.fadeAlpha(to: 0.8, duration: 0.13), .fadeAlpha(to: 1, duration: 0.17)])))
        t.addChild(glow)
        let stick = SKSpriteNode(texture: Art.torchStick)
        stick.anchorPoint = Art.torchStickAnchor
        t.addChild(stick)
        let flame = SKSpriteNode(texture: Art.flame(.dungeon))
        flame.name = "flame"
        flame.anchorPoint = Art.flameAnchor
        flame.run(.repeatForever(.sequence([
            .scaleX(to: 1.06, y: 0.93, duration: 0.08),
            .scaleX(to: 0.95, y: 1.07, duration: 0.11),
            .scaleX(to: 1.0, y: 1.0, duration: 0.07),
        ])))
        t.addChild(flame)
        return t
    }
}
