import SwiftUI

/// Hop: a runner, like the little dinosaur game when you're offline. Your pet runs along; tap
/// to jump the poops and rocks (a big, floaty jump; hold to float longer, and a tap just before
/// landing jumps again at once). Later on they come in pairs, and it speeds up gently. Clear 15 to win, then keep going for a high score.
struct HopGame: View {
    let pet: Pet
    let finish: (Bool, Int) -> Void

    private struct Thing: Identifiable {
        let id = UUID()
        var x: Double
        let kind: String     // poop, rock, coin
        var pair = false     // two side by side: a longer jump
        var scored = false
        var width: Double { pair ? 15 : 8 }
        /// What actually hurts: a little smaller than the picture, so a near miss is a miss.
        var hitLeft: Double { x + 1.5 }
        var hitRight: Double { x + width - 1.5 }
    }

    private static let goal = 15

    @State private var things: [Thing] = []
    @State private var y = 0.0            // height above the ground, in units
    @State private var vy = 0.0
    @State private var held = false
    @State private var scroll = 0.0
    @State private var speed = 26.0
    /// A tap just before landing still counts: it jumps the moment the feet touch down.
    @State private var buffered = 0.0
    @State private var nextIn = 1.2
    @State private var score = 0
    @State private var coins = 0
    @State private var running = false
    @State private var over = false
    @State private var frame = 0
    @State private var hurt = false
    private let timer = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    private let petX = 10.0

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("\(score)/\(Self.goal)", dot: 3, color: score >= Self.goal ? Theme.yellow : .white)
                Spacer()
                HStack(spacing: 6) {
                    Icon("coin", dot: 2.5)
                    HudText("\(coins)", dot: 3, color: Theme.yellow)
                }
            }
            GeometryReader { geo in
                let u = (geo.size.width / 64).rounded(.down)
                let ground = u * 12
                ZStack(alignment: .topLeading) {
                    GridSky(cell: u * 4)
                    clouds(u: u, size: geo.size)
                    PixelGround(unit: u, scroll: scroll * u)
                        .frame(height: ground)
                        .offset(y: geo.size.height - ground)
                    ForEach(things) { t in
                        Icon(t.kind, dot: u * (t.kind == "coin" ? 0.8 : 1))
                            .offset(x: t.x * u, y: t.kind == "coin" ? geo.size.height - ground - 31 * u : geo.size.height - ground - 8 * u + u)
                        if t.pair {
                            Icon(t.kind == "rock" ? "poop" : "rock", dot: u)
                                .offset(x: (t.x + 7) * u, y: geo.size.height - ground - 8 * u + u)
                        }
                    }
                    let lift = (y / 1).rounded() * u
                    PetSprite(species: pet.species, stage: pet.stage, mood: hurt ? .sad : (y > 0 ? .happy : (frame % 2 == 0 ? .idle : .blink)),
                              hat: pet.hat, pixel: u, form: pet.form)
                        .offset(x: petX * u - 3 * u,
                                y: geo.size.height - ground - 15 * u - lift + (y == 0 && frame % 2 == 1 ? -u : 0))
                    if !running && !over { PressStart { running = true; jump() } }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !held { held = true; jump() }
                    }
                    .onEnded { _ in held = false })
            }
            .gameScreen()
            Text(L.t("g.hop_line")).font(Theme.label(13)).foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .onReceive(timer) { _ in tick() }
    }

    private func clouds(u: CGFloat, size: CGSize) -> some View {
        let rows = ["...kkkk.....", ".kkwwwwkkk..", "kwwwwwwwwwk.", "kwwwwwwwwwwk", ".kkkkkkkkkk."]
        let colors: [Character: Color] = ["k": Theme.skyGrid, "w": .white]
        let span = Double(size.width / u) + 16
        return ZStack(alignment: .topLeading) {
            ForEach(0..<3, id: \.self) { i in
                let x = (Double(i) * span / 3 - scroll * 0.3).truncatingRemainder(dividingBy: span)
                PixelArt(rows: rows, colors: colors, pixel: u)
                    .offset(x: ((x < -12 ? x + span : x) * u).rounded(), y: CGFloat(6 + i * 9) * u)
            }
        }
    }

    private func jump() {
        guard running, !over else { return }
        guard y == 0 else { buffered = 0.18; return }
        buffered = 0
        vy = 80
        Sound.shared.play("jump", volume: 0.6)
    }

    private func tick() {
        guard running, !over else { return }
        let dt = 1.0 / 60
        frame = Int(scroll / 3)
        scroll += speed * dt
        // Holding makes the jump floatier.
        vy -= (held && vy > 0 ? 105 : 150) * dt
        y = max(0, y + vy * dt)
        buffered = max(0, buffered - dt)
        if y == 0 && vy < 0 {
            if vy < -20 { Sound.shared.play("land", volume: 0.4) }
            vy = 0
            if buffered > 0 { jump() }
        }
        nextIn -= dt
        if nextIn <= 0 {
            let r = Double.random(in: 0..<1)
            let kind = r < 0.18 ? "coin" : (r < 0.6 ? "poop" : "rock")
            let pair = kind != "coin" && score >= 7 && Double.random(in: 0..<1) < min(0.3, Double(score - 6) * 0.04)
            things.append(Thing(x: 70, kind: kind, pair: pair))
            nextIn = Double.random(in: 1.1...2.0) * 26 / speed + 0.65
        }
        var keep: [Thing] = []
        for var t in things {
            t.x -= speed * dt
            if t.kind == "coin" {
                if abs(t.x + 3 - petX - 5) < 5.5 && y > 15 {
                    coins += 1
                    Sound.shared.play("coin", volume: 0.5)
                    continue
                }
            } else {
                if t.hitLeft < petX + 7.5 && t.hitRight > petX + 2.5 && y < 5 {
                    over = true
                    hurt = true
                    Sound.shared.play("bump")
                    Haptics.tap(.heavy)
                    let s = score
                    let c = coins
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(400))
                        finish(s >= Self.goal, s + c * 3)
                    }
                    return
                }
                if !t.scored && t.x + t.width < petX {
                    t.scored = true
                    score += 1
                    speed = min(40, speed + 0.8)
                    Sound.shared.play(score == Self.goal ? "levelup" : "point", volume: 0.5)
                }
            }
            if t.x > -12 { keep.append(t) }
        }
        things = keep
    }
}
