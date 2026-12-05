//  MonsterStylePicker.swift
//  The picture-only chooser on the start card: three buttons, each showing the same monster
//  (Gloop) drawn in one style. No words, so a 5-year-old can pick; VoiceOver gets labels.

import SwiftUI
import SpriteKit

/// A "photo" of the animated monster puppet in a given style, drawn once and kept.
enum StyleThumb {
    private static var cache: [String: UIImage] = [:]

    static func image(spec: MonsterSpec, style: MonsterStyle) -> UIImage? {
        let key = "\(spec.name)|\(style.rawValue)"
        if let hit = cache[key] { return hit }
        let node = MonsterNode(spec: spec, style: style)
        // crop to the monster itself so it fills the little button instead of floating in a big empty frame
        guard let cg = SKView().texture(from: node, crop: node.calculateAccumulatedFrame())?.cgImage() else { return nil }
        let image = UIImage(cgImage: cg)
        cache[key] = image
        return image
    }
}

struct MonsterStylePicker: View {
    @Bindable var state: GameState
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        HStack(spacing: 14) {
            ForEach(MonsterStyle.allCases, id: \.self) { style in
                let chosen = state.monsterStyle == style
                Button {
                    state.monsterStyle = style
                    Synth.shared.wake()
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(chosen ? Color(hex: 0xfff6dc) : Color(hex: 0x1a0f1f).opacity(0.08))
                        if let img = StyleThumb.image(spec: MonsterSpec.all[0], style: style) {
                            Image(uiImage: img).resizable().scaledToFit().padding(6)
                        }
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(chosen ? Color(hex: 0xff8a2a) : ink.opacity(0.35), lineWidth: chosen ? 5 : 2)
                    }
                    .frame(width: 84, height: 84)      // comfortably over the 60 pt touch minimum
                }
                .buttonStyle(.plain)
                .accessibilityLabel(style.accessibilityName)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
    }
}
