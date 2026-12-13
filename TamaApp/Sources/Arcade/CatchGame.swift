import SwiftUI

/// Catch: stars and hearts fall; slide your pet under them and dodge the skulls. 20 seconds,
/// 12 to win; fewer good things fall, more skulls, and everything speeds up. Everything falls in whole rows, like an old handheld.
struct CatchGame: View {
    let pet: Pet
    let finish: (Bool, Int) -> Void

    private struct Drop: Identifiable {
        let id = UUID()
        var col: Int
        var row: Double
        var kind: String       // star, heart, skull, coin
    }

    private static let cols = 7
    private static let rows = 10
    private static let length = 20.0
    private static let goal = 12

    @State private var col = 3
    @State private var drops: [Drop] = []
    @State private var score = 0
    @State private var left = Self.length
    @State private var running = false
    @State private var over = false
    @State private var mood: Mood = .idle
    @State private var moodTime = 0.0
    @State private var spawn = 0.0
    private let timer = Timer.publish(every: 1.0 / 30, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("\(score)/\(Self.goal)", dot: 3, color: score >= Self.goal ? Theme.yellow : .white)
                Spacer()
                HudText("TIME \(Int(left.rounded(.up)))", dot: 3)
            }
            GeometryReader { geo in
                let cell = geo.size.width / CGFloat(Self.cols)
                let u = max(2, (cell / 9).rounded(.down))
                let groundH = u * 8
                let rowH = (geo.size.height - groundH) / CGFloat(Self.rows)
                ZStack(alignment: .topLeading) {
                    GridSky(cell: u * 4)
                    PixelGround(unit: u)
                        .frame(height: groundH)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    ForEach(drops) { d in
                        Icon(d.kind, dot: u)
                            .frame(width: cell)
                            .offset(x: CGFloat(d.col) * cell, y: CGFloat(Int(d.row)) * rowH)
                    }
                    PetSprite(species: pet.species, stage: pet.stage, mood: mood, hat: pet.hat,
                              pixel: u, form: pet.form)
                        .frame(width: cell)
                        .offset(x: CGFloat(col) * cell, y: geo.size.height - groundH - 15 * u)
                    if !running && !over { PressStart { running = true } }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    guard running else { return }
                    col = max(0, min(Self.cols - 1, Int(v.location.x / cell)))
                })
            }
            .gameScreen()
            HStack(spacing: 14) {
                Button { move(-1) } label: {
                    PixelArrow(way: .left, dot: 4).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(RetroButtonStyle(fill: Theme.lilac))
                Button { move(1) } label: {
                    PixelArrow(way: .right, dot: 4).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(RetroButtonStyle(fill: Theme.yellow))
            }
            .disabled(!running)
        }
        .onReceive(timer) { _ in tick() }
    }

    private func move(_ d: Int) {
        col = max(0, min(Self.cols - 1, col + d))
        Haptics.tap(.light, intensity: 0.5)
    }

    private func tick() {
        guard running else { return }
        let dt = 1.0 / 30
        left -= dt
        spawn -= dt
        moodTime -= dt
        if moodTime <= 0 { mood = .idle }
        let gone = Self.length - left
        let speed = 7.5 + gone * 0.45
        if spawn <= 0 {
            spawn = max(0.36, 0.7 - gone * 0.017)
            let r = Double.random(in: 0..<1)
            let kind = r < 0.42 ? "skull" : r < 0.72 ? "star" : r < 0.94 ? "heart" : "coin"
            drops.append(Drop(col: Int.random(in: 0..<Self.cols), row: 0, kind: kind))
        }
        var keep: [Drop] = []
        for var d in drops {
            d.row += speed * dt
            if Int(d.row) >= Self.rows - 2 && Int(d.row) <= Self.rows - 1 && d.col == col {
                if d.kind == "skull" {
                    score = max(0, score - 3)
                    mood = .sad
                    Sound.shared.play("no", volume: 0.7)
                    Haptics.tap(.heavy)
                } else {
                    score += d.kind == "coin" ? 2 : 1
                    mood = .happy
                    Sound.shared.play("coin", volume: 0.5, gap: 0.08)
                }
                moodTime = 0.4
                continue
            }
            if Int(d.row) >= Self.rows { continue }
            keep.append(d)
        }
        drops = keep
        if left <= 0 {
            running = false
            over = true
            drops = []
            finish(score >= Self.goal, score)
        }
    }
}
