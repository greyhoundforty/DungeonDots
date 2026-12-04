//  Monster.swift
//  The monsters: who they are (MonsterSpec), how they're drawn (MonsterArt),
//  and the animated puppet that lives in the scene (MonsterNode).
//
//  Anime cel style = big glossy eyes with flat colour bands and two white highlights,
//  a heavy upper lash line, hatched blush on the cheeks, a "ω" cat mouth, a single
//  springy hair strand (an "ahoge"), a hard two-tone shadow and a thin rim light.

import UIKit
import SpriteKit

// MARK: - Who's who

struct MonsterSpec {
    enum Shape { case blob, rock, ghost }

    var name: String
    var shape: Shape = .blob
    var eyes = 2
    var wings = false
    var horns = false
    var fangs = false
    var slit = false            // dragon-style slit pupils
    var tone: Tone
    var iris: UIColor
    var boss = false
    var weak = 0                // boss only: the treasure type that does 3x damage

    static let all: [MonsterSpec] = [
        MonsterSpec(name: "Gloop", tone: Tone(0x7fe07a, 0x3f9e4f, 0xe3ffd0), iris: UIColor(hex: 0x1f8a9e)),
        MonsterSpec(name: "Batty", wings: true, fangs: true, tone: Tone(0x9b7ff0, 0x5d43b5, 0xe6dcff), iris: UIColor(hex: 0xe0457b)),
        MonsterSpec(name: "Rocky", shape: .rock, tone: Tone(0xb3a79c, 0x766a61, 0xefe7df), iris: UIColor(hex: 0xf08a20)),
        MonsterSpec(name: "Boo", shape: .ghost, tone: Tone(0xeef3ff, 0xaeb9df, 0xffffff), iris: UIColor(hex: 0x6c5ce7)),
        MonsterSpec(name: "Cyclops", eyes: 1, horns: true, tone: Tone(0xff9cc4, 0xcf5a8c, 0xffe0ee), iris: UIColor(hex: 0x2f8cff)),
        MonsterSpec(name: "Dragon Pup", wings: true, horns: true, fangs: true, slit: true,
                    tone: Tone(0xff8a4c, 0xc74d1f, 0xffd9bd), iris: UIColor(hex: 0xf5b400)),
    ]

    /// Which monster lives in room `room`. Every `bossEvery`th room is a crowned "King" boss.
    /// Boss rooms don't use up a normal monster, so normal ones still come in order.
    static func forRoom(_ room: Int, bossEvery: Int) -> MonsterSpec {
        if room % bossEvery == 0 {
            var m = all[(room / bossEvery - 1) % all.count]
            m.name = "King " + m.name
            m.boss = true
            return m
        }
        let normalRooms = room - room / bossEvery
        return all[(normalRooms - 1) % all.count]
    }
}

// MARK: - Drawing

/// Monster parts are drawn at size S (S = "one monster radius") and the whole
/// puppet is scaled to fit the screen. Coordinates here are y-down, in units of S.
enum MonsterArt {
    static let S: CGFloat = 100

    /// Where each eye sits: (x, y, eye radius, side). side is -1 for the left eye, +1 for the right.
    static func eyeSpots(_ m: MonsterSpec) -> [(x: CGFloat, y: CGFloat, e: CGFloat, side: CGFloat)] {
        m.eyes == 1 ? [(0, -0.2 * S, 0.36 * S, 1)]
                    : [(-0.34 * S, -0.16 * S, 0.25 * S, -1), (0.34 * S, -0.16 * S, 0.25 * S, 1)]
    }

    static func bodyPath(_ shape: MonsterSpec.Shape) -> CGPath {
        switch shape {
        case .rock:
            return Art.roundRect(-0.9 * S, -0.78 * S, 1.8 * S, 1.55 * S, 0.38 * S)
        case .ghost:
            return Art.shape(S) { p in
                p.move(-0.82, 0.75); p.line(-0.82, -0.05)
                p.arc(0, -0.05, 0.82, .pi, 2 * .pi)          // dome over the top
                p.line(0.82, 0.75)
                for i in 0..<4 {                              // wavy ghost hem
                    let x1 = 0.82 - (CGFloat(i) + 0.5) * 0.41, x2 = 0.82 - (CGFloat(i) + 1) * 0.41
                    p.quad(x1, 0.98, x2, 0.75)
                }
                p.close()
            }
        case .blob:
            return Art.shape(S) { p in
                p.move(-0.95, 0.7)
                p.curve(-1, -0.45, -0.45, -0.9, 0, -0.9)
                p.curve(0.45, -0.9, 1, -0.45, 0.95, 0.7)
                p.quad(0, 0.9, -0.95, 0.7)
                p.close()
            }
        }
    }

    static let frame = CGSize(width: S * 3, height: S * 3)   // body + face overlays share this frame

    /// Body: horns behind, body with a big hard shadow + rim light, blush, rock cracks
    static func body(_ m: MonsterSpec) -> SKTexture {
        Art.centered(frame) { g in
            if m.horns {
                for sd: CGFloat in [-1, 1] {
                    let horn = Art.shape(S) { p in
                        p.move(sd * 0.22, -0.78); p.quad(sd * 0.5, -1.0, sd * 0.66, -1.25)
                        p.quad(sd * 0.72, -0.9, sd * 0.6, -0.62); p.close()
                    }
                    Art.cel(g, horn, Palette.horn, r: S * 0.4)
                }
            }
            Art.cel(g, bodyPath(m.shape), m.tone, r: S, highlight: CGPoint(x: -0.42, y: -0.48),
                    shadow: 0.24, rim: true, line: 0.11)
            if m.shape == .rock {
                let crack = Art.shape(S) { p in p.move(0.45, -0.78); p.line(0.35, -0.5); p.line(0.5, -0.35) }
                g.addPath(crack); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(S * 0.05)
                g.setLineCap(.round); g.strokePath()
            }
            // anime blush: soft pink oval + three little hatch strokes
            for sd: CGFloat in [-1, 1] {
                let cx = sd * S * 0.58, cy = S * 0.14
                g.setFillColor(UIColor(hex: 0xff7aa2, alpha: 0.55).cgColor)
                g.fillEllipse(in: CGRect(x: cx - S * 0.17, y: cy - S * 0.09, width: S * 0.34, height: S * 0.18))
                g.setStrokeColor(UIColor(hex: 0xd63c64, alpha: 0.8).cgColor)
                g.setLineWidth(S * 0.025); g.setLineCap(.round)
                for i: CGFloat in [-1, 0, 1] {
                    g.move(to: CGPoint(x: cx + i * S * 0.07 - S * 0.03, y: cy + S * 0.04))
                    g.addLine(to: CGPoint(x: cx + i * S * 0.07 + S * 0.03, y: cy - S * 0.04))
                }
                g.strokePath()
            }
        }
    }

    // MARK: Eyes (four layers so the iris can move and the eye can blink)

    /// The white of the eye, with a soft lid shadow at the top. Also used as the iris mask.
    static func eyeWhite(_ e: CGFloat) -> SKTexture {
        Art.centered(CGSize(width: e * 2.4, height: e * 2.4)) { g in
            let white = Art.ellipse(0, 0, e * 0.78, e)
            g.addPath(white); g.setFillColor(UIColor.white.cgColor); g.fillPath()
            g.saveGState(); g.addPath(white); g.clip()
            g.setFillColor(UIColor(red: 0.47, green: 0.43, blue: 0.67, alpha: 0.28).cgColor)
            g.fillEllipse(in: CGRect(x: -e, y: -e * 1.4, width: e * 2, height: e * 0.9))
            g.restoreGState()
        }
    }

    /// Iris: flat colour with a dark upper band, light lower crescent, pupil, two white highlights
    static func iris(_ e: CGFloat, _ m: MonsterSpec) -> SKTexture {
        Art.centered(CGSize(width: e * 2, height: e * 2)) { g in
            let iris = Art.ellipse(0, 0, e * 0.6, e * 0.8)
            g.addPath(iris); g.setFillColor(m.iris.cgColor); g.fillPath()
            g.saveGState(); g.addPath(iris); g.clip()
            g.setFillColor(m.iris.scaled(0.55).cgColor)                 // dark upper band
            g.fill(CGRect(x: -e, y: -e, width: e * 2, height: e * 0.85))
            g.setFillColor(m.iris.tinted(0.45).cgColor)                 // light lower crescent
            g.fillEllipse(in: CGRect(x: -e * 0.42, y: e * 0.36, width: e * 0.84, height: e * 0.52))
            g.restoreGState()
            g.setFillColor(Palette.ink.cgColor)                          // pupil
            if m.slit { g.fillEllipse(in: CGRect(x: -e * 0.1, y: -e * 0.48, width: e * 0.2, height: e * 0.96)) }
            else { g.fillEllipse(in: CGRect(x: -e * 0.27, y: -e * 0.36, width: e * 0.54, height: e * 0.76)) }
            g.addPath(iris); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(e * 0.07); g.strokePath()
            g.setFillColor(UIColor.white.cgColor)
            g.saveGState()                                               // big tilted highlight
            g.translateBy(x: -e * 0.22, y: -e * 0.3); g.rotate(by: -0.3)
            g.fillEllipse(in: CGRect(x: -e * 0.2, y: -e * 0.26, width: e * 0.4, height: e * 0.52))
            g.restoreGState()
            g.fillEllipse(in: CGRect(x: e * 0.15, y: e * 0.27, width: e * 0.18, height: e * 0.18))   // small highlight
        }
    }

    /// Outline + the heavy upper lash + a little flick at the outer corner.
    /// Drawn for a RIGHT eye; the left eye uses it mirrored.
    static func eyeLine(_ e: CGFloat, bothFlicks: Bool) -> SKTexture {
        Art.centered(CGSize(width: e * 2.6, height: e * 2.6)) { g in
            g.addPath(Art.ellipse(0, 0, e * 0.78, e))
            g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(e * 0.08); g.strokePath()
            // the lash is the top part of a slightly bigger ellipse, traced point by point
            let lash = CGMutablePath()
            for i in 0...24 {
                let a = CGFloat.pi * (1.08 + 0.84 * CGFloat(i) / 24)
                let q = CGPoint(x: cos(a) * e * 0.8, y: sin(a) * e * 1.02)
                i == 0 ? lash.move(to: q) : lash.addLine(to: q)
            }
            g.addPath(lash); g.setLineWidth(e * 0.26); g.setLineCap(.round); g.setLineJoin(.round); g.strokePath()
            g.setFillColor(Palette.ink.cgColor)
            for sd: CGFloat in bothFlicks ? [-1, 1] : [1] {
                let ox = sd * e * 0.74, oy = -e * 0.42
                g.move(to: CGPoint(x: ox, y: oy))
                g.addLine(to: CGPoint(x: ox + sd * e * 0.38, y: oy - e * 0.22))
                g.addLine(to: CGPoint(x: ox + sd * e * 0.05, y: oy - e * 0.32))
                g.closePath(); g.fillPath()
            }
        }
    }

    // MARK: Faces (full-frame overlays, so they all sit at position .zero)

    /// Normal face: "ω" cat mouth, a fang if they have one, grumpy eyebrows for bosses
    static func face(_ m: MonsterSpec) -> SKTexture {
        Art.centered(frame) { g in
            g.setStrokeColor(Palette.ink.cgColor); g.setLineCap(.round); g.setLineJoin(.round)
            g.setLineWidth(S * 0.05)
            g.addArc(center: CGPoint(x: -0.065 * S, y: 0.2 * S), radius: 0.065 * S, startAngle: 0, endAngle: .pi, clockwise: false)
            g.move(to: CGPoint(x: 0.13 * S, y: 0.2 * S))
            g.addArc(center: CGPoint(x: 0.065 * S, y: 0.2 * S), radius: 0.065 * S, startAngle: 0, endAngle: .pi, clockwise: false)
            g.strokePath()
            if m.fangs {
                let fang = Art.poly(S, [(0.05, 0.255), (0.09, 0.36), (0.12, 0.25)])
                g.addPath(fang); g.setFillColor(UIColor.white.cgColor); g.fillPath()
                g.addPath(fang); g.setLineWidth(S * 0.03); g.strokePath()
            }
            if m.boss {
                g.setLineWidth(S * 0.08)
                for spot in eyeSpots(m) {
                    let (ex, ey, e, sd) = spot
                    if m.eyes == 1 {
                        g.move(to: CGPoint(x: ex - e, y: ey - e * 1.35)); g.addLine(to: CGPoint(x: ex, y: ey - e * 1.05))
                        g.addLine(to: CGPoint(x: ex + e, y: ey - e * 1.35))
                    } else {   // outer end high, inner end low = cross!
                        g.move(to: CGPoint(x: ex + sd * e * 0.9, y: ey - e * 1.45))
                        g.addLine(to: CGPoint(x: ex - sd * e * 0.7, y: ey - e * 1.1))
                    }
                }
                g.strokePath()
            }
        }
    }

    /// Losing face (below half health): wobbly mouth + worried eyebrows (inner ends up)
    static func worriedFace(_ m: MonsterSpec) -> SKTexture {
        Art.centered(frame) { g in
            g.setStrokeColor(Palette.ink.cgColor); g.setLineCap(.round); g.setLineJoin(.round)
            g.setLineWidth(S * 0.05)
            let wobble = Art.shape(S) { p in
                p.move(-0.15, 0.25)
                p.quad(-0.1, 0.18, -0.05, 0.25); p.quad(0, 0.32, 0.05, 0.25); p.quad(0.1, 0.18, 0.15, 0.25)
            }
            g.addPath(wobble); g.strokePath()
            g.setLineWidth(S * 0.07)
            for spot in eyeSpots(m) {
                let (ex, ey, e, sd) = spot
                if m.eyes == 1 {   // one big "^" brow
                    g.move(to: CGPoint(x: ex - e, y: ey - e * 1.2)); g.addLine(to: CGPoint(x: ex, y: ey - e * 1.45))
                    g.addLine(to: CGPoint(x: ex + e, y: ey - e * 1.2))
                } else {           // outer end low, inner end high = worried
                    g.move(to: CGPoint(x: ex + sd * e * 0.9, y: ey - e * 1.15))
                    g.addLine(to: CGPoint(x: ex - sd * e * 0.6, y: ey - e * 1.45))
                }
            }
            g.strokePath()
        }
    }

    /// Cartoon "X" of two crossed sticking plasters — the universal sign for "ouch"
    static let bandage: SKTexture = Art.centered(CGSize(width: S * 0.75, height: S * 0.75)) { g in
        let tan = Tone(0xf2c59a, 0xc9915f, 0xffe6cc)
        for angle: CGFloat in [0.6, -0.6] {
            g.saveGState()
            g.rotate(by: angle)
            Art.cel(g, Art.roundRect(-0.3 * S, -0.08 * S, 0.6 * S, 0.16 * S, 0.08 * S), tan, r: S * 0.3)
            g.setFillColor(UIColor(hex: 0xfbe6cf).cgColor)           // the soft pad in the middle
            g.fill(CGRect(x: -0.07 * S, y: -0.055 * S, width: 0.14 * S, height: 0.11 * S))
            g.setFillColor(UIColor(hex: 0xc9915f).cgColor)           // little air holes
            for x: CGFloat in [-0.2, -0.14, 0.14, 0.2] {
                g.fillEllipse(in: CGRect(x: x * S - 1.5, y: -1.5, width: 3, height: 3))
            }
            g.restoreGState()
        }
    }

    /// Bonked face: squeezed "> <" eyes and a wailing open mouth
    static func hitFace(_ m: MonsterSpec) -> SKTexture {
        Art.centered(frame) { g in
            g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(S * 0.08)
            g.setLineCap(.round); g.setLineJoin(.round)
            // d = +1 draws ">", d = -1 draws "<"
            func chevron(_ x: CGFloat, _ y: CGFloat, _ e: CGFloat, _ d: CGFloat) {
                g.move(to: CGPoint(x: x - d * e * 0.5, y: y - e * 0.45))
                g.addLine(to: CGPoint(x: x + d * e * 0.3, y: y))
                g.addLine(to: CGPoint(x: x - d * e * 0.5, y: y + e * 0.45))
            }
            for spot in eyeSpots(m) {
                if m.eyes == 1 {
                    chevron(spot.x - spot.e * 0.45, spot.y, spot.e * 0.8, 1)
                    chevron(spot.x + spot.e * 0.45, spot.y, spot.e * 0.8, -1)
                } else {
                    chevron(spot.x, spot.y, spot.e, -spot.side)   // left eye ">", right eye "<"
                }
            }
            g.strokePath()
            let mouth = Art.shape(S) { p in
                p.move(-0.16, 0.18); p.line(0.16, 0.18)
                p.quad(0.12, 0.44, 0, 0.44); p.quad(-0.12, 0.44, -0.16, 0.18); p.close()
            }
            g.addPath(mouth); g.setFillColor(UIColor(hex: 0x6a1a35).cgColor); g.fillPath()
            g.addPath(mouth); g.setLineWidth(S * 0.06); g.strokePath()
            g.setFillColor(UIColor(hex: 0xff7c9c).cgColor)
            g.fillEllipse(in: CGRect(x: -0.08 * S, y: 0.33 * S, width: 0.16 * S, height: 0.1 * S))
        }
    }

    /// Anime sweat drop
    static let sweat: SKTexture = Art.centered(CGSize(width: S * 0.5, height: S * 0.6)) { g in
        let drop = Art.shape(S) { p in
            p.move(0, -0.2); p.quad(0.2, 0.12, 0.06, 0.18); p.quad(-0.1, 0.16, 0, -0.2); p.close()
        }
        Art.cel(g, drop, Palette.sweat, r: S * 0.25, highlight: CGPoint(x: -0.1, y: -0.2))
    }

    static let shadow: SKTexture = Art.centered(CGSize(width: S * 1.8, height: S * 0.4)) { g in
        g.setFillColor(UIColor(white: 0, alpha: 0.35).cgColor)
        g.fillEllipse(in: CGRect(x: -0.8 * S, y: -0.14 * S, width: 1.6 * S, height: 0.28 * S))
    }

    // MARK: Wings & hair (separate so they can flap and sway)

    /// RIGHT bat wing. The root (where it joins the body) is the anchor point.
    static func wing(_ m: MonsterSpec) -> SKTexture {
        Art.texture(CGSize(width: S * 1.1, height: S * 1.05)) { g in
            g.translateBy(x: S * 0.08, y: S * 0.65)
            let darkTone = Tone(base: m.tone.dark, dark: m.tone.dark.scaled(0.7), light: m.tone.base)
            Art.cel(g, Art.poly(S, [(0, -0.2), (0.85, -0.55), (0.75, -0.05), (0.9, 0.2), (0.45, 0.1), (0, 0.3)]),
                    darkTone, r: S * 0.6)
        }
    }
    static let wingAnchor = CGPoint(x: 0.08 / 1.1, y: 1 - 0.65 / 1.05)

    /// The ahoge: one springy strand of "hair" on top. The root is the anchor.
    static func ahoge(_ m: MonsterSpec) -> SKTexture {
        Art.texture(CGSize(width: S * 0.7, height: S * 0.7)) { g in
            g.translateBy(x: S * 0.24, y: S * 0.62 + S * 0.86)     // root sits at design point (0.01, -0.86)
            let strand = Art.shape(S) { p in
                p.move(-0.07, -0.86)
                p.curve(-0.14, -1.22, 0.36, -1.38, 0.34, -1.1)
                p.curve(0.3, -0.98, 0.12, -1.08, 0.09, -0.86)
                p.close()
            }
            Art.cel(g, strand, m.tone, r: S * 0.35)
        }
    }
    static let ahogeAnchor = CGPoint(x: 0.25 / 0.7, y: 1 - 0.62 / 0.7)
}

// MARK: - The puppet

final class MonsterNode: SKNode {
    static let S = MonsterArt.S
    let spec: MonsterSpec

    private let sizer = SKNode()            // shrinks as the monster loses health
    private let rig = SKNode()              // everything that bobs and squashes (not the floor shadow)
    private let hurtLayer = SKNode()        // bandages, tears and dizzy stars get added here
    private var hurtStage = 0               // 0 = fresh ... 3 = nearly beaten
    private let worried: SKTexture
    private var eyeHolders: [(holder: SKNode, iris: SKSpriteNode, e: CGFloat)] = []
    private let eyeGroup = SKNode()
    private let face: SKSpriteNode
    private let hitFace: SKSpriteNode
    private let sweat = SKSpriteNode(texture: MonsterArt.sweat)

    init(spec: MonsterSpec) {
        self.spec = spec
        face = SKSpriteNode(texture: MonsterArt.face(spec))
        hitFace = SKSpriteNode(texture: MonsterArt.hitFace(spec))
        worried = MonsterArt.worriedFace(spec)
        super.init()
        let S = Self.S

        let shadow = SKSpriteNode(texture: MonsterArt.shadow)
        shadow.position = CGPoint(x: 0, y: -0.9 * S)
        addChild(sizer)
        sizer.addChild(shadow)
        sizer.addChild(rig)

        // Wings flap behind the body. The left one is the right one mirrored (xScale = -1),
        // so it rotates the opposite way: multiply the angle by `side`.
        if spec.wings {
            let wingTex = MonsterArt.wing(spec)
            for side: CGFloat in [-1, 1] {
                let w = SKSpriteNode(texture: wingTex)
                w.anchorPoint = MonsterArt.wingAnchor
                w.position = CGPoint(x: side * 0.6 * S, y: 0.15 * S)
                w.xScale = side
                let up = SKAction.rotate(toAngle: side * 0.28, duration: 0.12)
                let down = SKAction.rotate(toAngle: -side * 0.15, duration: 0.12)
                up.timingMode = .easeInEaseOut; down.timingMode = .easeInEaseOut
                w.run(.repeatForever(.sequence([up, down])))
                rig.addChild(w)
            }
        }
        // Bosses wear a crown instead of the hair strand
        if !spec.boss {
            let hair = SKSpriteNode(texture: MonsterArt.ahoge(spec))
            hair.anchorPoint = MonsterArt.ahogeAnchor
            hair.position = CGPoint(x: 0.01 * S, y: 0.86 * S)
            let a = SKAction.rotate(toAngle: 0.14, duration: 0.8), b = SKAction.rotate(toAngle: -0.1, duration: 0.8)
            a.timingMode = .easeInEaseOut; b.timingMode = .easeInEaseOut
            hair.run(.repeatForever(.sequence([a, b])))
            rig.addChild(hair)
        }

        rig.addChild(SKSpriteNode(texture: MonsterArt.body(spec)))
        rig.addChild(hurtLayer)                 // on the body, under the eyes

        if spec.boss {
            let crown = SKSpriteNode(texture: Art.crown)
            crown.position = CGPoint(x: 0, y: (spec.shape == .rock ? 0.86 : 0.94) * S)
            crown.zRotation = 0.12
            rig.addChild(crown)
        }

        // Eyes: white, then the iris inside a crop node (so it can't poke out), then the lash on top
        for spot in MonsterArt.eyeSpots(spec) {
            let holder = SKNode()
            holder.position = CGPoint(x: spot.x, y: -spot.y)   // design is y-down, SpriteKit is y-up
            let whiteTex = MonsterArt.eyeWhite(spot.e)
            holder.addChild(SKSpriteNode(texture: whiteTex))
            let crop = SKCropNode()
            crop.maskNode = SKSpriteNode(texture: whiteTex)
            let iris = SKSpriteNode(texture: MonsterArt.iris(spot.e, spec))
            crop.addChild(iris)
            holder.addChild(crop)
            let lash = SKSpriteNode(texture: MonsterArt.eyeLine(spot.e, bothFlicks: spec.eyes == 1))
            if spot.side < 0 { lash.xScale = -1 }
            holder.addChild(lash)
            eyeGroup.addChild(holder)
            eyeHolders.append((holder, iris, spot.e))
        }
        rig.addChild(eyeGroup)
        rig.addChild(face)
        hitFace.isHidden = true
        rig.addChild(hitFace)
        sweat.alpha = 0
        rig.addChild(sweat)

        // idle: gentle bob, and a blink every few seconds
        let bobUp = SKAction.moveBy(x: 0, y: 5, duration: 1.4), bobDown = SKAction.moveBy(x: 0, y: -5, duration: 1.4)
        bobUp.timingMode = .easeInEaseOut; bobDown.timingMode = .easeInEaseOut
        rig.run(.repeatForever(.sequence([bobUp, bobDown])))
        run(.repeatForever(.sequence([.wait(forDuration: 3.5, withRange: 3), .run { [weak self] in self?.blink() }])))
        look(atLocal: CGPoint(x: 0, y: -400))
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private func blink() {
        for eye in eyeHolders {
            eye.holder.run(.sequence([.scaleY(to: 0.1, duration: 0.06), .scaleY(to: 1, duration: 0.08)]))
        }
    }

    /// Pupils follow a point (in scene coordinates) — the monster watches your finger
    func look(at scenePoint: CGPoint) {
        guard let scene else { return }
        look(atLocal: convert(scenePoint, from: scene))
    }
    private func look(atLocal p: CGPoint) {
        for eye in eyeHolders {
            let dx = p.x - eye.holder.position.x, dy = p.y - eye.holder.position.y
            let d = max(1, hypot(dx, dy))
            // the iris rests a little low in the eye (that's the cute anime look)
            eye.iris.position = CGPoint(x: dx / d * eye.e * 0.2, y: dy / d * eye.e * 0.15 - eye.e * 0.14)
        }
    }

    /// Bonked! Squash, squeeze the eyes shut, wail, sweat drop.
    func hit() {
        eyeGroup.isHidden = true; face.isHidden = true; hitFace.isHidden = false
        rig.run(.sequence([.scaleX(to: 1.22, y: 0.8, duration: 0.05), .scale(to: 1, duration: 0.18)]), withKey: "squash")
        run(.sequence([.wait(forDuration: 0.22), .run { [weak self] in
            self?.eyeGroup.isHidden = false; self?.face.isHidden = false; self?.hitFace.isHidden = true
        }]), withKey: "unhit")
        sweat.removeAllActions()
        sweat.position = CGPoint(x: 0.76 * Self.S, y: 0.48 * Self.S)
        sweat.alpha = 1
        sweat.run(.group([.moveBy(x: 0, y: -16, duration: 0.45), .fadeOut(withDuration: 0.45)]))
    }

    // MARK: Showing damage

    /// f = health left, 1 (full) ... 0 (beaten). The monster shrinks a little as it weakens
    /// and gets more battered at each quarter, so a kid can SEE how close the win is:
    ///   ¾ health  → a plaster on the head
    ///   ½ health  → a second plaster + worried face
    ///   ¼ health  → dizzy stars circling + tears
    func setHealth(_ f: CGFloat) {
        let k = 0.78 + 0.22 * max(0, f)                  // down to 78% size
        sizer.run(.scale(to: k, duration: 0.2), withKey: "size")
        let stage = f <= 0.25 ? 3 : (f <= 0.5 ? 2 : (f <= 0.75 ? 1 : 0))
        while hurtStage < stage {
            hurtStage += 1
            addHurt(hurtStage)
        }
    }

    private func addHurt(_ stage: Int) {
        let S = Self.S
        switch stage {
        case 1:
            plaster(at: CGPoint(x: 0.5 * S, y: 0.68 * S), angle: -0.3)
        case 2:
            plaster(at: CGPoint(x: -0.62 * S, y: -0.42 * S), angle: 0.4)
            face.texture = worried
        default:
            // three gold stars orbiting above the head (an ellipse, so it looks 3D)
            for i in 0..<3 {
                let star = SKSpriteNode(texture: Art.starTexture)
                star.color = Palette.gold.base
                star.colorBlendFactor = 1
                star.size = CGSize(width: 0.3 * S, height: 0.3 * S)
                let offset = CGFloat(i) / 3 * 2 * .pi
                let spin = SKAction.customAction(withDuration: 1.6) { node, t in
                    let a = t / 1.6 * 2 * .pi + offset
                    node.position = CGPoint(x: cos(a) * 0.6 * S, y: 1.1 * S + sin(a) * 0.16 * S)
                    node.zRotation = a
                }
                star.run(.repeatForever(spin))
                hurtLayer.addChild(star)
            }
            // a tear dripping from under each eye
            for spot in MonsterArt.eyeSpots(spec) {
                let tear = SKSpriteNode(texture: MonsterArt.sweat)
                tear.setScale(0.55)
                let start = CGPoint(x: spot.x + spot.side * spot.e * 0.3, y: -(spot.y + spot.e * 0.95))
                tear.position = start
                tear.run(.repeatForever(.sequence([
                    .run { [weak tear] in tear?.position = start; tear?.alpha = 1 },
                    .group([.moveBy(x: 0, y: -0.3 * S, duration: 0.8), .fadeOut(withDuration: 0.8)]),
                    .wait(forDuration: 0.25),
                ])))
                hurtLayer.addChild(tear)
            }
        }
    }

    /// Stick on a cross-plaster with a little "pop"
    private func plaster(at p: CGPoint, angle: CGFloat) {
        let b = SKSpriteNode(texture: MonsterArt.bandage)
        b.position = p
        b.zRotation = angle
        b.setScale(0.1)
        hurtLayer.addChild(b)
        let pop = SKAction.scale(to: 1, duration: 0.25)
        pop.timingMode = .easeOut
        b.run(pop)
    }

    /// Beaten: puff up and vanish
    func poof() {
        removeAllActions()
        run(.sequence([.group([.scale(by: 1.35, duration: 0.18), .fadeOut(withDuration: 0.18)]), .removeFromParent()]))
    }
}
