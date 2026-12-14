//  MonsterGearArt.swift
//  The pictures for `GearPiece` (dd-d80), drawn in code like everything else, and where each piece sits on a monster.
//
//  Every piece is a flat cel-shaded picture in design units of S (y-down, like the monster art). The monsters differ in
//  shape (blob, slime, boulder, ghost) and in how many eyes they have, so the head and neck pieces are drawn a
//  little narrower or lower to fit each one; the rest are the same on everyone.

import SpriteKit

/// One piece of gear ready to hang on a monster: its picture, its `MonsterStyle` part name, and its place.
struct GearDraw {
    let texture: SKTexture
    let part: String            // unique per distinct picture (the pixel/voxel cache is keyed on it)
    let position: CGPoint       // in node points (y-up), relative to the monster's centre
    let rotation: CGFloat
    let behind: Bool            // true = drawn behind the body (the cape)
}

enum GearArt {
    private static var cache: [String: SKTexture] = [:]
    private static let S = MonsterArt.S

    /// Draw `piece` once per distinct picture and remember it.
    private static func make(_ key: String, _ size: CGSize, centre cy: CGFloat, _ draw: @escaping (CGContext) -> Void) -> SKTexture {
        if let hit = cache[key] { return hit }
        // `cy` is the design y that the picture's middle sits at, so the drawing code can use plain design coordinates
        let tex = Art.centered(size) { g in
            g.translateBy(x: 0, y: -cy * S)
            draw(g)
        }
        cache[key] = tex
        return tex
    }

    /// Where the head piece goes on this body: the band's y, half the width there, and the top of the dome (design units).
    /// Measured from the body paths in `MonsterArt.bodyPath`: the ghost's dome is narrower, and the one-eyed Cyclops needs
    /// the band higher to stay clear of its big eye.
    private static func helmetFit(_ spec: MonsterSpec) -> (band: CGFloat, halfW: CGFloat, apex: CGFloat) {
        switch spec.shape {
        case .ghost: return (-0.55, 0.66, -0.97)
        case .rock: return (-0.55, 0.80, -0.95)
        case .blob, .slime: return spec.eyes == 1 ? (-0.68, 0.76, -1.0) : (-0.55, 0.90, -1.0)
        }
    }

    /// Half the body's width at the scarf's height.
    private static func scarfHalfW(_ spec: MonsterSpec) -> CGFloat {
        switch spec.shape {
        case .blob: return 0.90
        case .slime: return 0.92
        case .rock, .ghost: return 0.80
        }
    }

    static func draw(_ piece: GearPiece, for spec: MonsterSpec) -> GearDraw {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * S, y: -y * S) }    // design y-down -> node y-up
        let shape = String(describing: spec.shape)
        let v = spec.gearVariant % Palette.gearTones.count      // which lap's colours (the cache key and part name carry it)
        let tones = Palette.gearTones[v]
        switch piece {
        case .helmet:
            let f = helmetFit(spec)
            let cy = (f.apex + f.band) / 2
            let part = "gear.helmet.\(shape).\(spec.eyes).v\(v)"
            let tex = make(part, CGSize(width: S * 2.4, height: S * 1.0), centre: cy) { g in
                // the steel cap follows the dome, with a flat-ish brim along the band
                let cap = Art.shape(S) { p in
                    p.move(-f.halfW, f.band)
                    p.curve(-f.halfW - 0.02, f.band - (f.band - f.apex) * 0.55, -f.halfW * 0.55, f.apex, 0, f.apex)
                    p.curve(f.halfW * 0.55, f.apex, f.halfW + 0.02, f.band - (f.band - f.apex) * 0.55, f.halfW, f.band)
                    p.quad(0, f.band + 0.09, -f.halfW, f.band)
                    p.close()
                }
                Art.cel(g, cap, tones.metal, r: S * 0.5, highlight: CGPoint(x: -0.4, y: -0.5), rim: true)
                // a gold rim round the bottom edge, with two rivets
                Art.cel(g, Art.roundRect((-f.halfW - 0.04) * S, (f.band - 0.07) * S, (f.halfW * 2 + 0.08) * S, 0.15 * S, 0.07 * S),
                        tones.trim, r: S * 0.25, highlight: CGPoint(x: -0.5, y: -0.2), line: 0.2)
                g.setFillColor(Palette.ink.cgColor)
                for rx: CGFloat in [-0.5, 0.5] { g.fillEllipse(in: CGRect(x: (rx * f.halfW - 0.03) * S, y: (f.band + 0.0) * S, width: 0.06 * S, height: 0.06 * S)) }
            }
            return GearDraw(texture: tex, part: part, position: at(0, cy), rotation: 0, behind: false)

        case .scarf:
            let w = scarfHalfW(spec)
            let part = "gear.scarf.\(shape).v\(v)"
            let tex = make(part, CGSize(width: S * 2.4, height: S * 1.3), centre: 0.7) { g in
                // the tail first (so the band sits over its top), then the band round the "neck"
                Art.cel(g, Art.poly(S, [(0.28, 0.6), (0.62, 0.62), (0.68, 1.06), (0.5, 0.97), (0.38, 1.08)]),
                        tones.cloth, r: S * 0.3, highlight: CGPoint(x: -0.3, y: -0.4), line: 0.2)
                Art.cel(g, Art.roundRect(-w * S, 0.43 * S, w * 2 * S, 0.22 * S, 0.11 * S),
                        tones.cloth, r: S * 0.35, highlight: CGPoint(x: -0.4, y: -0.3), line: 0.17)
            }
            return GearDraw(texture: tex, part: part, position: at(0, 0.7), rotation: 0, behind: false)

        case .cape:
            let part = "gear.cape.v\(v)"
            let tex = make(part, CGSize(width: S * 3.0, height: S * 2.6), centre: 0.4) { g in
                // tied at the shoulders (hidden behind the body), flaring out to a scalloped hem that peeks out at the sides and bottom
                let cape = Art.shape(S) { p in
                    p.move(-0.6, -0.2)
                    p.curve(-0.9, 0.2, -1.2, 0.7, -1.22, 1.1)
                    for i in 0..<4 {
                        let x1 = -1.22 + (CGFloat(i) + 0.5) * 0.61, x2 = -1.22 + (CGFloat(i) + 1) * 0.61
                        p.quad(x1, 1.28, x2, 1.1)
                    }
                    p.curve(1.2, 0.7, 0.9, 0.2, 0.6, -0.2)
                    p.close()
                }
                Art.cel(g, cape, tones.cape, r: S * 0.8, highlight: CGPoint(x: -0.4, y: -0.2), line: 0.1)
            }
            return GearDraw(texture: tex, part: part, position: at(0, 0.4), rotation: 0, behind: true)

        case .shield:
            let part = "gear.shield.v\(v)"
            let tex = make(part, CGSize(width: S * 1.1, height: S * 1.1), centre: 0) { g in
                Art.cel(g, Art.ellipse(0, 0, 0.36 * S, 0.36 * S), tones.metal, r: S * 0.36, line: 0.16)      // steel rim
                Art.cel(g, Art.ellipse(0, 0, 0.26 * S, 0.26 * S), tones.wood, r: S * 0.26, line: 0.12)       // wooden face
                Art.cel(g, Art.ellipse(0, 0, 0.09 * S, 0.09 * S), tones.trim, r: S * 0.1, line: 0.25)        // gold boss
            }
            return GearDraw(texture: tex, part: part, position: at(-1.02, 0.34), rotation: 0, behind: false)

        case .sword:
            let part = "gear.sword.v\(v)"
            let tex = make(part, CGSize(width: S * 0.9, height: S * 1.9), centre: -0.375) { g in
                // pommel and grip, then the gold cross-guard, then the blade (so the guard sits over the blade's foot)
                Art.cel(g, Art.ellipse(0, 0.33 * S, 0.075 * S, 0.075 * S), tones.trim, r: S * 0.1, line: 0.3)
                Art.cel(g, Art.roundRect(-0.05 * S, -0.02 * S, 0.1 * S, 0.32 * S, 0.03 * S), tones.wood, r: S * 0.15, line: 0.3)
                Art.cel(g, Art.poly(S, [(-0.07, -0.08), (0.07, -0.08), (0.065, -0.92), (0, -1.1), (-0.065, -0.92)]),
                        tones.metal, r: S * 0.22, highlight: CGPoint(x: -0.2, y: -0.2), line: 0.2)
                Art.cel(g, Art.roundRect(-0.2 * S, -0.12 * S, 0.4 * S, 0.1 * S, 0.04 * S), tones.trim, r: S * 0.15, line: 0.25)
            }
            return GearDraw(texture: tex, part: part, position: at(1.04, 0.42), rotation: -0.22, behind: false)
        }
    }
}
