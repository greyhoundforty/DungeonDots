//  MapView.swift
//  The dungeon map shown between rooms: a winding path of doors, one per room.
//  Beaten rooms show a star (a crown for bosses), the next room glows and is the only door
//  you can tap, and rooms further on are dark. No reading needed: it's all pictures.

import SwiftUI
import SpriteKit

struct MapView: View {
    @Bindable var state: GameState
    let bossEvery: Int
    let onPlay: () -> Void

    private let rowH: CGFloat = 112
    private let ink = Color(hex: 0x1a0f1f)

    /// How many doors to show: everything he has beaten, the current room, and a few ahead
    private var lastRoom: Int { state.level + 5 }

    var body: some View {
        ZStack {
            Color.black.opacity(0.12).ignoresSafeArea()   // light dim: the hazy scene behind is already blurred and grey
            VStack(spacing: 6) {
                ZStack {
                    OutlinedText(text: state.cardTitle, size: 34, color: Color(hex: 0xffe2a8))
                        .padding(.horizontal, 64)
                    HStack {
                        // opens the sticker book (the sound button sits at the other end of this row)
                        Button { Synth.shared.wake(); state.showBook = true } label: {
                            Image(systemName: "book.closed.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Color(hex: 0xf6e7c1))
                                .frame(width: 48, height: 48)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x3b3048)))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(ink, lineWidth: 3))
                        }
                        .accessibilityLabel("Sticker book")
                        Spacer()
                    }
                }
                .padding(.top, 8)
                if let id = state.newSticker {
                    NewStickerPop(id: id, style: state.monsterStyle) { state.showBook = true }
                }
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        // Top of the screen = furthest room, so you climb UP the dungeon
                        VStack(spacing: 0) {
                            ForEach((1...lastRoom).reversed(), id: \.self) { room in
                                row(room).id(room)
                            }
                        }
                        .background(PathShape(rows: lastRoom, rowH: rowH)
                            .stroke(Color(hex: 0xf6e7c1).opacity(0.55),
                                    style: StrokeStyle(lineWidth: 8, lineCap: .round, dash: [2, 16])))
                    }
                    .onAppear { proxy.scrollTo(state.level, anchor: .center) }
                }
            }
            .padding(.horizontal, 24)
        }
    }

    /// Sideways wiggle for each room, so the path winds like a snake
    static func wiggle(_ room: Int) -> CGFloat { CGFloat(sin(Double(room) * 1.1)) * 70 }

    private func row(_ room: Int) -> some View {
        let boss = room % bossEvery == 0
        let beaten = room < state.level
        let current = room == state.level
        return Door(room: room, boss: boss, beaten: beaten, current: current) {
            Synth.shared.wake()
            state.newSticker = nil
            onPlay()
        }
        .offset(x: MapView.wiggle(room))
        .frame(maxWidth: .infinity)
        .frame(height: rowH)
    }
}

/// The dotted trail joining the doors, drawn behind them
private struct PathShape: Shape {
    let rows: Int
    let rowH: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        for room in 1...rows {
            // room 1 is at the bottom, so its row index counted from the top is rows - room
            let pt = CGPoint(x: rect.midX + MapView.wiggle(room), y: CGFloat(rows - room) * rowH + rowH / 2)
            room == 1 ? p.move(to: pt) : p.addLine(to: pt)
        }
        return p
    }
}

/// One arched dungeon door
private struct Door: View {
    let room: Int
    let boss: Bool
    let beaten: Bool
    let current: Bool
    let onTap: () -> Void
    @State private var glow = false
    private let ink = Color(hex: 0x1a0f1f)

    private var wood: Color {
        if beaten { return Color(hex: 0x6b5d7a) }
        if current { return boss ? Color(hex: 0xd63a3a) : Color(hex: 0xff8a2a) }
        return Color(hex: 0x3b3048)
    }

    var body: some View {
        Button(action: onTap) {
            ZStack {
                UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34)
                    .fill(wood)
                    .overlay(UnevenRoundedRectangle(topLeadingRadius: 34, topTrailingRadius: 34).stroke(ink, lineWidth: 4))
                    .frame(width: 68, height: 86)
                    .shadow(color: current ? Color(hex: 0xffc832) : .clear, radius: glow ? 20 : 8)
                symbol
            }
            .overlay(alignment: .bottom) {
                // small room number for the grown-up reading along
                Text("\(room)")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0xf6e7c1))
                    .offset(y: 4)
            }
            .scaleEffect(current ? 1.12 : 1)
        }
        .allowsHitTesting(current)      // not .disabled: that would fade the locked doors
        .buttonStyle(.plain)
        .accessibilityLabel(current ? "Play room \(room)" : beaten ? "Room \(room), beaten" : "Room \(room), locked")
        .onAppear {
            guard current else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { glow = true }
        }
    }

    @ViewBuilder private var symbol: some View {
        if beaten && boss {
            Image(uiImage: UIImage(cgImage: Art.crown.cgImage())).resizable().scaledToFit().frame(width: 50)
        } else if beaten {
            Image(systemName: "star.fill").font(.system(size: 26)).foregroundStyle(Color(hex: 0xffc832))
        } else if boss {
            Image(systemName: "flame.fill").font(.system(size: 26)).foregroundStyle(Color(hex: 0xf6e7c1))
                .opacity(current ? 1 : 0.5)
        } else if current {
            Image(systemName: "play.fill").font(.system(size: 26)).foregroundStyle(.white)
        } else {
            Image(systemName: "lock.fill").font(.system(size: 20)).foregroundStyle(Color(hex: 0xf6e7c1)).opacity(0.4)
        }
    }
}

/// "You found a sticker!" bounces in under the title; tap it to open the book
private struct NewStickerPop: View {
    let id: Int
    var style = MonsterStyle.cel
    let onTap: () -> Void
    @State private var shown = false

    var body: some View {
        Button(action: onTap) {
            StickerTile(id: id, found: true, glow: true, style: style)
                .frame(width: 92, height: 92)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 26, weight: .black))
                        .foregroundStyle(Color(hex: 0xffc832))
                        .offset(x: 10, y: -10)
                }
        }
        .buttonStyle(.plain)
        .scaleEffect(shown ? 1 : 0.1)
        .rotationEffect(.degrees(shown ? -4 : 20))
        .onAppear {
            // wait for the map to fade in (see ContentView), then pop
            withAnimation(.spring(response: 0.5, dampingFraction: 0.45).delay(0.9)) { shown = true }
        }
        .accessibilityLabel("New sticker, open the sticker book")
    }
}
