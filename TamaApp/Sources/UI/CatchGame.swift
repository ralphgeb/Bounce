import SwiftUI

/// Catch: stars and hearts fall; move your pet under them, dodge the skulls. 20 seconds, 8 to win.
struct CatchGame: View {
    @Bindable var game: Game

    private struct Drop: Identifiable {
        let id = UUID()
        var col: Int
        var row: Double
        var kind: String       // star, heart, skull
    }

    private static let cols = 7
    private static let rows = 9
    private static let length = 20.0

    @State private var col = 3
    @State private var drops: [Drop] = []
    @State private var score = 0
    @State private var left = Self.length
    @State private var running = false
    @State private var finished = false
    @State private var flash: Mood = .idle
    @State private var spawn = 0.0
    private let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 14) {
            Text(L.t("catch_line")).font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.75))
                .frame(maxWidth: .infinity, alignment: .leading)
            GeometryReader { geo in
                let cell = geo.size.width / CGFloat(Self.cols)
                let rowH = (geo.size.height - 14) / CGFloat(Self.rows + 1)
                ZStack(alignment: .topLeading) {
                    GridSky(cell: 20)
                    Rectangle().fill(Theme.mint).frame(height: 14)
                        .overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    ForEach(drops) { d in
                        Icon(d.kind == "skull" ? "skull" : d.kind, dot: 3)
                            .frame(width: cell)
                            .offset(x: CGFloat(d.col) * cell, y: CGFloat(Int(d.row)) * rowH)
                    }
                    let p = game.pet
                    PetSprite(species: p.species, stage: p.stage, mood: flash, hat: p.hat, pixel: 4, form: p.form)
                        .frame(width: cell)
                        .offset(x: CGFloat(col) * cell, y: geo.size.height - 14 - 16 * 4)
                        .animation(.linear(duration: 0.06), value: col)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                    guard running else { return }
                    col = max(0, min(Self.cols - 1, Int(v.location.x / cell)))
                })
            }
            .frame(height: 240)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: Theme.border))
            HStack {
                PixelText(L.t("score", score), dot: 2)
                Spacer()
                PixelText(L.t("time", Int(left.rounded(.up))), dot: 2)
            }
            if finished {
                Text(score >= 8 ? L.t("win", Game.winCoins) : L.t("lose")).font(Theme.label(20))
                Button { start() } label: {
                    Text(L.t("again")).font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white))
                .disabled(!game.canPlay)
            } else if !running {
                Button { start() } label: {
                    Text(L.t("start")).font(Theme.label(18)).frame(maxWidth: .infinity).padding(.vertical, 15)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.yellow))
            } else {
                HStack(spacing: 14) {
                    Button { move(-1) } label: {
                        Image(systemName: "arrowshape.left.fill").font(.system(size: 22, weight: .black)).frame(maxWidth: .infinity).padding(.vertical, 14)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.lilac))
                    Button { move(1) } label: {
                        Image(systemName: "arrowshape.right.fill").font(.system(size: 22, weight: .black)).frame(maxWidth: .infinity).padding(.vertical, 14)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.yellow))
                }
            }
        }
        .onReceive(timer) { _ in tick() }
    }

    private func start() {
        drops = []
        score = 0
        left = Self.length
        col = Self.cols / 2
        finished = false
        running = true
        spawn = 0
        Sound.shared.play("tap")
    }

    private func move(_ d: Int) {
        col = max(0, min(Self.cols - 1, col + d))
        Haptics.tap(.light, intensity: 0.5)
    }

    private func tick() {
        guard running else { return }
        let dt = 0.05
        left -= dt
        spawn -= dt
        // Faster as time runs out.
        let speed = 5.5 + (Self.length - left) * 0.18
        if spawn <= 0 {
            spawn = max(0.45, 0.85 - (Self.length - left) * 0.02)
            let r = Double.random(in: 0..<1)
            let kind = r < 0.22 ? "skull" : r < 0.6 ? "star" : "heart"
            drops.append(Drop(col: Int.random(in: 0..<Self.cols), row: 0, kind: kind))
        }
        var keep: [Drop] = []
        for var d in drops {
            d.row += speed * dt
            if Int(d.row) >= Self.rows - 1 {
                if d.col == col {
                    if d.kind == "skull" {
                        score = max(0, score - 2)
                        flash = .sad
                        Sound.shared.play("no", volume: 0.7)
                        Haptics.tap(.heavy)
                    } else {
                        score += 1
                        flash = .happy
                        Sound.shared.play("coin", volume: 0.5, gap: 0.08)
                    }
                    continue
                }
                if Int(d.row) >= Self.rows { continue }
            }
            keep.append(d)
        }
        drops = keep
        if Int(left * 20) % 12 == 0 { flash = .idle }
        if left <= 0 {
            running = false
            finished = true
            drops = []
            let won = score >= 8
            game.finishGame(score: won ? 5 : 0)
            Sound.shared.play(won ? "win" : "sad")
            if won { Haptics.notify(.success) }
        }
    }
}
