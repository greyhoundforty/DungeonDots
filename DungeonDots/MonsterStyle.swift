//  MonsterStyle.swift
//  Which art style the monsters are drawn in: the normal cel-shaded cartoon, chunky
//  early-NES pixel art, or little voxel blocks. The kids pick it from the start card.
//
//  How it works (see docs/superpowers/specs/2026-12-05-monster-art-style-design.md):
//  the cel art in `MonsterArt` stays the one source of truth. The other styles are
//  post-processes of those textures, so every monster, face and damage stage follows
//  the style automatically.

import Foundation
import SpriteKit

enum MonsterStyle: String, CaseIterable {
    case cel, pixel, voxel

    /// UserDefaults key the choice is saved under.
    static let defaultsKey = "dd-monsterstyle"

    /// Read the saved style. Missing, or a value we don't know (say an older/newer
    /// build saved one that no longer exists), means the default cel look rather than a crash.
    static func load(_ defaults: UserDefaults = .standard) -> MonsterStyle {
        defaults.string(forKey: defaultsKey).flatMap(MonsterStyle.init(rawValue:)) ?? .cel
    }

    /// Remember this style for next launch.
    func save(_ defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }

    /// What VoiceOver says for the picker button (the picker itself shows only pictures).
    var accessibilityName: String {
        switch self {
        case .cel: return "Cartoon"
        case .pixel: return "Pixels"
        case .voxel: return "Blocks"
        }
    }

    /// Converted textures, kept so a style switch (or a new room with the same monster) doesn't
    /// redo the work. Key: monster name | style | part. Only touched from the main thread.
    private static var cache: [String: SKTexture] = [:]
    /// The parts that get cube faces in the voxel style.
    private static let cubed: Set<String> = ["body", "wing", "ahoge", "crown"]

    /// Restyle one cel texture `tex` that belongs to monster part `part` ("body", "face", ...).
    /// `part` must be unique per distinct picture of that monster (eyes include their size).
    /// Cel returns the input untouched, so the default look is exactly the original art.
    func apply(_ tex: SKTexture, spec: MonsterSpec, part: String) -> SKTexture {
        if self == .cel { return tex }
        // The soft floor shadow is 35%-opaque black: hard-edged pixels would erase it, so leave it smooth.
        if part == "shadow" { return tex }
        let key = "\(spec.name)|\(rawValue)|\(part)"
        if let hit = Self.cache[key] { return hit }
        let palette = part.hasPrefix("gear.") ? PixelArt.gearPalette : PixelArt.palette(for: spec)
        var out = PixelArt.convert(tex, palette: palette)
        // Voxel = the pixel picture plus cubes, but only on the parts that make the silhouette. The
        // face parts sit flat on the cubes' front faces, so they stay plain pixels.
        if self == .voxel && Self.cubed.contains(part) {
            out = VoxelArt.extrude(out, cell: PixelArt.cell, depth: PixelArt.cell * 0.9)
        }
        Self.cache[key] = out
        return out
    }
}
