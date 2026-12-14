//  PixelArt.swift
//  Turns any smooth cel texture into chunky early-NES pixel art.
//
//  The trick: shrink the picture to a coarse grid, snap every cell to the nearest colour in a
//  tiny palette, make edges fully solid or fully clear (no half-see-through anti-aliasing: that
//  is what makes it look like a real sprite), then scale back up with no smoothing so each
//  cell is a hard square. The result has the SAME point size as the input, so sprites, eye
//  masks and the hit-flash overlay all keep working without changes.

import UIKit
import SpriteKit

enum PixelArt {
    /// One fat pixel, in design units. S/20 = 5 units, so a monster body is about 40 pixels across.
    static let cell: CGFloat = MonsterArt.S / 20

    /// The colours a monster's parts may use. Everything is snapped to the nearest of these.
    /// Built from the monster's own `Tone` plus the shared face/plaster/crown colours, so a part
    /// like the iris keeps its identity. (Up to 32: the NES allowed a few colours per sprite,
    /// but our parts are separate sprites that each use only a handful of these.)
    static func palette(for m: MonsterSpec) -> [UIColor] {
        var p: [UIColor] = [m.tone.dark, m.tone.base, m.tone.light, Palette.ink, UIColor.white,
                            m.iris, m.iris.scaled(0.55), m.iris.tinted(0.45),
                            UIColor(hex: 0xff7aa2), UIColor(hex: 0xd63c64),     // blush
                            UIColor(hex: 0x6a1a35), UIColor(hex: 0xff7c9c),     // open mouth + tongue
                            UIColor(hex: 0xc2bde0)]                              // eye-white lid shade
        for t in [Palette.gold, Palette.sweat, Palette.items[0]] { p.append(t.base) }   // crown, tears, ruby
        p += [Palette.gold.dark, Palette.gold.light, Palette.sweat.dark, Palette.sweat.light]
        p += [UIColor(hex: 0xf2c59a), UIColor(hex: 0xc9915f), UIColor(hex: 0xffe6cc)]   // plaster
        p.append(m.tone.dark.scaled(0.7))                                                 // the wings' darkest tone
        if m.horns { p += [Palette.horn.base, Palette.horn.dark, Palette.horn.light] }
        return p
    }

    /// Gear (helmets, capes, ...) is the same picture on every monster, so it snaps to its own small palette rather than the
    /// monster's: otherwise a blue scarf would be pulled towards Boo's pale blues and look different on each one.
    static let gearPalette: [UIColor] = {
        var p: [UIColor] = [Palette.ink, UIColor.white]
        for set in Palette.gearTones {
            for t in [set.metal, set.trim, set.wood, set.cloth, set.cape] { p += [t.base, t.dark, t.light] }
        }
        return p
    }()

    /// Convert `tex` (see file comment). Same size out as in.
    static func convert(_ tex: SKTexture, palette: [UIColor]) -> SKTexture {
        let size = tex.size()
        let cg = tex.cgImage()
        // Grid size: how many fat pixels fit across and down.
        let gw = max(1, Int((size.width / cell).rounded())), gh = max(1, Int((size.height / cell).rounded()))
        let space = CGColorSpaceCreateDeviceRGB()

        // 1. Shrink. High-quality smoothing AVERAGES each block of the original, which keeps thin
        //    ink outlines from vanishing the way plain "pick one pixel" sampling would.
        var buf = [UInt8](repeating: 0, count: gw * gh * 4)
        guard let ctx = CGContext(data: &buf, width: gw, height: gh, bitsPerComponent: 8, bytesPerRow: gw * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return tex }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: gw, height: gh))

        // 2. Snap each cell: solid or clear, and the nearest palette colour.
        let rgb = palette.map(rgb255)
        for i in stride(from: 0, to: buf.count, by: 4) {
            let a = Int(buf[i + 3])
            // A cell counts as solid from about 16% coverage, not 50%: 2-point mouth and eye strokes only cover
            // 20-40% of a 5-point cell, and at 50% they would vanish. (Body edges grow by under half a cell.)
            guard a >= 40 else { buf[i] = 0; buf[i + 1] = 0; buf[i + 2] = 0; buf[i + 3] = 0; continue }
            // the buffer is premultiplied by alpha: divide it back out to get the true colour
            let c = (0..<3).map { min(255, Int(buf[i + $0]) * 255 / a) }
            var best = 0, bestD = Int.max
            for (n, p) in rgb.enumerated() {
                let d = zip(c, p).reduce(0) { $0 + ($1.0 - $1.1) * ($1.0 - $1.1) }   // squared RGB distance
                if d < bestD { bestD = d; best = n }
            }
            buf[i] = UInt8(rgb[best][0]); buf[i + 1] = UInt8(rgb[best][1]); buf[i + 2] = UInt8(rgb[best][2]); buf[i + 3] = 255
        }
        guard let small = ctx.makeImage() else { return tex }

        // 3. Blow back up to the original size with NO smoothing: every cell becomes a hard square.
        let big = UIGraphicsImageRenderer(size: size).image { r in
            r.cgContext.interpolationQuality = .none
            UIImage(cgImage: small).draw(in: CGRect(origin: .zero, size: size))
        }
        let out = SKTexture(image: big)
        out.filteringMode = .nearest
        return out
    }

    private static func rgb255(_ c: UIColor) -> [Int] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return [Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded())]
    }
}
