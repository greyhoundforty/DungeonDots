//  LightLayer.swift
//  The picture and touch handling for the "power the light" boss puzzle. The rules live in
//  FlowPuzzle (pure Swift); this node only draws them and turns finger movement into moves.
//
//  It is a child of GameScene's `world` node, so its coordinates are the scene's screen
//  coordinates (y grows UP; row 0 of the puzzle is the TOP row, like the dot board).

import SpriteKit

final class LightLayer: SKNode {
    private(set) var puzzle = FlowPuzzle(n: FlowPuzzle.gridSize, pairs: [], solution: [])

    /// Called once per pair when it first joins up: which pair, and where on screen its path ended.
    var onConnected: ((_ pair: Int, _ at: CGPoint) -> Void)?

    let hintDelay: TimeInterval = 5

    // Geometry, set by `layout(...)`
    private var bx: CGFloat = 0, top: CGFloat = 0, cs: CGFloat = 50

    // Pictures. Back to front: ink line, coloured line, shine line, hint trail, gems.
    private let inkLayer = SKNode(), colorLayer = SKNode(), shineLayer = SKNode()
    private let hintLayer = SKNode(), gemLayer = SKNode()
    private var inkLines: [SKShapeNode] = [], colorLines: [SKShapeNode] = [], shineLines: [SKShapeNode] = []
    private var gems: [[SKNode]] = []          // two per pair (one at each light)
    private var glows: [[SKSpriteNode]] = []

    // Touch + hint state
    private var drewStep = false
    private var drawing: Int?                  // pair being drawn right now
    private var pointer = CGPoint.zero
    private var idle: TimeInterval = 0
    private var hintPair: Int?

    override init() {
        super.init()
        for l in [inkLayer, colorLayer, shineLayer, hintLayer, gemLayer] { addChild(l) }
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private var n: Int { puzzle.n }
    private func center(_ cell: Cell) -> CGPoint {
        CGPoint(x: bx + cs * (CGFloat(cell.c) + 0.5), y: top - cs * (CGFloat(cell.r) + 0.5))
    }

    // MARK: - Setup

    /// Start a new puzzle: build a line and two gems for every pair.
    func configure(_ p: FlowPuzzle) {
        puzzle = p
        drewStep = false
        drawing = nil
        hintPair = nil
        idle = 0
        for l in [inkLayer, colorLayer, shineLayer, hintLayer, gemLayer] { l.removeAllChildren() }
        inkLines = []; colorLines = []; shineLines = []; gems = []; glows = []

        for pair in p.pairs {
            let tone = Palette.items[pair.color]
            func line(_ color: UIColor, in layer: SKNode) -> SKShapeNode {
                let s = SKShapeNode()
                s.strokeColor = color
                s.lineCap = .round
                s.lineJoin = .round
                layer.addChild(s)
                return s
            }
            inkLines.append(line(Palette.ink, in: inkLayer))
            colorLines.append(line(tone.base, in: colorLayer))
            shineLines.append(line(tone.light.withAlphaComponent(0.9), in: shineLayer))

            var nodes: [SKNode] = [], halos: [SKSpriteNode] = []
            for _ in 0..<2 {
                let node = SKNode()
                let halo = SKSpriteNode(texture: Art.glow(.dungeon))   // soft light behind the gem (fully tinted below, so the world doesn't matter)
                halo.color = tone.base
                halo.colorBlendFactor = 1
                halo.blendMode = .add
                halo.run(.repeatForever(.sequence([.fadeAlpha(to: 0.55, duration: 0.8), .fadeAlpha(to: 1, duration: 0.8)])))
                node.addChild(halo)
                node.addChild(SKSpriteNode(texture: Art.itemTextures[pair.color]))
                gemLayer.addChild(node)
                nodes.append(node); halos.append(halo)
            }
            gems.append(nodes); glows.append(halos)
        }
    }

    /// Fit to the board: `bx`/`by` is the board's bottom-left, `cs` the cell size.
    func layout(bx: CGFloat, by: CGFloat, cs: CGFloat) {
        self.bx = bx
        self.cs = cs
        top = by + cs * CGFloat(n)
        for (i, pair) in puzzle.pairs.enumerated() {
            for (k, cell) in [pair.a, pair.b].enumerated() {
                gems[i][k].position = center(cell)
                (gems[i][k].children[1] as? SKSpriteNode)?.size = CGSize(width: cs * 0.8, height: cs * 0.8)
                glows[i][k].size = CGSize(width: cs * 2.4, height: cs * 2.4)
            }
            inkLines[i].lineWidth = cs * 0.38
            colorLines[i].lineWidth = cs * 0.26
            shineLines[i].lineWidth = cs * 0.07
        }
        refreshPaths()
        if hintPair != nil { clearHint() }
    }

    /// Redraw every path from the puzzle
    private func refreshPaths() {
        for i in puzzle.pairs.indices {
            let cells = puzzle.paths[i]
            guard let first = cells.first else {
                inkLines[i].path = nil; colorLines[i].path = nil; shineLines[i].path = nil
                continue
            }
            let p = CGMutablePath(), shine = CGMutablePath()
            let nudge = CGPoint(x: -cs * 0.05, y: cs * 0.05)            // the highlight sits up-left
            let start = center(first)
            p.move(to: start)
            shine.move(to: CGPoint(x: start.x + nudge.x, y: start.y + nudge.y))
            for cell in cells.dropFirst() {
                let q = center(cell)
                p.addLine(to: q)
                shine.addLine(to: CGPoint(x: q.x + nudge.x, y: q.y + nudge.y))
            }
            if cells.count == 1 {       // a lone dot: a zero-length line draws as a round blob
                p.addLine(to: CGPoint(x: start.x + 0.01, y: start.y))
                shine.addLine(to: CGPoint(x: start.x + nudge.x + 0.01, y: start.y + nudge.y))
            }
            inkLines[i].path = p; colorLines[i].path = p; shineLines[i].path = shine
        }
    }

    // MARK: - Touch

    private func cellAt(_ p: CGPoint, strict: Bool) -> Cell? {
        let c = Int(floor((p.x - bx) / cs)), r = Int(floor((top - p.y) / cs))
        guard c >= 0, r >= 0, c < n, r < n else { return nil }
        let cell = Cell(c: c, r: r)
        if strict {
            let m = center(cell)
            if hypot(p.x - m.x, p.y - m.y) > cs * 0.44 { return nil }
        }
        return cell
    }

    func touchDown(_ p: CGPoint) {
        drewStep = false
        pointer = p
        idle = 0
        clearHint()
        guard let cell = cellAt(p, strict: false), let i = puzzle.begin(at: cell) else { drawing = nil; return }
        drawing = i
        Synth.shared.note(0)
        Haptics.tick()
        refreshPaths()
    }

    func touchMoved(_ p: CGPoint) {
        idle = 0
        // A fast finger can jump over a cell between two touch events, so test points along the way
        let from = pointer
        let steps = max(1, Int(ceil(hypot(p.x - from.x, p.y - from.y) / (cs * 0.25))))
        for k in 1...steps {
            let t = CGFloat(k) / CGFloat(steps)
            step(to: CGPoint(x: from.x + (p.x - from.x) * t, y: from.y + (p.y - from.y) * t))
        }
        pointer = p
    }

    /// Feed one point of the finger's trail into the puzzle
    private func step(to p: CGPoint) {
        guard let i = drawing, let cell = cellAt(p, strict: true) else { return }
        let before = puzzle.paths.map { $0.count }
        let move = puzzle.extend(i, to: cell)
        guard move != .rejected else { return }
        drewStep = true

        switch move {
        case .extended: Synth.shared.note(puzzle.paths[i].count - 1); Haptics.tick()
        case .shrunk: Synth.shared.note(max(0, puzzle.paths[i].count - 1))
        case .completed: Synth.shared.lightOn(); Haptics.pop()
        case .rejected: break
        }
        // If this path cut another one back, blink the cut path so it's clear what happened (no scolding)
        for j in puzzle.pairs.indices where j != i && puzzle.paths[j].count < before[j] {
            for l in [inkLines[j], colorLines[j], shineLines[j]] {
                l.run(.sequence([.fadeAlpha(to: 0.3, duration: 0.08), .fadeAlpha(to: 1, duration: 0.2)]))
            }
        }
        refreshPaths()
        for pair in puzzle.claimNewlyConnected() {
            celebrate(pair)
            if let end = puzzle.paths[pair].last { onConnected?(pair, center(end)) }
        }
    }

    /// Charge one stroke, regardless of length. A tap, a miss or a finger
    /// that never left the light is free. Lifting keeps the trail in place.
    @discardableResult
    func touchUp() -> Bool {
        drawing = nil
        defer { drewStep = false }
        return drewStep
    }

    /// Both lights of a finished pair hop and flare
    private func celebrate(_ i: Int) {
        for k in 0..<2 {
            gems[i][k].run(.sequence([.scale(to: 1.35, duration: 0.1), .scale(to: 1, duration: 0.2)]))
            glows[i][k].run(.sequence([.scale(to: 1.8, duration: 0.15), .scale(to: 1, duration: 0.4)]))
        }
    }

    // MARK: - Hint

    /// Call every frame. After a few quiet seconds, the next pair's lights hop and a dotted trail shows a way.
    func tick(_ dt: TimeInterval) {
        idle += dt
        guard hintPair == nil, idle > hintDelay, drawing == nil, let h = puzzle.hint() else { return }
        hintPair = h.pair
        let hop = SKAction.sequence([.scale(to: 1.2, duration: 0.15), .scale(to: 1, duration: 0.15)])
        for node in gems[h.pair] { node.run(.repeatForever(hop), withKey: "hint") }
        let trail = CGMutablePath()
        for (k, cell) in h.route.enumerated() { k == 0 ? trail.move(to: center(cell)) : trail.addLine(to: center(cell)) }
        let dots = SKShapeNode(path: trail.copy(dashingWithPhase: 0, lengths: [cs * 0.01, cs * 0.3]))
        dots.strokeColor = .white
        dots.lineWidth = cs * 0.14
        dots.lineCap = .round
        dots.alpha = 0.8
        dots.run(.repeatForever(.sequence([.fadeAlpha(to: 0.3, duration: 0.5), .fadeAlpha(to: 0.9, duration: 0.5)])))
        hintLayer.addChild(dots)
    }

    func clearHint() {
        guard let i = hintPair else { return }
        for node in gems[i] { node.removeAction(forKey: "hint"); node.setScale(1) }
        hintLayer.removeAllChildren()
        hintPair = nil
    }
}
