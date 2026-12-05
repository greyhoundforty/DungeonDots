//  PixelArtTests.swift
//  The NES-style pixel conversion: same size, only palette colours, hard edges, blocky cells.

import XCTest
import SpriteKit
@testable import DungeonDots

/// Reads a texture's pixels as straight RGBA bytes (top row first).
func pixels(of tex: SKTexture) -> (w: Int, h: Int, data: [UInt8]) {
    let cg = tex.cgImage()
    let w = cg.width, h = cg.height
    var data = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (w, h, data)
}

final class PixelArtTests: XCTestCase {
    private let red = UIColor(hex: 0xff0000), blue = UIColor(hex: 0x0000ff)

    /// A soft-edged ball with a smooth gradient and an ink rim: lots of in-between colours and
    /// half-transparent edge pixels, exactly what the converter has to harden.
    private func softBall() -> SKTexture {
        Art.texture(CGSize(width: 100, height: 100)) { g in
            let colors = [UIColor.red.cgColor, UIColor.blue.cgColor] as CFArray
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            g.saveGState()
            g.addEllipse(in: CGRect(x: 10, y: 10, width: 80, height: 80)); g.clip()
            g.drawRadialGradient(grad, startCenter: CGPoint(x: 40, y: 40), startRadius: 0,
                                 endCenter: CGPoint(x: 50, y: 50), endRadius: 50, options: [])
            g.restoreGState()
            g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(4)
            g.strokeEllipse(in: CGRect(x: 10, y: 10, width: 80, height: 80))
        }
    }
    private var palette: [UIColor] { [red, blue, Palette.ink] }

    func testSizeIsPreserved() {
        let tex = softBall()
        XCTAssertEqual(PixelArt.convert(tex, palette: palette).size(), tex.size())
    }

    func testOnlyPaletteColoursAndBinaryAlpha() {
        let out = pixels(of: PixelArt.convert(softBall(), palette: palette))
        let allowed = palette.map { c -> [Int] in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            c.getRed(&r, green: &g, blue: &b, alpha: &a)
            return [Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded())]
        }
        var opaque = 0
        for i in stride(from: 0, to: out.data.count, by: 4) {
            let a = out.data[i + 3]
            XCTAssertTrue(a == 0 || a == 255, "alpha \(a) is neither clear nor solid")
            if a == 255 {
                opaque += 1
                let rgb = [Int(out.data[i]), Int(out.data[i + 1]), Int(out.data[i + 2])]
                XCTAssertTrue(allowed.contains { zip($0, rgb).allSatisfy { abs($0 - $1) <= 2 } },
                              "colour \(rgb) is not in the palette")
            }
        }
        XCTAssertGreaterThan(opaque, 0)
    }

    func testOutputIsBlocky() {
        let tex = softBall()
        let out = pixels(of: PixelArt.convert(tex, palette: palette))
        // one fat pixel is `cell` points wide; the image may be 1x, 2x or 3x
        let cellPx = Int((PixelArt.cell * CGFloat(out.w) / tex.size().width).rounded())
        XCTAssertGreaterThan(cellPx, 0)
        for by in stride(from: 0, to: out.h - cellPx + 1, by: cellPx) {
            for bx in stride(from: 0, to: out.w - cellPx + 1, by: cellPx) {
                let first = (by * out.w + bx) * 4
                for y in by..<by + cellPx {
                    for x in bx..<bx + cellPx {
                        let i = (y * out.w + x) * 4
                        XCTAssertEqual(Array(out.data[i..<i + 4]), Array(out.data[first..<first + 4]),
                                       "block at \(bx),\(by) is not one flat colour")
                    }
                }
            }
        }
    }

    func testPaletteIncludesToneInkAndWhite() {
        let spec = MonsterSpec.all[0]
        let p = PixelArt.palette(for: spec)
        for c in [spec.tone.dark, spec.tone.base, spec.tone.light, Palette.ink, .white] {
            XCTAssertTrue(p.contains(c), "palette is missing \(c)")
        }
    }

    func testEveryPaletteFitsTheCapAndHasTheWingShade() {
        for spec in MonsterSpec.all {
            let p = PixelArt.palette(for: spec)
            XCTAssertLessThanOrEqual(p.count, 32, spec.name)
            // the wing's darkest tone (see MonsterArt.wing) must survive snapping instead of collapsing into ink
            XCTAssertTrue(p.contains(spec.tone.dark.scaled(0.7)), "\(spec.name) is missing its wing shade")
        }
    }

    /// A 2-point ink line sitting exactly on the boundary between two grid rows covers only 1 point of
    /// each 5-point cell (20%). It still has to show up: the mouth and eye outlines are that thin.
    func testThinStrokeOnACellBoundaryStillShowsUp() {
        let line = Art.texture(CGSize(width: 100, height: 100)) { g in
            g.setStrokeColor(Palette.ink.cgColor); g.setLineWidth(2)
            g.move(to: CGPoint(x: 0, y: 50)); g.addLine(to: CGPoint(x: 100, y: 50)); g.strokePath()
        }
        let out = pixels(of: PixelArt.convert(line, palette: palette))
        var solid = 0
        for row in [9, 10] {                                  // the two grid rows either side of y = 50
            for col in 0..<20 {
                let x = Int((CGFloat(col) + 0.5) * CGFloat(out.w) / 20)
                let y = Int((CGFloat(row) + 0.5) * CGFloat(out.h) / 20)
                if out.data[(y * out.w + x) * 4 + 3] == 255 { solid += 1 }
            }
        }
        XCTAssertGreaterThanOrEqual(solid, 15, "the line broke up: only \(solid) of 20 columns survived")
    }

    func testEverySpecConverts() {
        for spec in MonsterSpec.all {
            let out = PixelArt.convert(MonsterArt.body(spec), palette: PixelArt.palette(for: spec))
            let px = pixels(of: out)
            XCTAssertGreaterThan(out.size().width, 0, spec.name)
            XCTAssertTrue(stride(from: 3, to: px.data.count, by: 4).contains { px.data[$0] == 255 }, spec.name)
        }
    }
}
