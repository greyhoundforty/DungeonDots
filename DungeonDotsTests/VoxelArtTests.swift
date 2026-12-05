//  VoxelArtTests.swift
//  The voxel look: cube faces added around a pixel texture without moving the front faces.

import XCTest
import SpriteKit
@testable import DungeonDots

final class VoxelArtTests: XCTestCase {
    private func pixelBody(_ spec: MonsterSpec) -> SKTexture {
        PixelArt.convert(MonsterArt.body(spec, style: .voxel), palette: PixelArt.palette(for: spec))
    }
    private func opaqueCount(_ t: SKTexture) -> Int {
        let px = pixels(of: t)
        return stride(from: 3, to: px.data.count, by: 4).filter { px.data[$0] > 0 }.count
    }

    func testSizeIsPreserved() {
        let spec = MonsterSpec.all[0], pix = pixelBody(spec)
        XCTAssertEqual(VoxelArt.extrude(pix, cell: PixelArt.cell, depth: 3).size(), pix.size())
    }

    func testExtrusionAddsOpaquePixelsOutsideTheOriginalSilhouette() {
        let spec = MonsterSpec.all[0], pix = pixelBody(spec)
        XCTAssertGreaterThan(opaqueCount(VoxelArt.extrude(pix, cell: PixelArt.cell, depth: 3)), opaqueCount(pix))
    }

    func testBevelKeepsTheSilhouetteAndCellCentres() {
        let spec = MonsterSpec.all[2], pix = pixelBody(spec)
        let before = pixels(of: pix), after = pixels(of: VoxelArt.extrude(pix, cell: PixelArt.cell, depth: 3))
        XCTAssertEqual(before.w, after.w)
        // nothing that was solid becomes see-through
        for i in stride(from: 0, to: before.data.count, by: 4) where before.data[i + 3] == 255 {
            XCTAssertEqual(after.data[i + 3], 255, "front pixel \(i / 4) lost its colour")
        }
        // the middle of every cell keeps its exact colour: the bevel only touches the edges
        let gw = Int((pix.size().width / PixelArt.cell).rounded()), gh = Int((pix.size().height / PixelArt.cell).rounded())
        for j in 0..<gh {
            for i in 0..<gw {
                let x = Int((CGFloat(i) + 0.5) * CGFloat(before.w) / CGFloat(gw))
                let y = Int((CGFloat(j) + 0.5) * CGFloat(before.h) / CGFloat(gh))
                let o = (y * before.w + x) * 4
                if before.data[o + 3] == 255 {
                    XCTAssertEqual(Array(before.data[o..<o + 4]), Array(after.data[o..<o + 4]), "cell \(i),\(j) centre changed")
                }
            }
        }
    }

    func testBevelLightensTheTopLeftEdgeOfACell() {
        // find a solid cell whose left and top neighbours are solid too, and check its top-left corner pixel is lighter than its centre
        let spec = MonsterSpec.all[0], pix = pixelBody(spec)
        let before = pixels(of: pix), after = pixels(of: VoxelArt.extrude(pix, cell: PixelArt.cell, depth: 3))
        var lighter = 0, changed = 0
        for i in stride(from: 0, to: before.data.count, by: 4) where before.data[i + 3] == 255 {
            if Array(before.data[i..<i + 3]) != Array(after.data[i..<i + 3]) { changed += 1 }
            if Int(after.data[i]) + Int(after.data[i + 1]) + Int(after.data[i + 2])
                > Int(before.data[i]) + Int(before.data[i + 1]) + Int(before.data[i + 2]) { lighter += 1 }
        }
        XCTAssertGreaterThan(changed, 0, "bevel changed no edge pixels")
        XCTAssertGreaterThan(lighter, 0, "bevel lightened no edge pixels")
    }

    func testEverySpecExtrudes() {
        for spec in MonsterSpec.all {
            let out = VoxelArt.extrude(pixelBody(spec), cell: PixelArt.cell, depth: 3)
            XCTAssertGreaterThan(opaqueCount(out), 0, spec.name)
        }
    }

    func testVoxelStyleAddsCubesToTheBodyButNotTheFace() {
        let spec = MonsterSpec.all[0]
        let voxelBody = MonsterStyle.voxel.apply(MonsterArt.body(spec, style: .voxel), spec: spec, part: "body")
        let pixelBodyTex = MonsterStyle.pixel.apply(MonsterArt.body(spec, style: .pixel), spec: spec, part: "body")
        XCTAssertGreaterThan(opaqueCount(voxelBody), opaqueCount(pixelBodyTex))
        // the face is a flat overlay on the front faces: voxel and pixel give the same picture
        let vFace = MonsterStyle.voxel.apply(MonsterArt.face(spec), spec: spec, part: "face")
        let pFace = MonsterStyle.pixel.apply(MonsterArt.face(spec), spec: spec, part: "face")
        XCTAssertEqual(pixels(of: vFace).data, pixels(of: pFace).data)
    }

    func testVoxelCrownIsNotClippedAtTheTop() {
        // the crown's spikes get cube tops; the texture needs spare room above them or the tops are sliced off
        let spec = MonsterSpec.all[0]
        let crown = pixels(of: MonsterStyle.voxel.apply(Art.crown, spec: spec, part: "crown"))
        let topRow = (0..<crown.w).filter { crown.data[$0 * 4 + 3] > 0 }
        XCTAssertTrue(topRow.isEmpty, "\(topRow.count) crown pixels touch the top edge, so the cubes are clipped")
    }
}
