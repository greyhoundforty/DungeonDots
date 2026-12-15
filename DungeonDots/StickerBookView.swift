//  StickerBookView.swift
//  The sticker book: a grid of every sticker. Found ones are in full colour, the rest are
//  dark outlines waiting to be found. No reading needed, it's all pictures.

import SwiftUI
import SpriteKit

/// Turns the game's drawn art into SwiftUI images (drawn once, then kept)
enum StickerArt {
    /// Cached per (sticker, style): monster stickers are photos of the puppet, so they change with the art style.
    private static var cache: [String: UIImage] = [:]

    static func image(for id: Int, style: MonsterStyle = .cel) -> UIImage? {
        let key = "\(id)|\(style.rawValue)"
        if let hit = cache[key] { return hit }
        let texture: SKTexture?
        if let item = StickerBook.treasureIndex(id) {
            texture = Art.itemTextures[item]
        } else if let (monster, outfit) = StickerBook.outfitParts(of: id) {
            // The same photo, but of the monster wearing that outfit
            var spec = MonsterSpec.all[monster]
            spec.gear = MonsterGear.outfits[outfit]
            texture = SKView().texture(from: MonsterNode(spec: spec, style: style))
        } else {
            // A little photo of the animated monster puppet (wings, ahoge and all)
            let spec = MonsterSpec.all[id - StickerBook.firstPortrait]
            texture = SKView().texture(from: MonsterNode(spec: spec, style: style))
        }
        guard let cg = texture?.cgImage() else { return nil }
        let image = UIImage(cgImage: cg)
        cache[key] = image
        return image
    }

    static func name(for id: Int) -> String {
        if let item = StickerBook.treasureIndex(id) { return item == 5 ? "Moon" : "Treasure \(item + 1)" }
        if let (monster, outfit) = StickerBook.outfitParts(of: id) {
            return "\(MonsterSpec.all[monster].name) in its \(MonsterGear.outfitNames[outfit]) outfit"
        }
        return MonsterSpec.all[id - StickerBook.firstPortrait].name
    }
}

/// One square in the book (or the "new sticker" pop on the map)
struct StickerTile: View {
    let id: Int
    let found: Bool
    var glow = false
    var style = MonsterStyle.cel       // which art style the monster stickers are shown in
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18)
                .fill(found ? Color(hex: 0xfff6dc) : Color(hex: 0x1a0f1f).opacity(0.12))
            if found {
                RoundedRectangle(cornerRadius: 18).stroke(ink, lineWidth: 3)
            } else {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(ink.opacity(0.35), style: StrokeStyle(lineWidth: 3, dash: [7, 6]))
            }
            if let image = StickerArt.image(for: id, style: style) {
                Image(uiImage: image)
                    .resizable().scaledToFit()
                    .padding(12)
                    // not found yet = a flat dark silhouette
                    .colorMultiply(found ? .white : .black)
                    .opacity(found ? 1 : 0.25)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .shadow(color: glow ? Color(hex: 0xffc832) : .clear, radius: 14)
        .accessibilityLabel(found ? StickerArt.name(for: id) : "Sticker not found yet")
    }
}

struct StickerBookView: View {
    @Bindable var state: GameState
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("Sticker book")
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0xc2410c))
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(StickerBook.displayOrder, id: \.self) { id in
                            StickerTile(id: id, found: state.stickers.has(id), glow: id == state.newSticker, style: state.monsterStyle)
                        }
                    }
                    .padding(8)
                }
                Button("Back") { state.showBook = false }
                    .buttonStyle(ChunkyButtonStyle())
                    .padding(.top, 4)
            }
            .foregroundStyle(ink)
            .padding(24)
            .frame(maxWidth: 460, maxHeight: 780)
            .background(
                RoundedRectangle(cornerRadius: 26)
                    .fill(Color(hex: 0xf6e7c1))
                    .overlay(RoundedRectangle(cornerRadius: 26).stroke(ink, lineWidth: 5))
                    .background(RoundedRectangle(cornerRadius: 26).fill(ink).offset(y: 10))
            )
            .padding(24)
        }
    }
}
