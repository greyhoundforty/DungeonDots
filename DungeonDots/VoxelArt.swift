//  VoxelArt.swift
//  Gives a pixel-art texture little 3D cubes, the Minecraft way (with a bevel on every block).
//
//  Every fat pixel becomes the FRONT face of a cube. We add a lighter TOP face above a cell
//  when nothing is on top of it, and a darker RIGHT face beside it when nothing is to its right,
//  both pushed up and to the right by `depth` (an "oblique" view). Because the front faces
//  stay exactly where they were, the flat eyes and mouth drawn over the body still line up.

import UIKit
import SpriteKit

enum VoxelArt {
    /// Add cube faces to `pixelTex` (which must already be blocky pixel art on the `cell` grid).
    /// Same size out as in; the original pixels are untouched. `depth` is in points: keep it a
    /// little under `cell` so the cubes stay chunky and inside the texture's empty margin.
    static func extrude(_ pixelTex: SKTexture, cell: CGFloat, depth: CGFloat) -> SKTexture {
        let size = pixelTex.size()
        let cg = pixelTex.cgImage()
        let gw = max(1, Int((size.width / cell).rounded())), gh = max(1, Int((size.height / cell).rounded()))
        let cw = size.width / CGFloat(gw), ch = size.height / CGFloat(gh)      // one cell, in points

        // Read the image's pixels so we can ask "what colour is cell (i, j)?" (nil = empty).
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return pixelTex }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        func color(_ i: Int, _ j: Int) -> UIColor? {
            guard i >= 0, j >= 0, i < gw, j < gh else { return nil }
            // sample the middle of the cell; row 0 of the buffer is the top of the image
            let px = min(w - 1, Int((CGFloat(i) + 0.5) * CGFloat(w) / CGFloat(gw)))
            let py = min(h - 1, Int((CGFloat(j) + 0.5) * CGFloat(h) / CGFloat(gh)))
            let o = (py * w + px) * 4
            guard data[o + 3] > 127 else { return nil }
            return UIColor(red: CGFloat(data[o]) / 255, green: CGFloat(data[o + 1]) / 255,
                           blue: CGFloat(data[o + 2]) / 255, alpha: 1)
        }

        let image = UIGraphicsImageRenderer(size: size).image { r in
            let g = r.cgContext
            g.setShouldAntialias(false)          // hard edges, and no hairline gaps between neighbouring faces
            // 1. the top and right faces first...
            for j in 0..<gh {
                for i in 0..<gw {
                    guard let c = color(i, j) else { continue }
                    let x = CGFloat(i) * cw, y = CGFloat(j) * ch      // top-left of the front face (y grows downward)
                    if color(i, j - 1) == nil {                        // open to the sky: a lit top face
                        g.setFillColor(c.tinted(0.55).cgColor)
                        g.addLines(between: [CGPoint(x: x, y: y), CGPoint(x: x + cw, y: y),
                                             CGPoint(x: x + cw + depth, y: y - depth), CGPoint(x: x + depth, y: y - depth)])
                        g.fillPath()
                    }
                    if color(i + 1, j) == nil {                        // open on the right: a shaded side face
                        g.setFillColor(c.scaled(0.5).cgColor)
                        g.addLines(between: [CGPoint(x: x + cw, y: y), CGPoint(x: x + cw, y: y + ch),
                                             CGPoint(x: x + cw + depth, y: y + ch - depth), CGPoint(x: x + cw + depth, y: y - depth)])
                        g.fillPath()
                    }
                }
            }
            // 2. ...then the original picture on top, so every front face is exactly as it was
            g.interpolationQuality = .none
            UIImage(cgImage: cg).draw(in: CGRect(origin: .zero, size: size))
            // 3. a bevel on every front face: a light strip along its top and left edges and a dark one
            //    along its bottom and right edges. This is what makes each fat pixel read as a separate
            //    little block instead of one flat sprite. Only the cell's own edges change, so the
            //    silhouette and each cell's middle colour stay exactly as they were.
            let t = max(1, cell * 0.2)                  // strip thickness in points
            for j in 0..<gh {
                for i in 0..<gw {
                    guard let c = color(i, j) else { continue }
                    let x = CGFloat(i) * cw, y = CGFloat(j) * ch
                    g.setFillColor(c.tinted(0.3).cgColor)
                    g.fill(CGRect(x: x, y: y, width: cw, height: t))                    // top
                    g.fill(CGRect(x: x, y: y + t, width: t, height: ch - t))            // left
                    g.setFillColor(c.scaled(0.75).cgColor)
                    g.fill(CGRect(x: x + t, y: y + ch - t, width: cw - t, height: t))   // bottom
                    g.fill(CGRect(x: x + cw - t, y: y + t, width: t, height: ch - 2 * t))   // right
                }
            }
        }
        let out = SKTexture(image: image)
        out.filteringMode = .nearest
        return out
    }
}
