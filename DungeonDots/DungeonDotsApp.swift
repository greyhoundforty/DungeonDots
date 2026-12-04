//  DungeonDotsApp.swift
//  The app shell, in SwiftUI: the SpriteKit game fills the screen, and the title,
//  sound button and parchment cards float on top of it.

import SwiftUI
import SpriteKit

@main
struct DungeonDotsApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct ContentView: View {
    @State private var state = GameState()
    @State private var scene: GameScene?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(hex: 0x17111f).ignoresSafeArea()
                if let scene {
                    // 60fps is plenty for this game and saves battery on 120Hz iPads
                    SpriteView(scene: scene, preferredFramesPerSecond: 60)
                        .ignoresSafeArea()
                }
                HUDView(state: state)
                if state.screen != .playing {
                    CardView(state: state) { scene?.startLevel() }
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.35), value: state.screen)
            .onAppear {
                state.insets = geo.safeAreaInsets
                if scene == nil { scene = GameScene(state: state) }
            }
            .onChange(of: geo.safeAreaInsets) { _, newInsets in
                state.insets = newInsets        // e.g. iPad rotated
                scene?.layout()
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)      // dim the home bar so it's not a target
        .defersSystemGestures(on: .all)         // edge swipes need a second swipe — fewer accidental exits
    }
}

// MARK: - Title + sound button

struct HUDView: View {
    @Bindable var state: GameState

    var body: some View {
        VStack {
            ZStack {
                OutlinedText(text: state.title, size: 28,
                             color: state.bossRoom ? Color(hex: 0xff9f8a) : Color(hex: 0xffe2a8))
                    .padding(.horizontal, 64)        // keep clear of the sound button
                HStack {
                    Spacer()
                    Button {
                        Synth.shared.wake()
                        state.muted.toggle()
                    } label: {
                        Image(systemName: state.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Color(hex: 0xf6e7c1))
                            .frame(width: 48, height: 48)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x3b3048)))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0x1a0f1f), lineWidth: 3))
                    }
                    .accessibilityLabel(state.muted ? "Turn sound on" : "Turn sound off")
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            Spacer()
        }
    }
}

/// Chunky text with an ink outline: 8 ink copies nudged around, then the colour on top
struct OutlinedText: View {
    let text: String
    let size: CGFloat
    let color: Color

    var body: some View {
        let font = Font.system(size: size, weight: .black, design: .rounded)
        let w: CGFloat = 2.5
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let a = Double(i) / 8 * 2 * .pi
                Text(text).font(font).foregroundStyle(Color(hex: 0x1a0f1f))
                    .offset(x: cos(a) * w, y: sin(a) * w)
            }
            Text(text).font(font).foregroundStyle(color)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

// MARK: - Parchment card (start screen / room cleared)

struct CardView: View {
    @Bindable var state: GameState
    let onGo: () -> Void
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            VStack(spacing: 12) {
                Text(state.cardTitle)
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0xc2410c))
                Text(state.cardBody)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                Text(state.cardNote)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .opacity(0.75)
                Button {
                    Synth.shared.wake()
                    onGo()
                } label: {
                    Text(state.buttonText)
                }
                .buttonStyle(ChunkyButtonStyle())
                .padding(.top, 6)
                if state.showReset {
                    Button("Start again from room 1") {
                        state.level = 1
                        onGo()
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .underline()
                    .frame(minHeight: 44)
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .padding(26)
            .frame(maxWidth: 400)
            .background(
                RoundedRectangle(cornerRadius: 26)
                    .fill(Color(hex: 0xf6e7c1))
                    .overlay(RoundedRectangle(cornerRadius: 26).stroke(ink, lineWidth: 5))
                    .background(RoundedRectangle(cornerRadius: 26).fill(ink).offset(y: 10))   // hard cel shadow
            )
            .padding(24)
        }
    }
}

/// Big orange button that squishes down when pressed
struct ChunkyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let ink = Color(hex: 0x1a0f1f)
        let pressed = configuration.isPressed
        configuration.label
            .font(.system(size: 26, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 34)
            .frame(minHeight: 60)
            .background(
                RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xff8a2a))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(ink, lineWidth: 4))
            )
            .background(RoundedRectangle(cornerRadius: 18).fill(ink).offset(y: pressed ? 2 : 6))
            .offset(y: pressed ? 4 : 0)
            .animation(.easeOut(duration: 0.08), value: pressed)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255)
    }
}
