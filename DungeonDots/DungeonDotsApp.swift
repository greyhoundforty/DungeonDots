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
                if state.screen == .retry {
                    // The sound button stays above this layer, so a parent can
                    // still switch the limit off and continue the same attempt.
                    Color.black.opacity(0.48).ignoresSafeArea()
                    Button {
                        Synth.shared.note(5)
                        Haptics.pop()
                        scene?.startLevel(retry: true)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "arrow.clockwise.circle.fill")
                                .font(.system(size: 84, weight: .bold))
                            Text("Try again").font(.system(size: 26, weight: .black, design: .rounded))
                        }
                        .foregroundStyle(Color(hex: 0x291732))
                        .padding(.horizontal, 36).padding(.vertical, 24)
                        .background(Color(hex: 0xffda69), in: RoundedRectangle(cornerRadius: 32))
                        .overlay(RoundedRectangle(cornerRadius: 32).stroke(Color(hex: 0x1a0f1f), lineWidth: 5))
                    }
                    .accessibilityLabel("Try again")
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
                let budget = state.screen == .playing ? state.moveLimit : nil
                VStack(spacing: 1) {
                    OutlinedText(text: state.title, size: budget == nil ? 28 : 19,
                                 color: state.bossRoom ? Color(hex: 0xff9f8a) : Color(hex: 0xffe2a8))
                    if let budget { MoveMeter(budget: budget) }
                }
                .padding(.horizontal, 64)
                .opacity(state.screen == .won ? 0 : 1)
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

/// A shrinking gold trail shows how many turns are left without reading.
/// The number helps a parent count down alongside the child.
private struct MoveMeter: View {
    let budget: MoveLimit

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "hand.draw.fill")
            GeometryReader { geo in
                Capsule().fill(Color(hex: 0x604964))
                Capsule().fill(Color(hex: 0xffcd42))
                    .frame(width: geo.size.width * CGFloat(budget.left) / CGFloat(budget.total))
            }
            .frame(width: 82, height: 9)
            Text("\(budget.left)").monospacedDigit()
        }
        .font(.system(size: 15, weight: .heavy, design: .rounded))
        .foregroundStyle(Color(hex: 0xffefc6))
        .padding(.horizontal, 9).padding(.vertical, 2)
        .background(Color(hex: 0x1a0f1f), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Moves remaining")
        .accessibilityValue("\(budget.left)")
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
    /// Dad's boards found in Documents/Rooms. Read once when the card opens (not on every redraw).
    @State private var boards: [RoomLayouts.Entry] = []
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            // Three tries, roomiest first, and the first that fits the screen wins: the normal card, then a
            // tighter one (iPad on its side is only 744 pt tall), and only if even that is too tall a scrolling
            // copy, so Close and "Go to room" can always be reached. (The start card does the same.)
            ViewThatFits(in: .vertical) {
                content(spacing: 16, padding: 26)
                content(spacing: 5, padding: 14)
                ScrollView { content(spacing: 5, padding: 14) }.scrollBounceBehavior(.basedOnSize)
            }
            .frame(maxWidth: 420)
            .background(
                RoundedRectangle(cornerRadius: 26)
                    .fill(Color(hex: 0xf6e7c1))
                    .overlay(RoundedRectangle(cornerRadius: 26).stroke(ink, lineWidth: 5))
                    .background(RoundedRectangle(cornerRadius: 26).fill(ink).offset(y: 10))
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("settings-card")      // so a UI test can find the card and measure it
            .padding(24)
        }
        .onAppear {
            room = state.level
            boards = RoomLayouts.entries(from: RoomLayouts.folder, n: GameScene.boardSize).entries
        }
    }

    /// The card's contents. `spacing` and `padding` are the two things that shrink in the tighter versions.
    private func content(spacing: CGFloat, padding: CGFloat) -> some View {
        VStack(spacing: spacing) {
                Text("For grown-ups")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0xc2410c))
                    .accessibilityAddTraits(.isHeader)

                Toggle("Sound", isOn: Binding(get: { !state.muted }, set: { state.muted = !$0 }))
                Toggle("Music", isOn: $state.music)
                Toggle("Buzzing (iPhone)", isOn: $state.haptics)
                Toggle("Two players (take turns)", isOn: $state.twoPlayer)
                Toggle(isOn: $state.recovery) {
                    // (two lines allowed: on an iPhone the one-line version was cut off with "...")
                    Text("Monster heals if you're slow").lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Toggle(isOn: $state.bossHeal) {
                    Text("Bosses can heal a little").lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }

                Toggle(isOn: $state.moveLimitEnabled) {
                    Text("Move limit from room 13").lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }

                // Dad's boards (files in Documents/Rooms): tap one to switch it off or on
                if !boards.isEmpty {
                    BoardPickerRow(entries: boards, switches: $state.boardSwitches)
                }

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
            .padding(padding)
    }
}

// MARK: - Dad's boards in settings

/// A sideways row of little pictures, one per board. Tap a picture to switch that board off (it dims and
/// shows "Off") or back on. Switching off doesn't delete the file: the room just fills randomly again.
struct BoardPickerRow: View {
    let entries: [RoomLayouts.Entry]
    @Binding var switches: BoardSwitches
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Dad's boards").accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(entries, id: \.file) { entry in
                        tile(entry)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    /// Light-puzzle boss rooms ignore boards, so a board aimed at one would do nothing: say so instead of "Room 8".
    private func ignored(_ entry: RoomLayouts.Entry) -> Bool {
        FlowPuzzle.isLightBoss(room: entry.layout.room, bossEvery: GameScene.bossEvery)
    }

    private func caption(_ entry: RoomLayouts.Entry, on: Bool) -> String {
        if !on { return "Off" }
        return ignored(entry) ? "Not used" : "Room \(entry.layout.room)"
    }

    private func tile(_ entry: RoomLayouts.Entry) -> some View {
        let on = switches.isOn(entry.file)
        let name = entry.layout.name ?? entry.file
        return Button { switches.toggle(entry.file) } label: {
            VStack(spacing: 4) {
                BoardPreview(cells: entry.layout.preview(n: GameScene.boardSize))
                    .frame(width: 66, height: 66)
                Text(name).font(.system(size: 13, weight: .bold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.75)      // long names shrink instead of touching the border
                    .padding(.horizontal, 4)
                Text(caption(entry, on: on))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(on && !ignored(entry) ? ink.opacity(0.7) : Color(hex: 0xc2410c))
            }
            .frame(width: 84, height: 108)       // comfortably over the 44pt touch minimum
            .opacity(on ? 1 : 0.45)
            .background(RoundedRectangle(cornerRadius: 12).stroke(ink.opacity(on ? 0.5 : 0.25), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name), room \(entry.layout.room)")
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityHint("Double tap to switch this board \(on ? "off" : "on")")
    }
}

/// The picture of one board: a small grid of shapes. Shapes differ as well as colours (round treasure,
/// grey square rubble, black bomb, gold diamond key), so it still reads in greyscale.
struct BoardPreview: View {
    let cells: [[BoardPreviewCell]]

    var body: some View {
        GeometryReader { geo in
            let n = max(cells.count, 1)
            let side = geo.size.width / CGFloat(n)
            VStack(spacing: 0) {
                ForEach(0..<cells.count, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<cells[r].count, id: \.self) { c in
                            cell(cells[r][c]).frame(width: side, height: side)
                        }
                    }
                }
            }
        }
        .accessibilityHidden(true)       // the button's label says what the board is
    }

    @ViewBuilder private func cell(_ kind: BoardPreviewCell) -> some View {
        switch kind {
        case .treasure(let t):
            Circle().fill(Color(uiColor: Palette.items[t].base)).padding(1.5)
        case .rubble:
            RoundedRectangle(cornerRadius: 1.5).fill(Color(hex: 0x7a7a85)).padding(1.5)
        case .bomb:
            Circle().fill(Color(hex: 0x1a0f1f)).padding(1)
        case .key:
            Rectangle().fill(Color(hex: 0xf5c518)).rotationEffect(.degrees(45)).padding(3)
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
