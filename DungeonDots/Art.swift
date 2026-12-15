//  Art.swift
//  All the game's pictures are drawn in code with Core Graphics, then turned into
//  SpriteKit textures. No image files needed (except the app icon).
//
//  Drawing coordinates in this file are "y-down" (like a web canvas or UIKit):
//  x grows to the right, y grows DOWN, and each picture is drawn around (0, 0).
//  SpriteKit flips it the right way up for us when it becomes a texture.

import UIKit
import SpriteKit

// MARK: - Colours

extension UIColor {
    /// UIColor(hex: 0xff8800) — easier to read than red:green:blue: fractions
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255,
                  alpha: alpha)
    }
    /// Multiply the brightness: 0.7 = 30% darker
    func scaled(_ k: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        _ = getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: min(1, r * k), green: min(1, g * k), blue: min(1, b * k), alpha: a)
    }
    /// Mix toward white: 0.5 = halfway to white
    func tinted(_ k: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        _ = getRed(&r, green: &g, blue: &b, alpha: &a)
        return UIColor(red: r + (1 - r) * k, green: g + (1 - g) * k, blue: b + (1 - b) * k, alpha: a)
    }
}

/// A cel-shaded colour is just THREE flat tones. No smooth gradients — that's the whole look.
struct Tone {
    let base: UIColor   // the lit side
    let dark: UIColor   // the shadow side
    let light: UIColor  // the hard shiny highlight (and rim light)

    init(_ base: UInt32, _ dark: UInt32, _ light: UInt32) {
        self.base = UIColor(hex: base); self.dark = UIColor(hex: dark); self.light = UIColor(hex: light)
    }
    init(base: UIColor, dark: UIColor, light: UIColor) {
        self.base = base; self.dark = dark; self.light = light
    }
}

enum Palette {
    static let ink = UIColor(hex: 0x1a0f1f)   // the dark outline on everything
    // The six treasures, in type order 0...5
    static let items: [Tone] = [
        Tone(0xef4b5a, 0xa8243e, 0xffb0b0),   // 0 potion
        Tone(0x3f8cff, 0x2150b5, 0xc2deff),   // 1 gem
        Tone(0x62d45c, 0x2e8a3b, 0xd2f9b8),   // 2 slime
        Tone(0xffc832, 0xc47f16, 0xfff4b8),   // 3 coin
        Tone(0xb55ee3, 0x7130a2, 0xecc6ff),   // 4 mushroom
        Tone(0x39e1da, 0x147f9c, 0xcafff7),   // 5 moon
    ]
    static let cork  = Tone(0xb9804a, 0x7d4f2a, 0xe2b788)
    static let stem  = Tone(0xf3e6cc, 0xc9b28a, 0xfffaf0)
    static let wood  = Tone(0xa8622f, 0x6e3b1a, 0xd99a5c)
    static let gold  = Tone(0xffc832, 0xc47f16, 0xfff4b8)
    static let stone = Tone(0x9b8f98, 0x625a66, 0xddd4da)
    static let goo   = Tone(0x7fe07a, 0x3f9e4f, 0xe3ffd0)     // the slime boss's colour
    static let horn  = Tone(0xfff4dc, 0xd9c39a, 0xffffff)
    static let sweat = Tone(0x8fd3ff, 0x4f9fd6, 0xffffff)
    // Monster gear (MonsterGear): steel for helmets, shield rims and swords; blue cloth for scarves; red for capes
    static let steel = Tone(0xc3cde0, 0x6f7b95, 0xf4f8ff)
    static let scarf = Tone(0x4f7cf0, 0x2c4bb0, 0xc3d3ff)
    static let cape  = Tone(0xe0404f, 0x9a1f35, 0xffa8ae)

    /// One lap's colours for ALL the gear (dd-gee): the metal bits, the trim (helmet rim, shield boss, sword guard), the wood, the scarf
    /// and the cape. `MonsterGear.variant` picks which lap wears which; variant 0 is the original steel, gold and red/blue.
    struct GearTones {
        let metal: Tone, trim: Tone, wood: Tone, cloth: Tone, cape: Tone
    }
    static let gearTones: [GearTones] = [
        GearTones(metal: steel, trim: gold, wood: wood, cloth: scarf, cape: cape),                                    // steel
        GearTones(metal: Tone(0xd9985a, 0x8c5426, 0xffe3bf), trim: steel, wood: wood,                                // bronze, teal scarf, purple cape
                  cloth: Tone(0x2fb7a4, 0x1b7a6c, 0xb5f3e8), cape: Tone(0x8f5bd6, 0x5a2e9e, 0xd9c2ff)),
        GearTones(metal: Tone(0xffd23f, 0xc98a14, 0xfff3b0), trim: Tone(0xe07b39, 0x9c4a1a, 0xffc99a), wood: wood,   // gold, pink scarf, blue cape
                  cloth: Tone(0xe24a8d, 0x9c2060, 0xffb3d6), cape: Tone(0x3a5fd0, 0x1f3a96, 0xb7c6ff)),
    ]
}

/// Everything that changes from world to world: wall, board slab, torch flame. The colours are
/// flat tones like the rest of the art; only the torch glow is a soft gradient (it's light).
struct WorldTheme {
    enum Pattern { case bricks, mossy, iceBlocks, basalt }
    let pattern: Pattern
    let mortar: UIColor        // gaps between the blocks (also the scene's background colour)
    let blocks: [UIColor]      // block colours, picked at random per block
    let brickAspect: CGFloat   // block width / height
    let slab: UIColor          // board slab base
    let socket: UIColor        // darker holes under the dots
    let flameOuter: UIColor
    let flameInner: UIColor
    let glow: UIColor          // torch light (alpha is applied in the gradient)
    let accent: UIColor        // moss patches / ice shine / lava cracks
}

extension World {
    var theme: WorldTheme {
        switch self {
        case .dungeon:
            return WorldTheme(pattern: .bricks, mortar: UIColor(hex: 0x17111f),
                              blocks: [0x3a3048, 0x342b41, 0x41364f, 0x2f2740].map { UIColor(hex: $0) },
                              brickAspect: 1.9, slab: UIColor(hex: 0x2a2236), socket: .black,
                              flameOuter: UIColor(hex: 0xff7a1a), flameInner: UIColor(hex: 0xffe14d),
                              glow: UIColor(red: 1, green: 0.6, blue: 0.2, alpha: 1), accent: .white)
        case .mossCave:
            return WorldTheme(pattern: .mossy, mortar: UIColor(hex: 0x0f1a14),
                              blocks: [0x2f4a3a, 0x294136, 0x365642, 0x2a3f33].map { UIColor(hex: $0) },
                              brickAspect: 1.6, slab: UIColor(hex: 0x24382d), socket: .black,
                              flameOuter: UIColor(hex: 0x19c9a0), flameInner: UIColor(hex: 0xd9ff8f),
                              glow: UIColor(red: 0.3, green: 1, blue: 0.7, alpha: 1), accent: UIColor(hex: 0x7bd957))
        case .iceCrypt:
            return WorldTheme(pattern: .iceBlocks, mortar: UIColor(hex: 0x0f1c2e),
                              blocks: [0x3f6a93, 0x3a6089, 0x4a7aa3, 0x35577d].map { UIColor(hex: $0) },
                              brickAspect: 1.25, slab: UIColor(hex: 0x2a4666), socket: .black,
                              flameOuter: UIColor(hex: 0x3aa8ff), flameInner: UIColor(hex: 0xe6fbff),
                              glow: UIColor(red: 0.4, green: 0.75, blue: 1, alpha: 1), accent: UIColor(hex: 0xe6f6ff))
        case .lavaForge:
            return WorldTheme(pattern: .basalt, mortar: UIColor(hex: 0xc2380f),
                              blocks: [0x2e1f24, 0x38262b, 0x2a1b20, 0x42292d].map { UIColor(hex: $0) },
                              brickAspect: 1.7, slab: UIColor(hex: 0x3a2227), socket: .black,
                              flameOuter: UIColor(hex: 0xff3b1a), flameInner: UIColor(hex: 0xffc23a),
                              glow: UIColor(red: 1, green: 0.35, blue: 0.15, alpha: 1), accent: UIColor(hex: 0xffb02e))
        }
    }
}

// MARK: - Path building

/// Lets us write shapes in "units" (fractions of a size) so they read like the design sketch:
///     Art.shape(r) { p in p.move(-0.5, 0); p.line(0.5, 0) }
/// draws from (-0.5r, 0) to (0.5r, 0).
final class PathBuilder {
    let path = CGMutablePath()
    let u: CGFloat
    init(_ unit: CGFloat) { u = unit }
    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * u, y: y * u) }

    func move(_ x: CGFloat, _ y: CGFloat) { path.move(to: pt(x, y)) }
    func line(_ x: CGFloat, _ y: CGFloat) { path.addLine(to: pt(x, y)) }
    func quad(_ cx: CGFloat, _ cy: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        path.addQuadCurve(to: pt(x, y), control: pt(cx, cy))
    }
    func curve(_ c1x: CGFloat, _ c1y: CGFloat, _ c2x: CGFloat, _ c2y: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        path.addCurve(to: pt(x, y), control1: pt(c1x, c1y), control2: pt(c2x, c2y))
    }
    /// clockwise = false means the angle INCREASES from a0 to a1 (same as canvas arc()).
    func arc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a0: CGFloat, _ a1: CGFloat, clockwise: Bool = false) {
        path.addArc(center: pt(x, y), radius: r * u, startAngle: a0, endAngle: a1, clockwise: clockwise)
    }
    func close() { path.closeSubpath() }
}

enum Art {
    // MARK: Path helpers

    static func shape(_ unit: CGFloat, _ build: (PathBuilder) -> Void) -> CGPath {
        let b = PathBuilder(unit); build(b); return b.path
    }
    static func poly(_ unit: CGFloat, _ pts: [(CGFloat, CGFloat)]) -> CGPath {
        shape(unit) { p in
            for (i, q) in pts.enumerated() { i == 0 ? p.move(q.0, q.1) : p.line(q.0, q.1) }
            p.close()
        }
    }
    static func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2), transform: nil)
    }
    /// Rounded rectangle. The radius is clamped because CGPath crashes if it's too big for the box.
    static func roundRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
        let rr = max(0, min(r, w / 2 - 0.01, h / 2 - 0.01))
        return CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: rr, cornerHeight: rr, transform: nil)
    }
    /// 5-point star centred on 0,0
    static func star(_ r: CGFloat, inner: CGFloat = 0.45) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<10 {
            let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
            let d = i % 2 == 1 ? r * inner : r
            let q = CGPoint(x: cos(a) * d, y: sin(a) * d)
            i == 0 ? p.move(to: q) : p.addLine(to: q)
        }
        p.closeSubpath()
        return p
    }

    // MARK: Textures

    /// Draw into an image of `size` points (at the screen's pixel density) and make a texture.
    static func texture(_ size: CGSize, _ draw: (CGContext) -> Void) -> SKTexture {
        let image = UIGraphicsImageRenderer(size: size).image { draw($0.cgContext) }
        return SKTexture(image: image)
    }
    /// Same, but (0, 0) is moved to the middle of the image — most pictures are drawn around their centre.
    static func centered(_ size: CGSize, _ draw: (CGContext) -> Void) -> SKTexture {
        texture(size) { g in
            g.translateBy(x: size.width / 2, y: size.height / 2)
            draw(g)
        }
    }

    // MARK: The cel-shading trick

    /// Paints any shape in 3 flat tones + a thick ink outline:
    ///  1. fill the whole shape with the DARK tone (this becomes the shadow)
    ///  2. clip to the shape, then fill the same shape nudged up-left in the BASE tone.
    ///     The strip left uncovered at the bottom-right is a crisp shadow.
    ///  3. optional rim light: a thin light line just inside the shadow edge (very anime)
    ///  4. a hard-edged LIGHT highlight blob, top-left
    ///  5. stroke the ink outline
    static func cel(_ g: CGContext, _ path: CGPath, _ tone: Tone, r: CGFloat,
                    highlight hl: CGPoint = CGPoint(x: -0.35, y: -0.42),
                    shadow: CGFloat = 0.15, rim: Bool = false, line: CGFloat = 0.13) {
        g.saveGState()
        g.addPath(path); g.setFillColor(tone.dark.cgColor); g.fillPath()
        g.addPath(path); g.clip()
        var nudge = CGAffineTransform(translationX: -r * shadow, y: -r * shadow * 1.1)
        if let lit = path.copy(using: &nudge) {
            g.addPath(lit); g.setFillColor(tone.base.cgColor); g.fillPath()
        }
        if rim {
            // "even-odd" fill of (shape + slightly shifted shape) paints only where they DON'T overlap
            var small = CGAffineTransform(translationX: -r * 0.07, y: -r * 0.07)
            if let inner = path.copy(using: &small) {
                let ring = CGMutablePath()
                ring.addPath(path); ring.addPath(inner)
                g.addPath(ring)
                g.setFillColor(tone.light.withAlphaComponent(0.55).cgColor)
                g.fillPath(using: .evenOdd)
            }
        }
        g.translateBy(x: r * hl.x, y: r * hl.y)
        g.rotate(by: -0.6)
        g.setFillColor(tone.light.cgColor)
        g.fillEllipse(in: CGRect(x: -r * 0.22, y: -r * 0.12, width: r * 0.44, height: r * 0.24))
        g.restoreGState()

        g.addPath(path)
        g.setStrokeColor(Palette.ink.cgColor)
        g.setLineWidth(max(2, r * line))
        g.setLineJoin(.round)
        g.strokePath()
    }

    // MARK: Treasures

    /// The radius treasures are drawn at. Sprites are scaled to fit the board cells.
    static let itemR: CGFloat = 60
    static let itemSide: CGFloat = itemR * 2.4

    static let itemTextures: [SKTexture] = Palette.items.indices.map { t in
        centered(CGSize(width: itemSide, height: itemSide)) { drawItem($0, t, itemR) }
    }
    static let gooTexture: SKTexture = centered(CGSize(width: itemSide, height: itemSide)) { drawGoo($0, itemR) }
    static let bombTexture: SKTexture = centered(CGSize(width: itemSide, height: itemSide)) { drawBomb($0, itemR) }
    static let keyTexture: SKTexture = centered(CGSize(width: itemSide, height: itemSide)) { drawKey($0, itemR) }
    static let rockTexture: SKTexture = centered(CGSize(width: itemSide, height: itemSide)) { drawRock($0, itemR) }

    static func drawItem(_ g: CGContext, _ t: Int, _ r: CGFloat) {
        let tone = Palette.items[t]
        switch t {
        case 0: // POTION: round flask + neck + cork
            let R = r * 0.72, cy = r * 0.2, n = r * 0.26, phi = asin(n / R)
            let flask = CGMutablePath()
            flask.move(to: CGPoint(x: -n, y: -r * 0.78))
            // the long way round the bottom: angle DEcreases, so clockwise: true
            flask.addArc(center: CGPoint(x: 0, y: cy), radius: R,
                         startAngle: -.pi / 2 - phi, endAngle: -.pi / 2 + phi, clockwise: true)
            flask.addLine(to: CGPoint(x: n, y: -r * 0.78))
            flask.closeSubpath()
            cel(g, flask, tone, r: r, highlight: CGPoint(x: -0.3, y: -0.05))
            cel(g, roundRect(-n * 1.15, -r * 1.02, n * 2.3, r * 0.3, r * 0.08), Palette.cork, r: r * 0.5)

        case 1: // GEM: cut diamond with facet lines
            cel(g, poly(r, [(-0.45, -0.68), (0.45, -0.68), (0.85, -0.12), (0, 0.86), (-0.85, -0.12)]), tone, r: r)
            let facets = shape(r) { p in
                p.move(-0.85, -0.12); p.line(0.85, -0.12)
                p.move(-0.45, -0.68); p.line(-0.22, -0.12); p.line(0, 0.86)
                p.move(0.45, -0.68); p.line(0.22, -0.12); p.line(0, 0.86)
            }
            g.addPath(facets)
            g.setStrokeColor(Palette.ink.withAlphaComponent(0.55).cgColor)
            g.setLineWidth(r * 0.07); g.strokePath()

        case 2: // SLIME: blob with a tiny face
            let blob = shape(r) { p in
                p.move(-0.86, 0.62)
                p.curve(-0.92, -0.3, -0.3, -0.5, 0, -0.86)
                p.curve(0.3, -0.5, 0.92, -0.3, 0.86, 0.62)
                p.quad(0, 0.82, -0.86, 0.62)
                p.close()
            }
            cel(g, blob, tone, r: r, highlight: CGPoint(x: -0.3, y: -0.2))
            littleFace(g, r, y: r * 0.12)

        case 3: // COIN: disc, inner ring, star
            cel(g, ellipse(0, 0, r * 0.8, r * 0.8), tone, r: r)
            g.addPath(ellipse(0, 0, r * 0.54, r * 0.54))
            g.setStrokeColor(Palette.ink.withAlphaComponent(0.5).cgColor)
            g.setLineWidth(r * 0.07); g.strokePath()
            g.addPath(star(r * 0.32)); g.setFillColor(tone.light.cgColor); g.fillPath()
            g.addPath(star(r * 0.32)); g.setStrokeColor(Palette.ink.cgColor); g.strokePath()

        case 5: // MOON: a deep open bite makes it readable even as a black silhouette.
            let moon = shape(r) { p in
                p.move(0.32, -0.94)
                p.curve(-1.08, -1.07, -1.36, 0.77, -0.12, 0.94)
                p.curve(0.42, 1.02, 0.85, 0.70, 0.96, 0.22)
                p.curve(0.12, 0.59, -0.46, -0.36, 0.32, -0.94)
                p.close()
            }
            g.setLineJoin(.round)
            cel(g, moon, tone, r: r, highlight: CGPoint(x: -0.55, y: -0.32), rim: true)
            g.translateBy(x: r * 0.52, y: -r * 0.35)
            cel(g, star(r * 0.29, inner: 0.54), Palette.gold, r: r * 0.36)

        default: // MUSHROOM: stem + spotted cap
            cel(g, roundRect(-0.3 * r, -0.1 * r, 0.6 * r, 0.9 * r, 0.18 * r), Palette.stem, r: r * 0.6)
            let cap = shape(r) { p in
                p.move(-0.92, 0.12)
                p.curve(-0.92, -0.95, 0.92, -0.95, 0.92, 0.12)
                p.quad(0, 0.32, -0.92, 0.12)
                p.close()
            }
            cel(g, cap, tone, r: r, highlight: CGPoint(x: -0.35, y: -0.35))
            g.setFillColor(UIColor.white.cgColor)
            for (sx, sy, sr) in [(-0.42, -0.18, 0.14), (0.12, -0.45, 0.12), (0.5, -0.12, 0.1)] as [(CGFloat, CGFloat, CGFloat)] {
                g.fillEllipse(in: CGRect(x: (sx - sr) * r, y: (sy - sr) * r, width: sr * 2 * r, height: sr * 2 * r))
            }
        }
    }

    /// Dot eyes + smile for the slime treasure
    private static func littleFace(_ g: CGContext, _ r: CGFloat, y: CGFloat) {
        g.setFillColor(Palette.ink.cgColor)
        for sx: CGFloat in [-1, 1] {
            g.fillEllipse(in: CGRect(x: sx * r * 0.27 - r * 0.1, y: y - r * 0.14, width: r * 0.2, height: r * 0.28))
        }
        g.setFillColor(UIColor.white.cgColor)
        for sx: CGFloat in [-1, 1] {
            g.fillEllipse(in: CGRect(x: sx * r * 0.27 - r * 0.07, y: y - r * 0.09, width: r * 0.08, height: r * 0.08))
        }
        g.addArc(center: CGPoint(x: 0, y: y + r * 0.12), radius: r * 0.14, startAngle: 0.2, endAngle: .pi - 0.2, clockwise: false)
        g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(r * 0.07); g.setLineCap(.round); g.strokePath()
    }

    /// Rubble the boss drops: a lumpy 8-sided rock (fixed radii so every rock matches)
    static func drawRock(_ g: CGContext, _ r: CGFloat) {
        let radii: [CGFloat] = [0.82, 0.7, 0.86, 0.72, 0.8, 0.66, 0.84, 0.74]
        let pts = radii.enumerated().map { i, k -> (CGFloat, CGFloat) in
            let a = CGFloat(i) / CGFloat(radii.count) * 2 * .pi
            return (cos(a) * k, sin(a) * k)
        }
        cel(g, poly(r, pts), Palette.stone, r: r)
        let crack = shape(r) { p in
            p.move(-0.1, -0.6); p.line(0.05, -0.2); p.line(-0.15, 0.15)
            p.move(0.05, -0.2); p.line(0.4, -0.05)
        }
        g.addPath(crack); g.setStrokeColor(Palette.ink.cgColor)
        g.setLineWidth(r * 0.08); g.setLineCap(.round); g.strokePath()
    }

    /// Slime boss goo: a glossy, see-through green blob with drips that sits on top of a treasure
    static func drawGoo(_ g: CGContext, _ r: CGFloat) {
        let blob = shape(r) { p in
            p.move(-0.9, 0.1)
            p.curve(-0.95, -0.7, -0.3, -0.95, 0.1, -0.9)
            p.curve(0.8, -0.95, 1.0, -0.2, 0.9, 0.3)
            p.curve(0.95, 0.65, 0.55, 0.7, 0.45, 0.62)
            p.curve(0.42, 1.0, 0.18, 1.0, 0.15, 0.7)
            p.curve(-0.2, 0.8, -0.35, 0.85, -0.45, 0.65)
            p.curve(-0.8, 0.7, -0.95, 0.4, -0.9, 0.1)
            p.close()
        }
        g.saveGState()
        g.setAlpha(0.88)                       // you can still see what's underneath
        cel(g, blob, Palette.goo, r: r, highlight: CGPoint(x: -0.4, y: -0.45))
        g.restoreGState()
    }

    /// The power-up: a big golden key (y is down in drawing space), tilted a little so it reads as "a key"
    static func drawKey(_ g: CGContext, _ r: CGFloat) {
        g.saveGState()
        g.rotate(by: -0.5)
        g.translateBy(x: 0, y: r * 0.05)
        // shaft + two teeth as one chunky outline
        let shaft = poly(r, [(-0.15, -0.3), (0.15, -0.3), (0.15, 0.3), (0.5, 0.3), (0.5, 0.55), (0.15, 0.55),
                             (0.15, 0.7), (0.42, 0.7), (0.42, 0.95), (-0.15, 0.95)])
        cel(g, shaft, Palette.gold, r: r, highlight: CGPoint(x: -0.05, y: 0.1))
        // big round bow with a hole in the middle
        cel(g, ellipse(0, -0.62 * r, r * 0.55, r * 0.55), Palette.gold, r: r)
        g.setFillColor(Palette.ink.cgColor)
        g.fillEllipse(in: CGRect(x: -r * 0.22, y: -r * 0.84, width: r * 0.44, height: r * 0.44))
        g.restoreGState()
    }

    /// The power-up: a friendly round bomb with a fizzing fuse (y is down in drawing space)
    static func drawBomb(_ g: CGContext, _ r: CGFloat) {
        // fuse first, so the body overlaps its base
        let fuse = shape(r) { p in p.move(0.08, -0.5); p.curve(0.18, -0.78, 0.4, -0.7, 0.46, -0.9) }
        g.addPath(fuse); g.setStrokeColor(Palette.ink.cgColor)
        g.setLineWidth(r * 0.2); g.setLineCap(.round); g.strokePath()
        g.addPath(fuse); g.setStrokeColor(Palette.cork.base.cgColor)
        g.setLineWidth(r * 0.1); g.strokePath()

        let body = Tone(0x5b5370, 0x2b2436, 0xb7aed0)
        cel(g, ellipse(0, r * 0.12, r * 0.7, r * 0.7), body, r: r, highlight: CGPoint(x: -0.3, y: -0.2))
        cel(g, roundRect(-r * 0.2, -r * 0.62, r * 0.4, r * 0.24, r * 0.06), Palette.stone, r: r * 0.4)
        littleFace(g, r, y: r * 0.22)

        // the spark: a gold star with a hot white middle
        g.saveGState()
        g.translateBy(x: r * 0.46, y: -r * 0.92)
        g.addPath(star(r * 0.3)); g.setFillColor(Palette.gold.base.cgColor); g.fillPath()
        g.addPath(star(r * 0.3)); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(r * 0.06); g.setLineJoin(.round); g.strokePath()
        g.addPath(star(r * 0.14)); g.setFillColor(UIColor.white.cgColor); g.fillPath()
        g.restoreGState()
    }

    // MARK: Small bits

    /// White star with an ink outline. Particles tint it to any colour (white turns into the colour).
    static let starTexture: SKTexture = centered(CGSize(width: 40, height: 40)) { g in
        g.addPath(star(16)); g.setFillColor(UIColor.white.cgColor); g.fillPath()
        g.addPath(star(16)); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(3); g.setLineJoin(.round); g.strokePath()
    }

    static let heartPath: CGPath = shape(22) { p in
        p.move(0, 0.7)
        p.curve(-1.2, -0.1, -0.5, -0.95, 0, -0.35)
        p.curve(0.5, -0.95, 1.2, -0.1, 0, 0.7)
        p.close()
    }
    /// Full red heart (one chunk of the monster's health)
    static let heartTexture: SKTexture = centered(CGSize(width: 60, height: 60)) { g in
        cel(g, heartPath, Palette.items[0], r: 22, highlight: CGPoint(x: -0.3, y: -0.3))
    }
    /// Empty heart: dark socket with the same ink outline, shown when the red drains away
    static let emptyHeartTexture: SKTexture = centered(CGSize(width: 60, height: 60)) { g in
        g.addPath(heartPath); g.setFillColor(UIColor(hex: 0x3b2f48).cgColor); g.fillPath()
        g.addPath(heartPath); g.setStrokeColor(Palette.ink.cgColor)
        g.setLineWidth(max(2, 22 * 0.13)); g.setLineJoin(.round); g.strokePath()
    }

    /// Text with a thick ink outline, in the rounded system font
    static func label(_ text: String, size: CGFloat, fill: UIColor, outline: CGFloat = 6) -> SKTexture {
        let font = UIFont.systemFont(ofSize: size, weight: .black).rounded
        let textSize = (text as NSString).size(withAttributes: [.font: font])
        let pad = outline * 2
        let canvas = CGSize(width: ceil(textSize.width + pad * 2), height: ceil(textSize.height + pad * 2))
        return texture(canvas) { _ in
            let at = CGPoint(x: pad, y: pad)
            // strokeWidth is a % of the font size; positive = outline only. The stroke is centred
            // on the letter edge, so double it to get `outline` points showing outside.
            (text as NSString).draw(at: at, withAttributes: [
                .font: font, .strokeColor: Palette.ink, .strokeWidth: outline * 2 / size * 100,
            ])
            (text as NSString).draw(at: at, withAttributes: [.font: font, .foregroundColor: fill])
        }
    }

    // MARK: Scenery

    /// Wall the size of the screen in the style of a world (drawn once per screen size and world).
    /// Every world uses the same block grid; the theme changes block shape, colours and decoration.
    static func bricks(_ size: CGSize, world: World = .dungeon) -> SKTexture {
        let th = world.theme
        return texture(size) { g in
            g.setFillColor(th.mortar.cgColor)
            g.fill(CGRect(origin: .zero, size: size))
            let bh = max(30, min(size.width, size.height) / 12), bw = bh * th.brickAspect
            var seed: UInt32 = 7                                  // fixed seed = same wall every time
            func rnd() -> Int { seed = (seed &* 9301 &+ 49297) % 233280; return Int(seed) }
            var y: CGFloat = 0, row = 0
            while y < size.height {
                var x: CGFloat = row % 2 == 1 ? -bw / 2 : 0
                while x < size.width {
                    let block = CGRect(x: x + 3, y: y + 3, width: bw - 6, height: bh - 6)
                    g.setFillColor(th.blocks[rnd() % th.blocks.count].cgColor)
                    // ice blocks and basalt get rounder corners so they don't look like the stone wall
                    if th.pattern == .iceBlocks || th.pattern == .basalt {
                        g.addPath(roundRect(block.minX, block.minY, block.width, block.height, bh * 0.16)); g.fillPath()
                    } else {
                        g.fill(block)
                    }
                    g.setFillColor(UIColor(white: 1, alpha: th.pattern == .iceBlocks ? 0.14 : 0.07).cgColor)   // lit top edge
                    g.fill(CGRect(x: x + 3, y: y + 3, width: bw - 6, height: 4))
                    g.setFillColor(UIColor(white: 0, alpha: 0.28).cgColor)            // shadowed bottom edge
                    g.fill(CGRect(x: x + 3, y: y + bh - 9, width: bw - 6, height: 6))
                    decorate(g, th, block, roll: rnd())
                    x += bw
                }
                y += bh; row += 1
            }
            // dark vignette around the edges
            let colors = [UIColor.clear.cgColor, UIColor(white: 0, alpha: 0.6).cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                let c = CGPoint(x: size.width / 2, y: size.height * 0.45)
                g.drawRadialGradient(grad, startCenter: c, startRadius: min(size.width, size.height) * 0.2,
                                     endCenter: c, endRadius: max(size.width, size.height) * 0.8,
                                     options: [.drawsAfterEndLocation])
            }
        }
    }

    /// The little extra on each block that tells the worlds apart. `roll` is a random number so
    /// only some blocks get one (the wall would look busy if every block had it).
    private static func decorate(_ g: CGContext, _ th: WorldTheme, _ b: CGRect, roll: Int) {
        switch th.pattern {
        case .bricks:
            break
        case .mossy:
            // a lumpy green cap of moss on the top edge of about half the blocks
            guard roll % 2 == 0 else { return }
            let w = b.width * (0.35 + CGFloat(roll % 5) * 0.08), x0 = b.minX + CGFloat(roll % 7) / 7 * (b.width - w)
            g.setFillColor(th.accent.withAlphaComponent(0.85).cgColor)
            for i in 0..<3 {
                let r = b.height * (0.2 - CGFloat(i % 2) * 0.05)
                g.fillEllipse(in: CGRect(x: x0 + w * CGFloat(i) / 3, y: b.minY - r * 0.4, width: w / 2, height: r * 1.6))
            }
            g.setFillColor(UIColor(white: 1, alpha: 0.18).cgColor)
            g.fillEllipse(in: CGRect(x: x0 + w * 0.2, y: b.minY + 1, width: w * 0.2, height: 3))
        case .iceBlocks:
            // a slanted white shine stripe, like light on glass
            g.setFillColor(th.accent.withAlphaComponent(0.22).cgColor)
            let sx = b.minX + b.width * (0.2 + CGFloat(roll % 4) * 0.12)
            g.addPath(poly(1, [(sx, b.minY + 6), (sx + 9, b.minY + 6), (sx + 9 - b.height * 0.35, b.maxY - 8),
                               (sx - b.height * 0.35, b.maxY - 8)]))
            g.fillPath()
        case .basalt:
            // a hot ember speck on some blocks; the mortar between the blocks is the lava itself
            guard roll % 3 == 0 else { return }
            g.setFillColor(th.accent.withAlphaComponent(0.8).cgColor)
            let r = b.height * 0.05
            g.fillEllipse(in: CGRect(x: b.minX + b.width * (0.2 + CGFloat(roll % 6) * 0.1), y: b.midY, width: r * 2, height: r * 2))
        }
    }

    /// Stone slab under the board, with a dark socket for every dot
    static func boardSlab(side: CGFloat, cell: CGFloat, pad: CGFloat, n: Int, world: World = .dungeon) -> SKTexture {
        let th = world.theme
        return texture(CGSize(width: side, height: side)) { g in
            let box = roundRect(2.5, 2.5, side - 5, side - 5, cell * 0.32)
            g.addPath(box); g.setFillColor(th.slab.cgColor); g.fillPath()
            g.setFillColor(UIColor(white: 1, alpha: 0.08).cgColor)
            // A fine brass inlay ties the board to the trim on the castle window.
            let edge = cell * 0.103
            let rail = roundRect(edge, edge, side - 2*edge, side - 2*edge, cell * 0.26)
            g.addPath(rail); g.setStrokeColor(Palette.gold.dark.cgColor)
            g.setLineWidth(cell * 0.055); g.strokePath()
            g.addPath(rail); g.setStrokeColor(Palette.gold.light.cgColor)
            g.setLineWidth(cell * 0.016); g.strokePath()
            for x in [edge*2, side-edge*2] {
                for y in [edge*2, side-edge*2] {
                    g.saveGState()
                    g.translateBy(x: x, y: y)
                    cel(g, star(cell * 0.15, inner: 0.58), Palette.gold, r: cell * 0.15)
                    g.restoreGState()
                }
            }
            g.setFillColor(UIColor(white: 0, alpha: 0.28).cgColor)
            for c in 0..<n {
                for r in 0..<n {
                    let x = pad + cell * (CGFloat(c) + 0.5), y = pad + cell * (CGFloat(r) + 0.5)
                    let well = CGRect(x: x - cell * 0.41, y: y - cell * 0.41, width: cell * 0.82, height: cell * 0.82)
                    g.setFillColor(th.accent.withAlphaComponent(0.22).cgColor)
                    g.fillEllipse(in: well.offsetBy(dx: 0, dy: cell * 0.025))
                    g.setFillColor(th.socket.withAlphaComponent(0.67).cgColor)
                    g.fillEllipse(in: well)
                }
            }
            g.addPath(box); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(5); g.strokePath()
        }
    }

    // Torch pieces, drawn at size `torchS` and scaled in the scene
    static let torchS: CGFloat = 40

    /// Wooden handle. Its top centre is the sprite's anchor.
    static let torchStick: SKTexture = texture(CGSize(width: torchS, height: torchS * 1.4)) { g in
        g.translateBy(x: torchS / 2, y: torchS * 0.1)
        cel(g, poly(torchS, [(-0.35, 0), (0.35, 0), (0.15, 1.2), (-0.15, 1.2)]), Palette.wood, r: torchS)
    }
    static let torchStickAnchor = CGPoint(x: 0.5, y: 1 - 0.1 / 1.4)

    /// Flame (outer + inner colour from the world). Its bottom centre is the anchor, so it flickers upward.
    private static var flameCache: [World: SKTexture] = [:]
    static func flame(_ world: World) -> SKTexture {
        if let t = flameCache[world] { return t }
        let th = world.theme
        let t = texture(CGSize(width: torchS * 1.6, height: torchS * 1.8)) { g in
            g.translateBy(x: torchS * 0.8, y: torchS * 1.65)
            func flamePath(_ k: CGFloat) -> CGPath {
                shape(torchS * k) { p in
                    p.move(0, -1.5); p.curve(0.7, -0.6, 0.5, 0, 0, 0); p.curve(-0.5, 0, -0.7, -0.6, 0, -1.5); p.close()
                }
            }
            g.addPath(flamePath(1)); g.setFillColor(th.flameOuter.cgColor); g.fillPath()
            g.addPath(flamePath(1)); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(torchS * 0.12); g.strokePath()
            g.addPath(flamePath(0.6)); g.setFillColor(th.flameInner.cgColor); g.fillPath()
        }
        flameCache[world] = t
        return t
    }
    static let flameAnchor = CGPoint(x: 0.5, y: 1 - 1.65 / 1.8)

    /// Soft glow in the world's light colour (the only gradient in the game — it's light, not a surface)
    private static var glowCache: [World: SKTexture] = [:]
    static func glow(_ world: World) -> SKTexture {
        if let t = glowCache[world] { return t }
        let t = centered(CGSize(width: torchS * 10, height: torchS * 10)) { g in
            let c = world.theme.glow
            let colors = [c.withAlphaComponent(0.4).cgColor, c.withAlphaComponent(0).cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                g.drawRadialGradient(grad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: torchS * 5, options: [])
            }
        }
        glowCache[world] = t
        return t
    }

    // MARK: Boss bits

    /// Speech bubble (tail at bottom-left) for the boss's weakness
    static func bubble(_ r: CGFloat) -> SKTexture {
        centered(CGSize(width: r * 2.9, height: r * 2.7)) { g in
            let p = CGMutablePath()
            p.addEllipse(in: CGRect(x: -r * 1.2, y: -r, width: r * 2.4, height: r * 2))
            p.move(to: CGPoint(x: -r * 0.7, y: r * 0.6))
            p.addLine(to: CGPoint(x: -r * 1.25, y: r * 1.15))
            p.addLine(to: CGPoint(x: -r * 0.25, y: r * 0.9))
            g.addPath(p); g.setFillColor(UIColor.white.cgColor); g.fillPath()
            g.addPath(p); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(4); g.setLineJoin(.round); g.strokePath()
        }
    }

    /// Two arrows pointing opposite ways (the "trade places" picture the boss's scramble warning uses): blue, ink-outlined.
    /// `w` is the whole picture's width.
    static func swapArrows(_ w: CGFloat) -> SKTexture {
        let h = w * 0.62
        return centered(CGSize(width: w + 8, height: h + 8)) { g in
            func arrow(pointingRight right: Bool, y: CGFloat) -> CGPath {
                let hw = w / 2, t = h * 0.13, head = h * 0.27           // half-width, half the shaft thickness, half the head height
                let k: CGFloat = right ? 1 : -1                          // mirror for the arrow pointing left
                let pts: [(CGFloat, CGFloat)] = [(-hw, -t), (hw * 0.2, -t), (hw * 0.2, -head), (hw, 0), (hw * 0.2, head), (hw * 0.2, t), (-hw, t)]
                let p = CGMutablePath()
                for (i, q) in pts.enumerated() {
                    let pt = CGPoint(x: q.0 * k, y: q.1 + y)
                    i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                }
                p.closeSubpath()
                return p
            }
            for (right, y) in [(true, -h * 0.24), (false, h * 0.24)] {
                cel(g, arrow(pointingRight: right, y: y), Palette.scarf, r: w * 0.4, highlight: CGPoint(x: -0.3, y: -0.3), line: 0.09)
            }
        }
    }

    /// A green plus sign (the boss's heal warning sits next to a heart).
    static func plusSign(_ s: CGFloat) -> SKTexture {
        centered(CGSize(width: s + 8, height: s + 8)) { g in
            let t = s * 0.17
            let p = CGMutablePath()
            p.addRect(CGRect(x: -s / 2, y: -t, width: s, height: t * 2))
            p.addRect(CGRect(x: -t, y: -s / 2, width: t * 2, height: s))
            cel(g, p, Palette.items[2], r: s * 0.6, highlight: CGPoint(x: -0.3, y: -0.3), line: 0.14)
        }
    }

    static let crownPath: CGPath = poly(MonsterArt.S, [(-0.42, 0.06), (-0.48, -0.38), (-0.22, -0.14), (0, -0.48),
                                                      (0.22, -0.14), (0.48, -0.38), (0.42, 0.06)])
    /// Golden crown with three ruby dots (bosses wear it; you win it from the chest)
    /// The canvas is taller than the crown (1.0 S, drawn around the middle) so the pixel and voxel styles have
    /// spare room above the spikes for their chunky edges and cube tops.
    static let crown: SKTexture = centered(CGSize(width: MonsterArt.S * 1.2, height: MonsterArt.S * 1.0)) { g in
        let S = MonsterArt.S
        g.translateBy(x: 0, y: S * 0.12)
        cel(g, crownPath, Palette.gold, r: S * 0.5)
        g.setFillColor(Palette.items[0].base.cgColor); g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(S * 0.04)
        for gx: CGFloat in [-0.24, 0, 0.24] {
            let dot = ellipse(gx * S, -0.05 * S, 0.06 * S, 0.06 * S)
            g.addPath(dot); g.fillPath(); g.addPath(dot); g.strokePath()
        }
    }

    // Treasure chest parts share one frame (2.2S x 2.0S, origin in the middle) so they line up
    static let chestSize = CGSize(width: MonsterArt.S * 2.2, height: MonsterArt.S * 2.0)
    static let chestBase: SKTexture = centered(chestSize) { g in
        let S = MonsterArt.S
        cel(g, roundRect(-0.85 * S, -0.1 * S, 1.7 * S, 0.7 * S, 0.1 * S), Palette.wood, r: S)
    }
    static let chestLock: SKTexture = centered(chestSize) { g in
        let S = MonsterArt.S
        cel(g, roundRect(-0.14 * S, -0.18 * S, 0.28 * S, 0.32 * S, 0.06 * S), Palette.gold, r: S * 0.4)
    }
    static let chestLid: SKTexture = centered(chestSize) { g in
        let S = MonsterArt.S
        g.translateBy(x: 0, y: -0.1 * S)              // the hinge
        cel(g, shape(S) { p in p.move(-0.85, 0); p.curve(-0.85, -0.6, 0.85, -0.6, 0.85, 0); p.close() }, Palette.wood, r: S)
    }
    /// The lid spins around its hinge, 0.1S above the frame's middle
    static let chestLidAnchor = CGPoint(x: 0.5, y: 0.5 + 0.1 / 2.0)
}

extension UIFont {
    /// The friendly rounded version of the system font (SF Pro Rounded)
    var rounded: UIFont {
        guard let d = fontDescriptor.withDesign(.rounded) else { return self }
        return UIFont(descriptor: d, size: pointSize)
    }
}
