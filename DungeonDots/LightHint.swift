//  LightHint.swift
//  The little "how to play" picture on the start card before a light-puzzle boss (room 8, 16, ...): a finger
//  drags a glowing line from one light to its twin. Picture only, so a 5-year-old can see what to do without
//  reading (design rule 2). The route and timing are pure (`LightHintPlan`, unit tested); the drawing is SwiftUI.

import SwiftUI

/// Where the finger goes and when. Pure, so it is easy to test.
struct LightHintPlan {
    /// Corners of the route in unit space (0...1 across and down), light to light. Like the real puzzle, it only
    /// ever steps straight up, down, left or right, one grid cell at a time.
    var route: [CGPoint] = [
        CGPoint(x: 0.10, y: 0.70), CGPoint(x: 0.30, y: 0.70), CGPoint(x: 0.30, y: 0.30), CGPoint(x: 0.50, y: 0.30),
        CGPoint(x: 0.50, y: 0.70), CGPoint(x: 0.70, y: 0.70), CGPoint(x: 0.70, y: 0.30), CGPoint(x: 0.90, y: 0.30),
    ]
    /// Seconds the finger takes to drag from one light to the other
    var drawTime: TimeInterval = 2.2
    /// Seconds the finished line stays on screen before the loop starts again
    var holdTime: TimeInterval = 1.0

    /// One full loop: draw, hold, repeat
    var cycle: TimeInterval { drawTime + holdTime }

    /// Does this room get the picture? Only the light-puzzle bosses do; everything else is the ordinary dot board.
    static func applies(toRoom room: Int, bossEvery: Int) -> Bool {
        FlowPuzzle.isLightBoss(room: room, bossEvery: bossEvery)
    }

    /// How much of the line is drawn `time` seconds into the animation, from 0 to 1. It draws, holds at the
    /// far light, then loops. A negative time (clock oddities) counts as the start.
    func progress(at time: TimeInterval) -> Double {
        guard time > 0, cycle > 0 else { return 0 }
        let t = time.truncatingRemainder(dividingBy: cycle)
        return min(1, t / drawTime)
    }

    /// The point `fraction` of the way along the route (by length), clamped to the two lights.
    func point(at fraction: Double) -> CGPoint? {
        guard let first = route.first, let last = route.last else { return nil }
        let f = min(max(fraction, 0), 1)
        if f == 0 { return first }
        if f == 1 { return last }
        let segments = zip(route, route.dropFirst()).map { (from: $0, to: $1, length: hypot($1.x - $0.x, $1.y - $0.y)) }
        var remaining = f * segments.reduce(0) { $0 + $1.length }     // how far along, in unit-square distance
        for s in segments {
            if remaining <= s.length {
                let u = s.length == 0 ? 0 : remaining / s.length
                return CGPoint(x: s.from.x + (s.to.x - s.from.x) * u, y: s.from.y + (s.to.y - s.from.y) * u)
            }
            remaining -= s.length
        }
        return last
    }
}

/// The picture itself: two matching gems, a glowing line growing between them and a finger doing the dragging.
struct LightHintView: View {
    /// Reduce Motion: show the finished line, nothing moving
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the card appeared, so the line always starts drawing from the first light (not from some random
    /// point in the loop, which would hide the start of the drag from a child watching it)
    @State private var start: Date?
    private let plan = LightHintPlan()
    private static let gem = 0          // the potion: the same red gem the real puzzle uses
    /// Built once: the gem bitmap doesn't change, and the timeline redraws about 60 times a second
    private static let gemImage = Image(uiImage: UIImage(cgImage: Art.itemTextures[gem].cgImage()))
    private let ink = Color(hex: 0x1a0f1f)

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let t = start.map { timeline.date.timeIntervalSince($0) } ?? 0
            picture(progress: reduceMotion ? 1 : plan.progress(at: t))
        }
        .onAppear { start = Date() }
        .frame(width: 240, height: 96)
        // read once, as a single picture, instead of every shape separately
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Drag from one light to its twin to zap the monster")
    }

    private func picture(progress: Double) -> some View {
        GeometryReader { geo in
            let size = geo.size
            let pts = plan.route.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
            let line = Path { p in
                p.addLines(pts)
            }
            let tone = Color(uiColor: Palette.items[Self.gem].base)
            ZStack {
                // faint guide showing the whole way, then the bright line growing along it
                line.stroke(ink.opacity(0.12), style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
                line.trim(from: 0, to: progress)
                    .stroke(ink, style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))
                line.trim(from: 0, to: progress)
                    .stroke(tone, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                // the two lights (twins)
                if let first = pts.first, let last = pts.last {
                    ForEach([first, last].indices, id: \.self) { i in
                        Self.gemImage.resizable().scaledToFit().frame(width: 40, height: 40)
                            .position([first, last][i])
                    }
                }
                // the finger rides the tip of the line (fingertip is at the glyph's top-left)
                if let tip = plan.point(at: progress) {
                    Image(systemName: "hand.point.up.left.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(ink)
                        .shadow(color: .white.opacity(0.8), radius: 0, x: 1, y: 1)
                        .position(x: tip.x * size.width + 11, y: tip.y * size.height + 14)
                }
            }
        }
    }
}
