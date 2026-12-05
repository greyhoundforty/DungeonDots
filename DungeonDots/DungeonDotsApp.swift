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
                        // The board is drag-to-play, so VoiceOver can't play it; at least say what it is and how the monster is doing.
                        .accessibilityLabel("Dungeon Dots game board")
                        .accessibilityValue(state.healthSummary)
                        // When the room is cleared the whole scene (dots included) goes hazy and grey
                        // so the dungeon map can pop in front of it in full colour.
                        .blur(radius: state.screen == .won ? 7 : 0)
                        .saturation(state.screen == .won ? 0.15 : 1)
                        .brightness(state.screen == .won ? -0.04 : 0)
                        .animation(.easeInOut(duration: 0.7), value: state.screen)
                }
                HUDView(state: state)
                if state.screen == .start {
                    CardView(state: state) { scene?.startLevel(resume: true) }
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
                if state.screen == .won {
                    // After a room is cleared the dungeon map replaces the old "Next room" card
                    MapView(state: state, bossEvery: scene?.bossEvery ?? 4) { scene?.startLevel() }
                        .transition(.opacity.animation(.easeOut(duration: 0.5).delay(0.45)))   // after the haze has set in
                }
                if state.showBook {
                    StickerBookView(state: state)
                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                }
                if state.showSettings {
                    // Jumping to a room (or resetting to room 1) starts that room straight away
                    SettingsView(state: state) { room in
                        state.level = room
                        state.showSettings = false
                        scene?.startLevel()
                    }
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.35), value: state.screen)
            .animation(.spring(duration: 0.35), value: state.showSettings)
            .animation(.spring(duration: 0.35), value: state.showBook)
            .onAppear {
                state.insets = geo.safeAreaInsets
                if scene == nil { scene = GameScene(state: state) }
                Synth.shared.startMusic()           // the background tune (the sound button and settings can silence it)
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
                    .opacity(state.screen == .won ? 0 : 1)   // the map shows its own title; two would overlap
                HStack {
                    if state.twoPlayer && state.screen == .playing {
                        TurnBadge(player: state.turns.current)
                    }
                    Spacer()
                    // Tap = mute. Hold for 2 seconds = parent settings. It's a plain view with two
                    // gestures rather than a Button, because a Button swallows the long press.
                    Image(systemName: state.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color(hex: 0xf6e7c1))
                        .frame(width: 48, height: 48)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x3b3048)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0x1a0f1f), lineWidth: 3))
                        .contentShape(RoundedRectangle(cornerRadius: 14))
                        .onTapGesture {
                            Synth.shared.wake()
                            state.muted.toggle()
                        }
                        .onLongPressGesture(minimumDuration: 2) {
                            Haptics.thump()
                            state.showSettings = true
                        }
                        .accessibilityElement()
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel(state.muted ? "Turn sound on" : "Turn sound off")
                        .accessibilityAction { state.muted.toggle() }
                        .accessibilityAction(named: "Parent settings") { state.showSettings = true }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            Spacer()
        }
    }
}

/// Whose go it is in two-player mode, shown with a colour and a picture (no reading needed): player one is an
/// orange flame, player two a blue drop. It pops each time the turn changes.
struct TurnBadge: View {
    let player: Int

    var body: some View {
        let colour = player == 0 ? Color(hex: 0xff8a2a) : Color(hex: 0x3f8cff)
        Image(systemName: player == 0 ? "flame.fill" : "drop.fill")
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(RoundedRectangle(cornerRadius: 14).fill(colour))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0x1a0f1f), lineWidth: 3))
            .id(player)                                          // a new view per player, so it pops in
            .transition(.scale(scale: 0.4).combined(with: .opacity))
            .animation(.spring(duration: 0.3, bounce: 0.5), value: player)
            .accessibilityElement()
            .accessibilityLabel(player == 0 ? "Player one's turn" : "Player two's turn")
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
        // The 8 ink copies would make VoiceOver read the text 9 times: read it once, as a heading.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Parchment card (start screen / room cleared)

struct CardView: View {
    @Bindable var state: GameState
    let onGo: () -> Void
    private let ink = Color(hex: 0x1a0f1f)

    /// Is the room this card starts a light-puzzle boss? Then the card shows how that puzzle is played. (This card
    /// only appears on the start screen; after a win the map is shown instead.)
    private var lightBossNext: Bool { LightHintPlan.applies(toRoom: state.level, bossEvery: GameScene.bossEvery) }
    /// The start card says "connect matching treasures" and "make a square", which is wrong for the light
    /// puzzle, so for a light boss it gets text that fits.
    private var lightIntro: Bool { lightBossNext }

    /// The card's contents (title, text, Play button, style picker).
    private var content: some View {
        VStack(spacing: 12) {
            Text(state.cardTitle)
                .font(.system(size: 44, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: 0xc2410c))
                .accessibilityAddTraits(.isHeader)
            Text(lightIntro ? "Connect each light to its twin. Every line zaps the monster!" : state.cardBody)
                .font(.system(size: 19, weight: .bold, design: .rounded))
            if lightBossNext {
                LightHintView()          // a finger drags a line from one light to its twin
            }
            if !lightIntro {
                Text(state.cardNote)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .opacity(0.75)
            }
            Button {
                Synth.shared.wake()
                onGo()
            } label: {
                Text(state.buttonText)
            }
            .buttonStyle(ChunkyButtonStyle())
            .padding(.top, 6)
            MonsterStylePicker(state: state)        // pick how the monsters look (applies from the next one)
                .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(ink)
        .padding(26)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            // On a short screen (a phone on its side) the taller card wouldn't fit: ViewThatFits then falls
            // back to a scrolling copy so the Play button can always be reached.
            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }.scrollBounceBehavior(.basedOnSize)
            }
            .frame(maxWidth: 400)
            .background(
                RoundedRectangle(cornerRadius: 26)
                    .fill(Color(hex: 0xf6e7c1))
                    .overlay(RoundedRectangle(cornerRadius: 26).stroke(ink, lineWidth: 5))
                    .background(RoundedRectangle(cornerRadius: 26).fill(ink).offset(y: 10))   // hard cel shadow
            )
            .padding(24)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)       // VoiceOver stays on the card until it's dismissed
        }
    }
}

// MARK: - Parent settings (long-press the sound button for 2 seconds)

struct SettingsView: View {
    @Bindable var state: GameState
    /// Start this room now (also used for "start again", which is room 1)
    let onJump: (Int) -> Void
    @State private var room = 1
    @State private var confirmReset = false
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("For grown-ups")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0xc2410c))
                    .accessibilityAddTraits(.isHeader)

                Toggle("Sound", isOn: Binding(get: { !state.muted }, set: { state.muted = !$0 }))
                Toggle("Music", isOn: $state.music)
                Toggle("Buzzing (iPhone)", isOn: $state.haptics)
                Toggle("Two players (take turns)", isOn: $state.twoPlayer)

                Divider().overlay(ink.opacity(0.4))

                HStack {
                    Text("Jump to room")
                    Spacer()
                    Stepper("\(room)", value: $room, in: 1...max(room, state.level + 20))
                        .labelsHidden()
                    Text("\(room)")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .frame(minWidth: 36)
                }
                Button("Go to room \(room)") { onJump(room) }
                    .buttonStyle(ChunkyButtonStyle())
                    .padding(.top, 2)

                Button("Reset progress to room 1") { confirmReset = true }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .underline()
                    .frame(minHeight: 44)
                    .confirmationDialog("Start again from room 1?", isPresented: $confirmReset, titleVisibility: .visible) {
                        Button("Reset progress", role: .destructive) { onJump(1) }
                        Button("Keep playing", role: .cancel) { }
                    }

                Button("Close") { state.showSettings = false }
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .frame(minHeight: 44)
            }
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .tint(Color(hex: 0xff8a2a))
            .foregroundStyle(ink)
            .padding(26)
            .frame(maxWidth: 420)
            .background(
                RoundedRectangle(cornerRadius: 26)
                    .fill(Color(hex: 0xf6e7c1))
                    .overlay(RoundedRectangle(cornerRadius: 26).stroke(ink, lineWidth: 5))
                    .background(RoundedRectangle(cornerRadius: 26).fill(ink).offset(y: 10))
            )
            .padding(24)
        }
        .onAppear { room = state.level }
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
