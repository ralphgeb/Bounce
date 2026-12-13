import SwiftUI

/// Flutter: your pet flaps its way between garden hedges. Tap to flap up; let go and it drops.
/// Each gap you get through is a point, coins hang in some gaps, and the hedges come faster and
/// the gaps get tighter as you go. Through 10 to win, then keep going for a high score.
struct FlapGame: View {
    let pet: Pet
    let finish: (Bool, Int) -> Void

    private struct Hedge: Identifiable {
        let id = UUID()
        var x: Double            // left edge, in units
        let gapY: Double         // middle of the opening
        let gap: Double          // height of the opening
        var coin: Bool
        var scored = false
    }

    private static let goal = 10
    private static let worldW = 64.0
    private static let hedgeW = 9.0
    private static let petX = 16.0
    private static let half = 3.2             // half the pet's hit box (a little smaller than it looks)

    @State private var hedges: [Hedge] = []
    @State private var y = 30.0
    @State private var vy = 0.0
    @State private var speed = 19.0
    @State private var travelled = 0.0
    @State private var nextAt = 30.0
    @State private var score = 0
    @State private var coins = 0
    @State private var running = false
    @State private var over = false
    @State private var flapFrame = 0.0
    @State private var worldH = 80.0
    private let timer = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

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
                let u = max(2, (geo.size.width / Self.worldW).rounded(.down))
                let h = geo.size.height / u
                let ground = 6.0
                ZStack(alignment: .topLeading) {
                    GridSky(cell: u * 4)
                    PixelGround(unit: u, scroll: travelled * u)
                        .frame(height: ground * u)
                        .offset(y: geo.size.height - ground * u)
                    ForEach(hedges) { hd in
                        hedge(hd, u: u, height: h - ground)
                        if hd.coin {
                            Icon("coin", dot: u * 0.8)
                                .position(x: (hd.x + Self.hedgeW / 2) * u, y: hd.gapY * u)
                        }
                    }
                    PetSprite(species: pet.species, stage: pet.stage,
                              mood: over ? .sad : (flapFrame > 0 ? .happy : .idle),
                              hat: pet.hat, pixel: (u * 0.62).rounded(), form: pet.form)
                        .rotationEffect(.degrees(over ? 90 : max(-18, min(35, vy * 0.6))))
                        // Hovering in the middle until the first tap.
                        .position(x: Self.petX * u, y: (running || over ? y : (h - ground) / 2) * u)
                    if !running && !over { PressStart { start(height: h - ground) } }
                }
                .contentShape(Rectangle())
                .onTapGesture { flap() }
                .onAppear { worldH = h - ground }
            }
            .gameScreen()
            Text(L.t("g.flap_line")).font(Theme.label(13)).foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .onReceive(timer) { _ in tick() }
    }

    /// A hedge: a leafy column from the top and one from the ground, with the opening between.
    private func hedge(_ hd: Hedge, u: CGFloat, height: Double) -> some View {
        let top = max(0, hd.gapY - hd.gap / 2)
        let bottom = min(height, hd.gapY + hd.gap / 2)
        let w = Self.hedgeW * u
        return ZStack(alignment: .topLeading) {
            column(width: w, height: top * u, u: u, capAtBottom: true)
                .offset(x: hd.x * u)
            column(width: w, height: (height - bottom) * u, u: u, capAtBottom: false)
                .offset(x: hd.x * u, y: bottom * u)
        }
    }

    private func column(width: CGFloat, height: CGFloat, u: CGFloat, capAtBottom: Bool) -> some View {
        ZStack(alignment: capAtBottom ? .bottom : .top) {
            Rectangle().fill(Theme.mint)
                .overlay(Rectangle().fill(Color.white.opacity(0.35)).frame(width: u * 1.5).padding(.leading, u * 1.5),
                         alignment: .leading)
                .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: u))
                .padding(.horizontal, u)
            Rectangle().fill(Color(hex: 0x7CCB7A))
                .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: u))
                .frame(height: u * 3)
        }
        .frame(width: width, height: max(0, height))
    }

    private func start(height: Double) {
        worldH = height
        y = height / 2
        running = true
        flap()
    }

    private func flap() {
        guard running, !over else { return }
        vy = -46
        flapFrame = 0.15
        Sound.shared.play("jump", volume: 0.5, gap: 0.05)
        Haptics.tap(.light, intensity: 0.4)
    }

    private func tick() {
        guard running, !over else { return }
        let dt = 1.0 / 60
        vy = min(70, vy + 150 * dt)
        y += vy * dt
        flapFrame = max(0, flapFrame - dt)
        travelled += speed * dt
        if y - Self.half < 0 { y = Self.half; vy = max(0, vy) }
        if y + Self.half >= worldH { crash(); return }

        // A new hedge every so often; the gaps shrink as the score goes up.
        if travelled >= nextAt {
            let gap = max(19, 28 - Double(score) * 0.6)
            let margin = gap / 2 + 4
            let gapY = Double.random(in: margin...max(margin, worldH - margin))
            hedges.append(Hedge(x: Self.worldW + 2, gapY: gapY, gap: gap, coin: Double.random(in: 0..<1) < 0.3))
            nextAt = travelled + max(26, 34 - Double(score) * 0.4)
        }
        var keep: [Hedge] = []
        for var hd in hedges {
            hd.x -= speed * dt
            let overlapX = Self.petX + Self.half > hd.x && Self.petX - Self.half < hd.x + Self.hedgeW
            if overlapX && (y - Self.half < hd.gapY - hd.gap / 2 || y + Self.half > hd.gapY + hd.gap / 2) {
                crash()
                return
            }
            if hd.coin && overlapX && abs(y - hd.gapY) < 5 {
                hd.coin = false
                coins += 1
                Sound.shared.play("coin", volume: 0.5)
            }
            if !hd.scored && hd.x + Self.hedgeW < Self.petX - Self.half {
                hd.scored = true
                score += 1
                speed = min(30, speed + 0.6)
                Sound.shared.play(score == Self.goal ? "levelup" : "point", volume: 0.5)
            }
            if hd.x > -Self.hedgeW - 2 { keep.append(hd) }
        }
        hedges = keep
    }

    private func crash() {
        over = true
        Sound.shared.play("bump")
        Haptics.tap(.heavy)
        let s = score
        let c = coins
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            finish(s >= Self.goal, s + c * 3)
        }
    }
}
