import SpriteKit

extension Palette {
    /// Zenith, horizon, far peaks and the castle silhouette in each world.
    static let skies = [
        [0x201443, 0xb068b5, 0x644287, 0x332454],
        [0x102d46, 0x66e4bb, 0x268b87, 0x164357],
        [0x152c68, 0x94eaff, 0x528bce, 0x274477],
        [0x42183f, 0xffae55, 0xb14453, 0x62223b]
    ].map { $0.map { UIColor(hex: $0) } }
}

extension Art {
    /// A tiny five-pointed friend. Round ink joins keep the tips soft at phone size.
    static let friend = centered(CGSize(width: 110, height: 110)) { g in
        g.setLineJoin(.round)
        cel(g, star(50, inner: 0.61), Palette.gold, r: 48, rim: true)
        for x: CGFloat in [-12,12] {
            g.setFillColor(Palette.ink.cgColor)
            g.fillEllipse(in: CGRect(x: x-4, y: -8, width: 8, height: 14))
            g.setFillColor(UIColor.white.cgColor)
            g.fillEllipse(in: CGRect(x: x-2, y: -6, width: 3, height: 4))
            g.setFillColor(Palette.items[0].base.cgColor)
            g.fillEllipse(in: CGRect(x: x*1.45-5, y: 7, width: 10, height: 5))
        }
        g.move(to: CGPoint(x: -5, y: 6))
        g.addQuadCurve(to: CGPoint(x: 5, y: 6), control: CGPoint(x: 0, y: 14))
        g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(3); g.strokePath()
    }

    /// Paint distant layers into one texture so the castle costs just one sprite per frame.
    static func lookout(_ world: World) -> SKTexture {
        let sky = Palette.skies[world.rawValue]
        return texture(CGSize(width: 400, height: 300)) { g in
            let ink = Palette.ink, gold = Palette.gold
            g.saveGState()
            g.clip(to: CGRect(x: 0, y: 0, width: 400, height: 280))
            let opening = roundRect(20, 20, 360, 380, 165)
            g.saveGState()
            g.addPath(opening); g.clip()
            let dusk = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                  colors: [sky[0].cgColor, sky[1].cgColor] as CFArray, locations: nil)!
            g.drawLinearGradient(dusk, start: .zero, end: CGPoint(x: 0, y: 228), options: .drawsAfterEndLocation)
            // A fixed star map avoids flicker when rotating the iPad.
            for i in 0..<71 {
                g.saveGState()
                g.translateBy(x: CGFloat(i*137%360+20), y: CGFloat(i*i*13%175+23))
                g.setFillColor(gold.light.withAlphaComponent(i%5 == 0 ? 1 : 0.55).cgColor)
                g.addPath(star(i%5 == 0 ? 4 : 1.6)); g.fillPath()
                g.restoreGState()
            }
            for r: CGFloat in [42,33,25] {
                g.setFillColor(gold.light.withAlphaComponent(r == 25 ? 1 : 0.16).cgColor)
                g.fillEllipse(in: CGRect(x: 113-r, y: 107-r, width: 2*r, height: 2*r))
            }
            for i in 0..<9 {
                let x = CGFloat(i*53-30), y = CGFloat(127+i*37%74)
                g.setFillColor(sky[2].cgColor)
                g.addPath(poly(1, [(x-108,280),(x,y),(x+108,280)])); g.fillPath()
                g.setFillColor(sky[3].withAlphaComponent(0.42).cgColor)
                g.addPath(poly(1, [(x-22,280),(x,y),(x+108,280)])); g.fillPath()
            }
            // Spires and little lit windows at both sides leave the monster's face clear.
            for (x,y): (CGFloat,CGFloat) in [(44,160),(78,190),(282,174),(316,127),(351,159)] {
                g.setFillColor(sky[3].cgColor)
                g.fill(CGRect(x: x-14,y: y,width: 28,height: 180))
                g.addPath(poly(1, [(x-20,y),(x,y-42),(x+20,y)])); g.fillPath()
                g.setFillColor(gold.light.cgColor)
                for dx: CGFloat in [-6,3] { g.fill(CGRect(x: x+dx,y: y+9,width: 4,height: 10)) }
            }
            g.setFillColor(sky[3].cgColor)
            g.fillEllipse(in: CGRect(x: -60,y: 212,width: 520,height: 180))
            g.restoreGState()
            for (width,color): (CGFloat,UIColor) in [(32,ink),(24,world.theme.blocks[0]),(14,gold.dark),(9,gold.base),(4,gold.light)] {
                g.addPath(opening); g.setStrokeColor(color.cgColor); g.setLineWidth(width); g.strokePath()
            }
            g.restoreGState()
            cel(g, roundRect(3,267,394,28,12), Palette.stone, r: 32)
            for x: CGFloat in [20,200,380] {
                let y: CGFloat = x == 200 ? 21 : 220
                cel(g, poly(1, [(x,y-19),(x+15,y),(x,y+19),(x-15,y)]), gold, r: 24)
            }
        }
    }
}
