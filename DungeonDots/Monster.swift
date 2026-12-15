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
    enum Shape { case blob, slime, rock, ghost }

    var name: String
    var shape: Shape = .blob
    var eyes = 2
    var wings = false
    var horns = false
    var fangs = false
    var slit = false            // dragon-style slit pupils
    /// Extra "what is it made of" detail drawn on top of the cel shading (see MonsterArt).
    enum Material { case flat, jelly, stone, spirit, fur, plush, scales }
    var material = Material.flat
    var tone: Tone
    var iris: UIColor
    var boss = false
    var weak = 0                // boss only: the treasure type that does 3x damage
    /// What a classic (dot-board) boss does every few moves to get in the way. Never punishing.
    enum Attack { case stomp, goo, swap, ghost }
    var attack = Attack.stomp
    /// How this boss splits its turns between its own trick, a scramble and a heal (see `BossTricks`). Only the four classic
    /// bosses have their own; it is the "personality" of the fight.
    var odds = BossOdds.standard
    /// Flair worn in later rooms (see `MonsterGear`). Empty for the roster itself; `forRoom` fills it in.
    var gear: [GearPiece] = []
    /// Which colour set the gear wears (see `MonsterGear.variant`); 0 = the original steel.
    var gearVariant = 0

    static let all: [MonsterSpec] = [
        MonsterSpec(name: "Gloop", shape: .slime, material: .jelly, tone: Tone(0x7fe07a, 0x3f9e4f, 0xe3ffd0), iris: UIColor(hex: 0x1f8a9e),
                    attack: .goo, odds: BossOdds(signature: 6, scramble: 2, heal: 2)),            // patient: mostly goo
        MonsterSpec(name: "Batty", wings: true, fangs: true, material: .fur, tone: Tone(0x9b7ff0, 0x5d43b5, 0xe6dcff), iris: UIColor(hex: 0xe0457b),
                    attack: .swap, odds: BossOdds(signature: 4, scramble: 4, heal: 2)),           // fluttery: shuffles the most (as often as its swap)
        MonsterSpec(name: "Rocky", shape: .rock, material: .stone, tone: Tone(0xb3a79c, 0x766a61, 0xefe7df), iris: UIColor(hex: 0xf08a20),
                    odds: BossOdds(signature: 7, scramble: 1, heal: 2)),                          // stubborn: almost always rubble
        MonsterSpec(name: "Boo", shape: .ghost, material: .spirit, tone: Tone(0xeef3ff, 0xaeb9df, 0xffffff), iris: UIColor(hex: 0x6c5ce7),
                    attack: .ghost, odds: BossOdds(signature: 4, scramble: 3, heal: 3)),          // tricksy: hides, shuffles, recovers
        MonsterSpec(name: "Cyclops", eyes: 1, horns: true, material: .plush, tone: Tone(0xff9cc4, 0xcf5a8c, 0xffe0ee), iris: UIColor(hex: 0x2f8cff)),
        MonsterSpec(name: "Dragon Pup", wings: true, horns: true, fangs: true, slit: true, material: .scales,
                    tone: Tone(0xff8a4c, 0xc74d1f, 0xffd9bd), iris: UIColor(hex: 0xf5b400)),
    ]

    /// Which monster lives in room `room`. Every `bossEvery`th room is a crowned "King" boss.
    /// Boss rooms don't use up a normal monster, so normal ones still come in order.
    /// Bosses alternate between two kinds (see `FlowPuzzle.isLightBoss`). The classic dot-board bosses each have
    /// their own gentle attack, so they are the monsters whose attack suits them: slime goo, bat swaps, rock
    /// rubble, ghost hiding. The light-puzzle bosses (which don't use the dot board) are the other two.
    static let classicBossOrder = [0, 1, 2, 3]      // Gloop, Batty, Rocky, Boo (indexes into `all`)
    static let lightBossOrder = [4, 5]              // Cyclops, Dragon Pup

    /// The `all` index of the boss in a boss room (the room must be a multiple of `bossEvery`).
    static func bossIndex(room: Int, bossEvery: Int) -> Int {
        let n = room / bossEvery                    // 1 = first boss, 2 = second...
        if FlowPuzzle.isLightBoss(room: room, bossEvery: bossEvery) {
            return lightBossOrder[(n / 2 - 1) % lightBossOrder.count]
        }
        return classicBossOrder[((n + 1) / 2 - 1) % classicBossOrder.count]
    }

    static func forRoom(_ room: Int, bossEvery: Int) -> MonsterSpec {
        if room % bossEvery == 0 {
            var m = all[bossIndex(room: room, bossEvery: bossEvery)]
            m.name = "King " + m.name
            m.boss = true
            m.gear = MonsterGear.pieces(forRoom: room, bossEvery: bossEvery, monsterCount: all.count, boss: true)
            m.gearVariant = MonsterGear.variant(forRoom: room, bossEvery: bossEvery, monsterCount: all.count)
            return m
        }
        let normalRooms = room - room / bossEvery
        var m = all[(normalRooms - 1) % all.count]
        m.gear = MonsterGear.pieces(forRoom: room, bossEvery: bossEvery, monsterCount: all.count, boss: false)
        m.gearVariant = MonsterGear.variant(forRoom: room, bossEvery: bossEvery, monsterCount: all.count)
        return m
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
            // A lumpy boulder: a loop of points, smoothed by curving through the midpoints between them.
            // (It passes close to (0.88, -0.5), where the moss tuft sits, and keeps the face area clear.)
            let pts: [(CGFloat, CGFloat)] = [(-0.9, 0.05), (-0.82, -0.5), (-0.45, -0.8), (0.05, -0.84), (0.55, -0.76),
                                             (0.9, -0.48), (0.95, 0.05), (0.88, 0.5), (0.5, 0.78), (-0.1, 0.8), (-0.62, 0.74), (-0.92, 0.45)]
            return Art.shape(S) { p in
                func mid(_ i: Int) -> (CGFloat, CGFloat) {
                    let a = pts[i % pts.count], b = pts[(i + 1) % pts.count]
                    return ((a.0 + b.0) / 2, (a.1 + b.1) / 2)
                }
                let m0 = mid(pts.count - 1)
                p.move(m0.0, m0.1)
                for i in 0..<pts.count {
                    let c = pts[i], m = mid(i)
                    p.quad(c.0, c.1, m.0, m.1)
                }
                p.close()
            }
        case .ghost:
            // Bell-shaped: a round dome, sides that flare a little towards a wavy hem
            return Art.shape(S) { p in
                p.move(-0.92, 0.78)
                p.curve(-0.86, 0.45, -0.82, 0.2, -0.82, -0.05)
                p.arc(0, -0.05, 0.82, .pi, 2 * .pi)          // dome over the top
                p.curve(0.82, 0.2, 0.86, 0.45, 0.92, 0.78)
                for i in 0..<4 {                              // wavy ghost hem
                    let x1 = 0.92 - (CGFloat(i) + 0.5) * 0.46, x2 = 0.92 - (CGFloat(i) + 1) * 0.46
                    p.quad(x1, 1.0, x2, 0.78)
                }
                p.close()
            }
        case .slime:
            // Gloop: the usual dome, but the jelly pools into a wide skirt with five scalloped drips
            return Art.shape(S) { p in
                p.move(-0.95, 0.62)
                p.curve(-1, -0.45, -0.45, -0.9, 0, -0.9)
                p.curve(0.45, -0.9, 1, -0.45, 0.95, 0.62)
                p.quad(1.08, 0.7, 1.12, 0.86)                 // flares out where it meets the floor
                for i in 0..<5 {                              // scalloped hem, right to left
                    let x1 = 1.12 - (CGFloat(i) + 0.5) * 0.448, x2 = 1.12 - (CGFloat(i) + 1) * 0.448
                    p.quad(x1, 1.06, x2, 0.86)
                }
                p.quad(-1.08, 0.7, -0.95, 0.62)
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

    /// Debug switch: launch with `DD_CLASSIC_ART=1` to draw the original flat monsters, so a
    /// redesign can be compared with the old art from one build (see `mise run sim`).
    static let classicArt = ProcessInfo.processInfo.environment["DD_CLASSIC_ART"] != nil

    // MARK: Jelly (Gloop) — translucent gel look
    //
    // The gel feel comes from a few extra *flat* shapes on top of the normal cel shading,
    // so it still matches the rest of the art: a darker "core" lump sitting low in the
    // body, a light meniscus line where the gel meets the floor, tiny trapped bubbles and
    // a drip hanging off the lower-left. All sizes are fractions of S, y-down.

    typealias Material = MonsterSpec.Material

    // MARK: Stone (Rocky) — chiselled rock with strata, moss and crystals
    //
    // Same idea as the jelly: a few flat shapes on top of the cel shading. A pale facet on
    // the top face, two rock-layer lines, a tuft of moss growing from the top-right corner,
    // and two crystals poking out behind the left shoulder.

    private static let mossTone = Tone(0x7bc255, 0x3f7d33, 0xc8f2a0)
    private static let crystalTone = Tone(0x7fd6ff, 0x3f8fc4, 0xe0f6ff)

    /// An ellipse at (x, y) in units of S, tilted by `angle` (radians): little arms, feet and nubs.
    static func tiltedBlob(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ angle: CGFloat) -> CGPath {
        var t = CGAffineTransform(translationX: x * S, y: y * S).rotated(by: angle)
        let e = CGPath(ellipseIn: CGRect(x: -rx * S, y: -ry * S, width: 2 * rx * S, height: 2 * ry * S), transform: nil)
        return e.copy(using: &t) ?? e
    }

    /// Rocky's stubby arms and feet (drawn before the body, so its outline hides where they join).
    static func stoneLimbs(_ g: CGContext, _ m: MonsterSpec) {
        for sd: CGFloat in [-1, 1] {
            Art.cel(g, tiltedBlob(sd * 0.98, 0.3, 0.2, 0.3, sd * 0.35), m.tone, r: S * 0.3, highlight: CGPoint(x: -0.1, y: -0.1),
                    shadow: 0.2, line: 0.3)                                              // arm
            Art.cel(g, tiltedBlob(sd * 0.42, 0.86, 0.3, 0.17, 0), m.tone, r: S * 0.3, highlight: CGPoint(x: -0.1, y: -0.1),
                    shadow: 0.2, line: 0.3)                                              // foot
        }
    }

    /// Boo's tiny arm nubs, held out a little from the sides.
    static func spiritArms(_ g: CGContext, _ m: MonsterSpec) {
        for sd: CGFloat in [-1, 1] {
            Art.cel(g, tiltedBlob(sd * 0.9, 0.28, 0.16, 0.27, sd * 0.5), m.tone, r: S * 0.3, highlight: CGPoint(x: -0.1, y: -0.1),
                    shadow: 0.2, line: 0.3)
        }
    }

    /// A cluster of crystals behind the left shoulder plus one growing sideways out of the
    /// lower right (drawn before the body, so its outline hides their roots). Wide bases and
    /// a bright tone keep them reading as crystals, not horns.
    static func stoneCrystals(_ g: CGContext) {
        let shards: [(pts: [(CGFloat, CGFloat)], r: CGFloat)] = [
            // Blunt, many-sided tips (five points, no sharp apex) so they read as cute gems, not horns.
            ([(-0.9, -0.25), (-0.99, -0.78), (-0.87, -0.95), (-0.7, -0.88), (-0.6, -0.55)], 0.34),   // tall, left
            ([(-0.68, -0.58), (-0.7, -0.95), (-0.56, -1.04), (-0.4, -0.96), (-0.3, -0.7)], 0.3),     // medium
            ([(0.8, 0.3), (1.06, 0.14), (1.13, 0.28), (1.02, 0.5), (0.92, 0.62)], 0.26),            // lower right
        ]
        for s in shards {
            Art.cel(g, Art.poly(S, s.pts), crystalTone, r: S * s.r, highlight: CGPoint(x: -0.05, y: 0),
                    shadow: 0.22, line: 0.2)
        }
    }

    /// Top facet, strata lines and a moss tuft.
    static func stoneDetails(_ g: CGContext, _ m: MonsterSpec) {
        g.saveGState()
        g.addPath(bodyPath(.rock)); g.clip()          // the boulder is lumpy now, so keep the marks inside it
        // pale facet on the top face, as if the stone were chiselled flat there
        g.addPath(Art.poly(S, [(-0.45, -0.7), (0.35, -0.73), (0.55, -0.58), (-0.1, -0.48)]))
        g.setFillColor(m.tone.light.withAlphaComponent(0.45).cgColor)
        g.fillPath()
        // two curved layer lines across the lower body
        g.setStrokeColor(m.tone.dark.withAlphaComponent(0.9).cgColor)
        g.setLineWidth(S * 0.04); g.setLineCap(.round)
        g.addPath(Art.shape(S) { p in p.move(-0.8, 0.32); p.quad(0, 0.4, 0.8, 0.3) })
        g.addPath(Art.shape(S) { p in p.move(-0.82, 0.54); p.quad(0, 0.62, 0.8, 0.52) })
        g.addPath(Art.shape(S) { p in p.move(0.1, 0.62); p.quad(0.4, 0.66, 0.78, 0.62) })   // short third layer
        g.strokePath()
        // little pits and chips in the surface
        g.setFillColor(m.tone.dark.withAlphaComponent(0.7).cgColor)
        for (x, y, r) in [(-0.55, 0.66, 0.045), (0.5, 0.46, 0.04), (0.64, -0.2, 0.035), (-0.7, 0.0, 0.03)] as [(CGFloat, CGFloat, CGFloat)] {
            g.fillEllipse(in: CGRect(x: (x - r) * S, y: (y - r) * S, width: 2 * r * S, height: 2 * r * S))
        }
        g.restoreGState()
        // moss tuft growing over the top-right corner (own outline, so it reads as a separate thing)
        let moss = Art.shape(S) { p in
            p.move(0.38, -0.72)
            p.curve(0.45, -0.95, 0.8, -0.9, 0.88, -0.55)
            p.quad(0.76, -0.5, 0.7, -0.58)
            p.quad(0.62, -0.45, 0.54, -0.6)
            p.quad(0.46, -0.52, 0.38, -0.72)
            p.close()
        }
        Art.cel(g, moss, mossTone, r: S * 0.3, highlight: CGPoint(x: -0.1, y: -0.2), shadow: 0.15, line: 0.18)
    }

    // MARK: Spirit (Boo) — a soft glowing ghost
    //
    // A pale glow in the middle of the body, two cloth-fold lines near the hem, a few
    // floating motes and wisps of mist under the wavy hem.

    /// The ghost is already near-white, so a white inner glow can't show. Instead a soft
    /// blue-white AURA sits behind the body (drawn before it): two see-through copies of the
    /// body shape, scaled up, so a glowing rim peeks out all around the outline.
    static func spiritAura(_ g: CGContext, _ m: MonsterSpec) {
        let glow = UIColor(hex: 0x9fd8ff)
        for (k, a) in [(1.2, 0.14), (1.1, 0.24)] as [(CGFloat, CGFloat)] {
            var grow = CGAffineTransform(scaleX: k, y: k)
            if let halo = bodyPath(.ghost).copy(using: &grow) {
                g.addPath(halo); g.setFillColor(glow.withAlphaComponent(a).cgColor); g.fillPath()
            }
        }
    }

    static func spiritDetails(_ g: CGContext, _ m: MonsterSpec) {
        g.saveGState()
        // inner glow: a cool see-through oval behind where the face goes
        g.setFillColor(UIColor(hex: 0xbfe6ff, alpha: 0.5).cgColor)
        g.fillEllipse(in: CGRect(x: -0.6 * S, y: -0.4 * S, width: 1.2 * S, height: 1.0 * S))
        // the glow is strongest low down: a cool oval at the hem, kept inside the body
        g.saveGState()
        g.addPath(bodyPath(.ghost)); g.clip()
        g.setFillColor(UIColor(hex: 0x9fd8ff, alpha: 0.4).cgColor)
        g.fillEllipse(in: CGRect(x: -0.75 * S, y: 0.5 * S, width: 1.5 * S, height: 0.5 * S))
        g.restoreGState()
        // cloth folds running down to the hem
        g.setStrokeColor(m.tone.dark.withAlphaComponent(0.85).cgColor)
        g.setLineWidth(S * 0.035); g.setLineCap(.round)
        g.addPath(Art.shape(S) { p in p.move(-0.52, 0.3); p.quad(-0.42, 0.55, -0.5, 0.78) })
        g.addPath(Art.shape(S) { p in p.move(0.08, 0.34); p.quad(0.18, 0.58, 0.1, 0.8) })
        g.addPath(Art.shape(S) { p in p.move(0.6, 0.28); p.quad(0.52, 0.5, 0.58, 0.7) })
        g.strokePath()
        // floating motes
        g.setFillColor(UIColor.white.withAlphaComponent(0.95).cgColor)
        for (x, y, r) in [(0.62, -0.5, 0.04), (-0.68, 0.12, 0.03), (0.58, 0.3, 0.045)] as [(CGFloat, CGFloat, CGFloat)] {
            g.fillEllipse(in: CGRect(x: (x - r) * S, y: (y - r) * S, width: 2 * r * S, height: 2 * r * S))
        }
        // mist wisps: short S-curls that trail DOWN from the hem like smoke (sideways arcs read as a frown)
        g.setStrokeColor(UIColor(hex: 0xcfeaff, alpha: 0.75).cgColor)
        g.setLineWidth(S * 0.035)
        for (x, len) in [(-0.55, 0.16), (0.0, 0.22), (0.5, 0.16)] as [(CGFloat, CGFloat)] {
            g.addPath(Art.shape(S) { p in
                p.move(x, 0.93)
                p.curve(x - 0.07, 0.93 + len * 0.4, x + 0.07, 0.93 + len * 0.7, x, 0.93 + len)
            })
        }
        g.strokePath()
        g.restoreGState()
    }

    // MARK: Fur (Batty) — fuzzy bat with round ears, a chest fringe and fur flicks

    /// Two big rounded ears behind the head (drawn before the body). Rounded tops keep them cuddly.
    static func furEars(_ g: CGContext, _ m: MonsterSpec) {
        for sd: CGFloat in [-1, 1] {
            let pts: [(CGFloat, CGFloat)] = [(-0.72, -0.5), (-0.86, -0.95), (-0.72, -1.12), (-0.5, -1.02), (-0.34, -0.78)]
            Art.cel(g, Art.poly(S, pts.map { (sd * -$0.0, $0.1) }), m.tone, r: S * 0.3, highlight: CGPoint(x: -0.1, y: 0), shadow: 0.2, line: 0.2)
        }
    }

    /// Light chest patch plus short dark fur flicks on the sides.
    static func furDetails(_ g: CGContext, _ m: MonsterSpec) {
        g.saveGState()
        // a soft round chest patch (a zig-zag fringe here read as a row of teeth, so keep it round)
        g.setFillColor(m.tone.light.withAlphaComponent(0.5).cgColor)
        g.fillEllipse(in: CGRect(x: -0.42 * S, y: 0.4 * S, width: 0.84 * S, height: 0.34 * S))
        g.setStrokeColor(m.tone.dark.withAlphaComponent(0.85).cgColor)
        g.setLineWidth(S * 0.035); g.setLineCap(.round)
        for sd: CGFloat in [-1, 1] {
            for y: CGFloat in [0.02, 0.2, 0.38] {
                g.addPath(Art.shape(S) { p in p.move(sd * 0.8, y); p.line(sd * 0.7, y + 0.1) })
            }
        }
        g.strokePath()
        g.restoreGState()
    }

    // MARK: Plush (Cyclops) — soft spotted toy: darker spots and a light belly patch

    static func plushDetails(_ g: CGContext, _ m: MonsterSpec) {
        g.saveGState()
        g.setFillColor(m.tone.light.withAlphaComponent(0.5).cgColor)
        g.fillEllipse(in: CGRect(x: -0.42 * S, y: 0.38 * S, width: 0.84 * S, height: 0.36 * S))
        g.setFillColor(m.tone.dark.withAlphaComponent(0.45).cgColor)
        for (x, y, r) in [(-0.62, -0.32, 0.09), (0.64, -0.12, 0.07), (-0.66, 0.3, 0.1), (0.6, 0.42, 0.08), (0.16, -0.66, 0.06), (-0.3, -0.62, 0.05)] as [(CGFloat, CGFloat, CGFloat)] {
            g.fillEllipse(in: CGRect(x: (x - r) * S, y: (y - r) * S, width: 2 * r * S, height: 2 * r * S))
        }
        g.restoreGState()
    }

    // MARK: Scales (Dragon Pup) — a pale belly plate with segment lines and side scales

    static func scaleDetails(_ g: CGContext, _ m: MonsterSpec) {
        g.saveGState()
        g.setFillColor(m.tone.light.withAlphaComponent(0.6).cgColor)
        // a slim plate (it used to be wider) so the 2nd plaster at 50% health lands beside it, not on it
        g.fillEllipse(in: CGRect(x: -0.4 * S, y: 0.28 * S, width: 0.8 * S, height: 0.5 * S))
        g.setStrokeColor(m.tone.dark.withAlphaComponent(0.7).cgColor)
        g.setLineWidth(S * 0.03); g.setLineCap(.round)
        for (y, half) in [(0.42, 0.3), (0.54, 0.34), (0.66, 0.28)] as [(CGFloat, CGFloat)] {
            g.addPath(Art.shape(S) { p in p.move(-half, y); p.quad(0, y + 0.05, half, y) })
        }
        // little "U" scales on both flanks
        for sd: CGFloat in [-1, 1] {
            for (x, y) in [(0.74, -0.02), (0.7, 0.2), (0.78, 0.4)] as [(CGFloat, CGFloat)] {
                g.addPath(Art.shape(S) { p in p.move(sd * x - 0.07, y); p.quad(sd * x, y + 0.09, sd * x + 0.07, y) })
            }
        }
        g.strokePath()
        g.restoreGState()
    }

    /// Inner core, base meniscus, bubbles and a pin-prick glint, all kept inside the body outline.
    static func jellyDetails(_ g: CGContext, _ m: MonsterSpec) {
        g.saveGState()
        // denser lump low in the body: a see-through darker blob
        g.setFillColor(m.tone.dark.withAlphaComponent(0.5).cgColor)
        g.fillEllipse(in: CGRect(x: -0.46 * S, y: 0.36 * S, width: 0.92 * S, height: 0.34 * S))
        // meniscus: a thin light ellipse hugging the floor edge, where gel catches the light
        g.setFillColor(m.tone.light.withAlphaComponent(0.45).cgColor)
        g.fillEllipse(in: CGRect(x: -0.7 * S, y: 0.6 * S, width: 1.4 * S, height: 0.1 * S))
        // trapped bubbles: ring + tiny glint, big to small
        g.setStrokeColor(m.tone.light.withAlphaComponent(0.9).cgColor)
        g.setLineWidth(S * 0.03)
        for (x, y, r) in [(-0.58, 0.42, 0.075), (0.52, 0.3, 0.05), (-0.28, 0.6, 0.035), (0.3, 0.55, 0.03)] as [(CGFloat, CGFloat, CGFloat)] {
            g.strokeEllipse(in: CGRect(x: (x - r) * S, y: (y - r) * S, width: 2 * r * S, height: 2 * r * S))
        }
        g.setFillColor(UIColor.white.withAlphaComponent(0.9).cgColor)
        g.fillEllipse(in: CGRect(x: -0.6 * S, y: 0.385 * S, width: 0.03 * S, height: 0.03 * S))
        // small second glint under the big highlight, like a wet surface
        g.fillEllipse(in: CGRect(x: -0.3 * S, y: -0.74 * S, width: 0.07 * S, height: 0.07 * S))
        g.restoreGState()
    }

    /// Body: horns behind, body with a big hard shadow + rim light, blush, rock cracks
    /// `style` != .cel draws the plain flat material: pixel/voxel sprites can't carry the gel bubbles,
    /// fur or scale detail, and leaving it out keeps their colour count small.
    static func body(_ m: MonsterSpec, style: MonsterStyle = .cel) -> SKTexture {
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
            let mat = (classicArt || style != .cel) ? Material.flat : m.material
            // pieces that stick out are drawn BEFORE the body, so the body outline covers their roots
            if mat == .stone { stoneLimbs(g, m) }
            if mat == .spirit { spiritArms(g, m) }
            if mat == .stone { stoneCrystals(g) }
            if mat == .spirit { spiritAura(g, m) }
            if mat == .fur { furEars(g, m) }
            Art.cel(g, bodyPath(m.shape), m.tone, r: S, highlight: CGPoint(x: -0.42, y: -0.48),
                    shadow: 0.24, rim: true, line: 0.11)
            // surface detail goes on top of the shading, under the blush and face
            switch mat {
            case .jelly: jellyDetails(g, m)
            case .stone: stoneDetails(g, m)
            case .spirit: spiritDetails(g, m)
            case .fur: furDetails(g, m)
            case .plush: plushDetails(g, m)
            case .scales: scaleDetails(g, m)
            case .flat: break
            }
            if m.shape == .rock {
                let crack = Art.shape(S) { p in
                    p.move(0.45, -0.78); p.line(0.35, -0.5); p.line(0.5, -0.35)
                    p.move(-0.62, 0.68); p.line(-0.52, 0.56); p.line(-0.64, 0.47)   // a short one low on the left
                }
                g.addPath(crack); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(S * 0.055)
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

    private let introNode = SKNode()        // moves during the entrance (drop-in or walk-in); everything else hangs off it
    private let shadow: SKSpriteNode
    private let style: MonsterStyle         // how every part's picture is restyled (cel = untouched)
    private let sizer = SKNode()            // shrinks as the monster loses health
    private let rig = SKNode()              // everything that bobs and squashes (not the floor shadow)
    private let hurtLayer = SKNode()        // bandages, tears and dizzy stars get added here
    private(set) var hurtStage = 0          // 0 = fresh ... 3 = nearly beaten (see `HurtStage`)
    private var hurtMarks: [Int: [SKNode]] = [:]   // the plasters / stars / tears each stage added, so healing can remove them
    private var normalFace: SKTexture?      // the face to go back to when the worried one is taken off
    private let worried: SKTexture
    private var eyeHolders: [(holder: SKNode, iris: SKSpriteNode, e: CGFloat)] = []
    private let eyeGroup = SKNode()
    private let face: SKSpriteNode
    private let hitFace: SKSpriteNode
    private let sweat: SKSpriteNode
    private let flashOverlay: SKSpriteNode      // a white copy of the body that flashes on every hit

    /// Restyle a cel texture for this monster (cel style returns it unchanged).
    private func tex(_ t: SKTexture, _ part: String) -> SKTexture { style.apply(t, spec: spec, part: part) }

    /// Hang this monster's gear on the rig (see `MonsterGear`). Called in layers so each piece lands at the right depth:
    /// `behind` = the cape; otherwise just the listed `pieces`, in that order.
    private func addGear(behind: Bool = false, pieces: [GearPiece] = []) {
        for piece in spec.gear {
            let g = GearArt.draw(piece, for: spec)
            guard behind ? g.behind : (!g.behind && pieces.contains(piece)) else { continue }
            let sprite = SKSpriteNode(texture: tex(g.texture, g.part))
            sprite.position = g.position
            sprite.zRotation = g.rotation
            sprite.name = g.part
            rig.addChild(sprite)
        }
    }

    /// Bake a single silhouette at setup, never during a hit. Painting the
    /// union once keeps overlapping armour and the hidden cape from showing
    /// through the face. The textures already have their pixel or voxel edges.
    private func fitFlashToGear() {
        let gear = rig.children.compactMap { $0 as? SKSpriteNode }.filter { $0.name?.hasPrefix("gear.") == true }
        let parts = [flashOverlay] + gear
        let bounds = parts.reduce(CGRect.null) { $0.union($1.frame) }.integral
        let mask = Art.texture(bounds.size) { g in
            for part in parts {
                guard let texture = part.texture else { continue }
                g.saveGState()
                // SpriteKit is y-up, while UIKit draws from the top of the image.
                g.translateBy(x: part.position.x - bounds.minX, y: bounds.maxY - part.position.y)
                g.rotate(by: -part.zRotation)
                let size = part.size
                UIImage(cgImage: texture.cgImage()).draw(in: CGRect(x: -size.width / 2, y: -size.height / 2,
                                                                   width: size.width, height: size.height))
                g.restoreGState()
            }
            g.setBlendMode(.sourceIn)
            g.setFillColor(UIColor.white.cgColor)
            g.fill(CGRect(origin: .zero, size: bounds.size))
        }
        flashOverlay.texture = mask
        flashOverlay.size = bounds.size
        flashOverlay.position = CGPoint(x: bounds.midX, y: bounds.midY)
        flashOverlay.name = "gearFlash"
    }

    init(spec: MonsterSpec, style: MonsterStyle = .cel) {
        self.spec = spec
        self.style = style
        // (a local copy of `tex`, because `self` can't be used until super.init)
        let tex = { (t: SKTexture, part: String) in style.apply(t, spec: spec, part: part) }
        shadow = SKSpriteNode(texture: tex(MonsterArt.shadow, "shadow"))
        sweat = SKSpriteNode(texture: tex(MonsterArt.sweat, "sweat"))
        face = SKSpriteNode(texture: tex(MonsterArt.face(spec), "face"))
        hitFace = SKSpriteNode(texture: tex(MonsterArt.hitFace(spec), "hitFace"))
        worried = tex(MonsterArt.worriedFace(spec), "worried")
        flashOverlay = SKSpriteNode(texture: tex(MonsterArt.body(spec, style: style), "body"))
        super.init()
        let S = Self.S

        shadow.position = CGPoint(x: 0, y: -0.9 * S)
        addChild(introNode)
        introNode.addChild(sizer)
        sizer.addChild(shadow)
        sizer.addChild(rig)
        addGear(behind: true)                   // a cape sits behind everything, wings included

        // Wings flap behind the body. The left one is the right one mirrored (xScale = -1),
        // so it rotates the opposite way: multiply the angle by `side`.
        if spec.wings {
            let wingTex = tex(MonsterArt.wing(spec), "wing")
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
            let hair = SKSpriteNode(texture: tex(MonsterArt.ahoge(spec), "ahoge"))
            hair.anchorPoint = MonsterArt.ahogeAnchor
            hair.position = CGPoint(x: 0.01 * S, y: 0.86 * S)
            let a = SKAction.rotate(toAngle: 0.14, duration: 0.8), b = SKAction.rotate(toAngle: -0.1, duration: 0.8)
            a.timingMode = .easeInEaseOut; b.timingMode = .easeInEaseOut
            hair.run(.repeatForever(.sequence([a, b])))
            rig.addChild(hair)
        }

        rig.addChild(SKSpriteNode(texture: tex(MonsterArt.body(spec, style: style), "body")))
        addGear(pieces: [.scarf, .helmet])      // worn on the body: over it, but under the plasters and the face
        rig.addChild(hurtLayer)                 // on the body, under the eyes

        if spec.boss {
            let crown = SKSpriteNode(texture: tex(Art.crown, "crown"))
            crown.position = CGPoint(x: 0, y: (spec.shape == .rock ? 0.86 : 0.94) * S)
            crown.zRotation = 0.12
            rig.addChild(crown)
        }

        // Eyes: white, then the iris inside a crop node (so it can't poke out), then the lash on top
        for spot in MonsterArt.eyeSpots(spec) {
            let holder = SKNode()
            holder.position = CGPoint(x: spot.x, y: -spot.y)   // design is y-down, SpriteKit is y-up
            let whiteTex = tex(MonsterArt.eyeWhite(spot.e), "eyeWhite\(spot.e)")
            holder.addChild(SKSpriteNode(texture: whiteTex))
            let crop = SKCropNode()
            crop.maskNode = SKSpriteNode(texture: whiteTex)
            let iris = SKSpriteNode(texture: tex(MonsterArt.iris(spot.e, spec), "iris\(spot.e)"))
            crop.addChild(iris)
            holder.addChild(crop)
            let lash = SKSpriteNode(texture: tex(MonsterArt.eyeLine(spot.e, bothFlicks: spec.eyes == 1), "lash\(spot.e)"))
            if spot.side < 0 { lash.xScale = -1 }
            holder.addChild(lash)
            eyeGroup.addChild(holder)
            eyeHolders.append((holder, iris, spot.e))
        }
        rig.addChild(eyeGroup)
        rig.addChild(face)
        hitFace.isHidden = true
        rig.addChild(hitFace)
        addGear(pieces: [.shield, .sword])      // held out at the sides, in front of the body
        sweat.alpha = 0
        rig.addChild(sweat)
        if !spec.gear.isEmpty { fitFlashToGear() }
        flashOverlay.color = .white             // blend factor 1 turns the whole picture into a white silhouette
        flashOverlay.colorBlendFactor = 1
        flashOverlay.alpha = 0
        rig.addChild(flashOverlay)

        // idle: gentle bob, and a blink every few seconds
        let bobUp = SKAction.moveBy(x: 0, y: 5, duration: 1.4), bobDown = SKAction.moveBy(x: 0, y: -5, duration: 1.4)
        bobUp.timingMode = .easeInEaseOut; bobDown.timingMode = .easeInEaseOut
        rig.run(.repeatForever(.sequence([bobUp, bobDown])))
        run(.repeatForever(.sequence([.wait(forDuration: 3.5, withRange: 3), .run { [weak self] in self?.blink() }])))
        look(atLocal: CGPoint(x: 0, y: -400))
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Entrance

    /// Play the arrival (see `EntrancePlan`). `onStep` fires for each boss footstep and `onLand` when it arrives,
    /// so the scene can shake the screen. With Reduce Motion on, the monster just fades in.
    func enter(_ plan: EntrancePlan, fromRight: Bool = false, onStep: @escaping () -> Void = {}, onLand: @escaping () -> Void = {}) {
        introNode.removeAllActions()
        if UIAccessibility.isReduceMotionEnabled {
            introNode.alpha = 0
            introNode.run(.fadeIn(withDuration: 0.3))
            return
        }
        // a quick squash and stretch back to normal, used for landings
        func squash(_ x: CGFloat, _ y: CGFloat) -> SKAction {
            .sequence([.scaleX(to: x, y: y, duration: 0.07), .scale(to: 1, duration: 0.14)])
        }
        if plan.boss {
            introNode.position = CGPoint(x: (fromRight ? 1 : -1) * plan.walkFrom, y: 0)
            let walk = SKAction.moveTo(x: 0, duration: plan.travel)
            walk.timingMode = .easeOut
            let waddle = SKAction.repeat(.sequence([.rotate(toAngle: 0.07, duration: 0.2), .rotate(toAngle: -0.07, duration: 0.2)]),
                                         count: max(1, Int(plan.travel / 0.4)))
            var parts: [SKAction] = [walk, waddle]
            for t in plan.stepTimes {
                parts.append(.sequence([.wait(forDuration: t), .run { Synth.shared.step(); onStep() }]))
            }
            introNode.run(.sequence([
                .group(parts),
                .rotate(toAngle: 0, duration: 0.05),
                .run { Synth.shared.land(); onLand() },       // the big stomp when it arrives
                squash(1.35, 0.65),
            ]))
        } else {
            introNode.position = CGPoint(x: 0, y: plan.dropFrom)
            shadow.alpha = 0                                  // the floor shadow appears when it lands
            let fall = SKAction.moveTo(y: 0, duration: plan.travel)
            fall.timingMode = .easeIn
            let up = SKAction.moveBy(x: 0, y: 45, duration: 0.14), down = SKAction.moveBy(x: 0, y: -45, duration: 0.14)
            up.timingMode = .easeOut; down.timingMode = .easeIn
            let wave = SKAction.sequence([.rotate(toAngle: 0.14, duration: 0.1), .rotate(toAngle: -0.14, duration: 0.1),
                                          .rotate(toAngle: 0.1, duration: 0.1), .rotate(toAngle: 0, duration: 0.1)])
            introNode.run(.sequence([
                fall,
                .run { [weak self] in
                    Synth.shared.land(); onLand()
                    self?.shadow.run(.fadeIn(withDuration: 0.15))
                },
                squash(1.3, 0.72),
                up, down, squash(1.12, 0.9),                  // one little bounce
                .run { Synth.shared.hello() },
                wave,
            ]))
        }
    }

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
        flashOverlay.removeAllActions()          // a quick white flash: bright, then gone
        let strength: CGFloat = UIAccessibility.isReduceMotionEnabled ? 0.32 : 0.7
        flashOverlay.alpha = strength
        flashOverlay.run(.fadeOut(withDuration: 0.16))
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
    /// It works both ways: if health goes back UP (the monster heals), the size grows back and each stage's
    /// marks come off again, in reverse order. `HurtStage` decides which stage to show.
    func setHealth(_ f: CGFloat) {
        let k = 0.78 + 0.22 * max(0, f)                  // down to 78% size (and back up when healing)
        sizer.run(.scale(to: k, duration: 0.2), withKey: "size")
        let target = HurtStage.next(forHealth: f, from: hurtStage)
        while hurtStage < target {
            hurtStage += 1
            addHurt(hurtStage)
        }
        while hurtStage > target {
            removeHurt(hurtStage)
            hurtStage -= 1
        }
    }

    /// True while the worried (below half health) face is showing. Used by the tests.
    var showsWorriedFace: Bool { face.texture === worried }

    private func addHurt(_ stage: Int) {
        let S = Self.S
        switch stage {
        case 1:
            // upper left: the top-right corner holds Rocky's moss tuft, and bosses' crowns sit near the middle
            hurtMarks[1] = [plaster(at: CGPoint(x: -0.6 * S, y: 0.54 * S), angle: 0.3)]
        case 2:
            // lower right, diagonal from the first one (the lower left is where Gloop's drip and bubbles are)
            hurtMarks[2] = [plaster(at: CGPoint(x: 0.62 * S, y: -0.42 * S), angle: -0.4)]
            if normalFace == nil { normalFace = face.texture }      // remember it for when the monster heals
            face.texture = worried
        default:
            var marks: [SKNode] = []
            // three gold stars orbiting above the head (an ellipse, so it looks 3D). They circle higher
            // when something sticks up there (a crown, horns or bat ears) so they don't sit on top of it.
            let orbitY: CGFloat = (spec.boss || spec.horns) ? 1.42 : (spec.material == .fur ? 1.35 : 1.1)
            for i in 0..<3 {
                let star = SKSpriteNode(texture: tex(Art.starTexture, "star"))
                star.color = Palette.gold.base
                star.colorBlendFactor = 1
                star.size = CGSize(width: 0.3 * S, height: 0.3 * S)
                let offset = CGFloat(i) / 3 * 2 * .pi
                let spin = SKAction.customAction(withDuration: 1.6) { node, t in
                    let a = t / 1.6 * 2 * .pi + offset
                    node.position = CGPoint(x: cos(a) * 0.6 * S, y: orbitY * S + sin(a) * 0.16 * S)
                    node.zRotation = a
                }
                star.run(.repeatForever(spin))
                hurtLayer.addChild(star)
                marks.append(star)
            }
            // a tear dripping from under each eye
            for spot in MonsterArt.eyeSpots(spec) {
                let tear = SKSpriteNode(texture: tex(MonsterArt.sweat, "sweat"))
                tear.setScale(0.55)
                let start = CGPoint(x: spot.x + spot.side * spot.e * 0.3, y: -(spot.y + spot.e * 0.95))
                tear.position = start
                tear.run(.repeatForever(.sequence([
                    .run { [weak tear] in tear?.position = start; tear?.alpha = 1 },
                    .group([.moveBy(x: 0, y: -0.3 * S, duration: 0.8), .fadeOut(withDuration: 0.8)]),
                    .wait(forDuration: 0.25),
                ])))
                hurtLayer.addChild(tear)
                marks.append(tear)
            }
            hurtMarks[3] = marks
        }
    }

    /// Take one stage's marks off again (the monster is healing). Plasters peel up and away, the stars and tears
    /// just fade; under Reduce Motion everything simply fades. Undoes `addHurt` for the same stage.
    private func removeHurt(_ stage: Int) {
        let S = Self.S
        let calm = GameScene.reduceMotion
        for mark in hurtMarks[stage] ?? [] {
            mark.removeAllActions()                           // stop the orbiting stars and dripping tears
            let fade = SKAction.fadeOut(withDuration: 0.3)
            let leave: SKAction = (stage < 3 && !calm)
                ? .group([.moveBy(x: 0, y: 0.14 * S, duration: 0.3), .rotate(byAngle: 0.7, duration: 0.3), fade])
                : fade
            mark.run(.sequence([leave, .removeFromParent()]))
        }
        hurtMarks[stage] = nil
        if stage == 2, let normal = normalFace { face.texture = normal }   // no longer worried
    }

    /// A little shower of gold stars floating up from the monster: the "all better" sparkle that goes with a heal.
    /// Fewer stars and no climbing under Reduce Motion.
    /// The boss breathes in a little before it does something (the warning before a heal). Skipped under Reduce Motion.
    func inhale() {
        guard !GameScene.reduceMotion else { return }
        introNode.run(.sequence([.scale(to: 1.07, duration: 0.3), .scale(to: 1, duration: 0.3)]), withKey: "inhale")
    }

    func healSparkle() {
        let S = Self.S
        let calm = GameScene.reduceMotion
        let count = calm ? 2 : 6
        for i in 0..<count {
            let star = SKSpriteNode(texture: tex(Art.starTexture, "star"))
            star.color = Palette.gold.base
            star.colorBlendFactor = 1
            star.size = CGSize(width: 0.22 * S, height: 0.22 * S)
            // start at the top of the head and float up, so the sparkle never sits on the eyes
            star.position = CGPoint(x: (CGFloat(i) / CGFloat(max(1, count - 1)) - 0.5) * 1.1 * S, y: 0.75 * S)
            star.zPosition = 50
            star.alpha = 0
            star.setScale(0.4)
            var rise: [SKAction] = [.fadeIn(withDuration: 0.12), .scale(to: 1, duration: 0.25)]
            if !calm { rise.append(.moveBy(x: 0, y: 0.5 * S, duration: 0.7)) }
            star.run(.sequence([.wait(forDuration: Double(i) * 0.06), .group(rise), .fadeOut(withDuration: 0.25), .removeFromParent()]))
            rig.addChild(star)
        }
    }

    /// Stick on a cross-plaster with a little "pop"
    @discardableResult
    private func plaster(at p: CGPoint, angle: CGFloat) -> SKSpriteNode {
        let b = SKSpriteNode(texture: tex(MonsterArt.bandage, "bandage"))
        b.position = p
        b.zRotation = angle
        b.setScale(0.1)
        hurtLayer.addChild(b)
        let pop = SKAction.scale(to: 1, duration: 0.25)
        pop.timingMode = .easeOut
        b.run(pop)
        return b
    }

    /// Beaten: puff up and vanish
    func poof() {
        removeAllActions()
        run(.sequence([.group([.scale(by: 1.35, duration: 0.18), .fadeOut(withDuration: 0.18)]), .removeFromParent()]))
    }
}
