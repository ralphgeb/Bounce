import SwiftUI

/// Bounce: a brick breaker where the ball is your pet, rolled up (its head from above). Drag to
/// move the paddle, tap to launch. The bricks are little pixel blocks with faces; silver ones take
/// two hits, heart bricks drop an extra life, coin bricks are worth a lot. Every brick in a row
/// without touching the paddle climbs the scale.
struct BounceGame: View {
    let pet: Pet
    let finish: (Bool, Int) -> Void

    private enum Kind { case plain, silver, heart, coin }

    private struct Brick: Identifiable {
        let id: Int
        let col: Int
        let row: Int
        var hp: Int
        let kind: Kind
        let tint: Int        // which colour, for plain bricks
        var rect: CGRect { CGRect(x: 1.5 + Double(col) * 7.5, y: 6 + Double(row) * 4.5, width: 7.5, height: 4.5) }
    }

    /// A chip of a broken brick, flying off.
    private struct Bit: Identifiable {
        let id = UUID()
        var x: Double
        var y: Double
        var vx: Double
        var vy: Double
        let color: Color
        var life: Double
    }

    /// Fill, light edge, dark edge.
    private static let tints: [(Color, Color, Color)] = [
        (Color(hex: 0xF7A8BD), Color(hex: 0xFFD3DF), Color(hex: 0xD9809A)),
        (Color(hex: 0xFFC49B), Color(hex: 0xFFE2CC), Color(hex: 0xE39A6C)),
        (Color(hex: 0xFFD45C), Color(hex: 0xFFEBA3), Color(hex: 0xDDAA1E)),
        (Color(hex: 0x9FE2C4), Color(hex: 0xD2F4E4), Color(hex: 0x6CC29E)),
        (Color(hex: 0x82C8FF), Color(hex: 0xC2E4FF), Color(hex: 0x5AA6E6)),
        (Color(hex: 0x9D8CF5), Color(hex: 0xD2C9FF), Color(hex: 0x7564D8)),
    ]
    private static let silver = (Color(hex: 0xD9D6E8), Color(hex: 0xF5F3FC), Color(hex: 0xA9A5C2))

    private struct Heart: Identifiable {
        let id = UUID()
        var x: Double
        var y: Double
    }

    private static let width = 48.0
    private static let radius = 2.0
    private static let paddleW = 10.0

    @State private var bricks: [Brick] = Self.wall()
    @State private var hearts: [Heart] = []
    @State private var bits: [Bit] = []
    @State private var bx = 24.0
    @State private var by = 40.0
    @State private var vx = 0.0
    @State private var vy = 0.0
    @State private var paddle = 24.0
    @State private var lives = 3
    @State private var score = 0
    @State private var combo = 0
    @State private var launched = false
    @State private var running = false
    @State private var over = false
    @State private var height = 70.0
    @State private var spin = 0.0
    private let timer = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    /// The wall: a silver top row, then a rainbow, with heart and coin bricks dotted in.
    private static func wall() -> [Brick] {
        let layout = [
            "SSSSSS",
            "0C0000",
            "1H11C1",
            "222222",
            "3C33H3",
            "444444",
            "55C555",
        ]
        var out: [Brick] = []
        for (row, line) in layout.enumerated() {
            for (col, ch) in line.enumerated() {
                let id = row * 6 + col
                switch ch {
                case "S": out.append(Brick(id: id, col: col, row: row, hp: 2, kind: .silver, tint: 0))
                case "H": out.append(Brick(id: id, col: col, row: row, hp: 1, kind: .heart, tint: 0))
                case "C": out.append(Brick(id: id, col: col, row: row, hp: 1, kind: .coin, tint: 2))
                default: out.append(Brick(id: id, col: col, row: row, hp: 1, kind: .plain, tint: (Int(String(ch)) ?? 0) % 6))
                }
            }
        }
        return out
    }

    private var paddleY: Double { height - 6 }
    private var speed: Double { min(46, 30 + Double(42 - bricks.count) * 0.4) }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                HudText("SCORE \(score)", dot: 3)
                Spacer()
                ForEach(0..<lives, id: \.self) { _ in Icon("heart", dot: 2.5) }
            }
            GeometryReader { geo in
                let u = geo.size.width / Self.width
                ZStack {
                    field(u: u)
                    if !running && !over { PressStart { running = true } }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        guard running else { return }
                        paddle = max(Self.paddleW / 2 + 1, min(Self.width - Self.paddleW / 2 - 1, v.location.x / u))
                    }
                    .onEnded { _ in launch() })
                .onAppear { height = geo.size.height / u; by = paddleY - 3 }
                .onChange(of: geo.size) { _, s in height = s.height / u }
            }
            .gameScreen()
        }
        .onReceive(timer) { _ in tick() }
    }

    // MARK: Drawing

    private func field(u: CGFloat) -> some View {
        let colors = Art.iconColors()
        let top = Art.top(pet.species)
        let petColors = Art.colors(pet.species, form: pet.form)
        let heart = Art.icon("heart")
        return Canvas { ctx, size in
            // The pet's sky, with its grid.
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.sky))
            var gx: CGFloat = 0
            while gx < size.width { ctx.fill(Path(CGRect(x: gx, y: 0, width: 1.5, height: size.height)), with: .color(Theme.skyGrid)); gx += u * 4 }
            var gy: CGFloat = 0
            while gy < size.height { ctx.fill(Path(CGRect(x: 0, y: gy, width: size.width, height: 1.5)), with: .color(Theme.skyGrid)); gy += u * 4 }
            let p = u / 2
            for b in bricks {
                Self.drawBrick(ctx, b, at: CGPoint(x: b.rect.minX * u + p * 0.5, y: b.rect.minY * u + p * 0.5), p: p)
            }
            for bit in bits {
                var c = ctx
                c.opacity = min(1, bit.life * 3)
                c.fill(Path(CGRect(x: ((bit.x * u) / p).rounded() * p, y: ((bit.y * u) / p).rounded() * p, width: p, height: p)),
                       with: .color(bit.color))
            }
            for h in hearts {
                ctx.pixels(heart, colors, at: CGPoint(x: (h.x - 2) * u, y: (h.y - 2) * u), pixel: u * 0.55)
            }
            // The paddle: a pixel bar like the bricks, yellow with a shine.
            Self.drawPaddle(ctx, at: CGPoint(x: (paddle - Self.paddleW / 2) * u, y: paddleY * u), p: p,
                            width: Int((Self.paddleW * 2).rounded()))
            // The ball: the pet, curled up, spinning in quarter turns.
            let snap = u / 2
            let cx = ((bx * u) / snap).rounded() * snap
            let cy = ((by * u) / snap).rounded() * snap
            let d = Self.radius * 2 * u * 1.2
            var bc = ctx
            bc.translateBy(x: cx, y: cy)
            bc.rotate(by: .degrees((spin / 90).rounded() * 90))
            bc.pixels(top, petColors, at: CGPoint(x: -d / 2, y: -d / 2), pixel: d / 14)
        }
    }

    /// One brick, 14 × 8 pixels: an ink outline with the corners cut, a light top edge with a
    /// shine, a darker bottom edge, and a little face (or a heart, or a coin).
    private static func drawBrick(_ ctx: GraphicsContext, _ b: Brick, at o: CGPoint, p: CGFloat) {
        func px(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1, _ c: Color) {
            ctx.fill(Path(CGRect(x: o.x + CGFloat(x) * p, y: o.y + CGFloat(y) * p, width: CGFloat(w) * p + 0.3, height: CGFloat(h) * p + 0.3)),
                     with: .color(c))
        }
        let ink = Theme.ink
        let set: (Color, Color, Color)
        switch b.kind {
        case .silver: set = silver
        case .heart: set = (.white, .white, Color(hex: 0xE8E2F0))
        case .coin: set = tints[2]
        case .plain: set = tints[b.tint]
        }
        let (fill, light, dark) = set
        // Outline with cut corners.
        px(2, 0, 10, 1, ink); px(2, 7, 10, 1, ink); px(0, 2, 1, 4, ink); px(13, 2, 1, 4, ink)
        px(1, 1, 1, 1, ink); px(12, 1, 1, 1, ink); px(1, 6, 1, 1, ink); px(12, 6, 1, 1, ink)
        // Body, light top, dark bottom and right, and a shine.
        px(2, 1, 10, 6, fill); px(1, 2, 12, 4, fill)
        px(2, 1, 10, 1, light)
        px(2, 6, 10, 1, dark); px(12, 3, 1, 3, dark)
        px(2, 2, 2, 1, .white); px(2, 1, 1, 1, .white)
        let blush = Color(hex: 0xF27BA0).opacity(0.75)
        switch b.kind {
        case .plain:
            px(4, 3, 1, 2, ink); px(9, 3, 1, 2, ink)
            px(2, 5, 2, 1, blush); px(10, 5, 2, 1, blush)
            px(6, 5, 1, 1, ink); px(7, 5, 1, 1, ink)
        case .silver:
            px(3, 3, 1, 1, dark); px(10, 3, 1, 1, dark); px(3, 4, 1, 1, light); px(10, 4, 1, 1, light)
            if b.hp == 1 { px(6, 1, 1, 2, ink); px(7, 3, 1, 1, ink); px(6, 4, 1, 1, ink); px(7, 5, 1, 1, ink) }
        case .heart:
            let pink = Color(hex: 0xEE6B8E)
            px(4, 2, 2, 1, pink); px(8, 2, 2, 1, pink)
            px(4, 3, 6, 1, pink); px(5, 4, 4, 1, pink); px(6, 5, 2, 1, pink)
            px(4, 2, 1, 1, .white)
        case .coin:
            let ring = Color(hex: 0xC98E00)
            px(5, 2, 4, 1, ring); px(4, 3, 1, 2, ring); px(9, 3, 1, 2, ring); px(5, 5, 4, 1, ring)
            px(5, 3, 4, 2, Color(hex: 0xFFEBA3)); px(6, 3, 1, 2, ring)
        }
    }

    private static func drawPaddle(_ ctx: GraphicsContext, at o: CGPoint, p: CGFloat, width w: Int) {
        func px(_ x: Int, _ y: Int, _ ww: Int, _ h: Int, _ c: Color) {
            ctx.fill(Path(CGRect(x: o.x + CGFloat(x) * p, y: o.y + CGFloat(y) * p, width: CGFloat(ww) * p + 0.3, height: CGFloat(h) * p + 0.3)),
                     with: .color(c))
        }
        px(1, 0, w - 2, 1, Theme.ink); px(1, 3, w - 2, 1, Theme.ink); px(0, 1, 1, 2, Theme.ink); px(w - 1, 1, 1, 2, Theme.ink)
        px(1, 1, w - 2, 2, Theme.yellow)
        px(1, 1, w - 2, 1, Color(hex: 0xFFEBA3))
        px(2, 1, 3, 1, .white)
        px(1, 2, w - 2, 1, Color(hex: 0xDDAA1E))
        px(w / 2 - 1, 1, 2, 1, Theme.pink)
    }

    // MARK: Play

    private func launch() {
        guard running, !launched, !over else { return }
        launched = true
        combo = 0
        let side: Double = Bool.random() ? 1 : -1
        vx = side * speed * 0.45
        vy = -speed * 0.89
        Sound.shared.play("jump", volume: 0.6)
    }

    private func tick() {
        guard running, !over else { return }
        if !launched {
            bx = paddle
            by = paddleY - Self.radius - 0.2
            return
        }
        spin += (vx > 0 ? 1 : -1) * 9
        let steps = 4
        let dt = 1.0 / 60 / Double(steps)
        let r = Self.radius
        for _ in 0..<steps {
            bx += vx * dt
            if bx < r + 0.5 { bx = r + 0.5; vx = abs(vx); Sound.shared.play("wall", volume: 0.4) }
            if bx > Self.width - r - 0.5 { bx = Self.width - r - 0.5; vx = -abs(vx); Sound.shared.play("wall", volume: 0.4) }
            if let i = hitBrick() { bx -= vx * dt; vx = -vx; smash(i) }
            by += vy * dt
            if by < r + 0.5 { by = r + 0.5; vy = abs(vy); Sound.shared.play("wall", volume: 0.4) }
            if let i = hitBrick() { by -= vy * dt; vy = -vy; smash(i) }
            // The paddle sends the ball off at an angle that depends on where it lands.
            if vy > 0 && by + r >= paddleY && by + r <= paddleY + 2.5 && abs(bx - paddle) <= Self.paddleW / 2 + r * 0.8 {
                let off = max(-1, min(1, (bx - paddle) / (Self.paddleW / 2)))
                let s = speed
                vx = off * s * 0.8
                vy = -sqrt(max(s * s - vx * vx, s * s * 0.3))
                combo = 0
                Sound.shared.play("paddle", volume: 0.6)
                Haptics.tap(.light, intensity: 0.5)
            }
            if by > height + 3 {
                lives -= 1
                launched = false
                combo = 0
                Sound.shared.play("life_lost")
                Haptics.tap(.heavy)
                if lives <= 0 {
                    over = true
                    finish(false, score)
                }
                return
            }
        }
        // Flying chips.
        bits = bits.compactMap { b in
            var b = b
            b.x += b.vx / 60
            b.y += b.vy / 60
            b.vy += 50.0 / 60
            b.life -= 1.0 / 60
            return b.life > 0 ? b : nil
        }
        // Falling hearts.
        var keep: [Heart] = []
        for var h in hearts {
            h.y += 14.0 / 60
            if h.y >= paddleY && h.y <= paddleY + 2 && abs(h.x - paddle) <= Self.paddleW / 2 + 1 {
                lives = min(5, lives + 1)
                Sound.shared.play("life_up")
                continue
            }
            if h.y < height + 2 { keep.append(h) }
        }
        hearts = keep
    }

    private func hitBrick() -> Int? {
        let ball = CGRect(x: bx - Self.radius, y: by - Self.radius, width: Self.radius * 2, height: Self.radius * 2)
        return bricks.firstIndex { $0.rect.intersects(ball) }
    }

    private func smash(_ i: Int) {
        bricks[i].hp -= 1
        if bricks[i].hp > 0 {
            Sound.shared.play("clink", volume: 0.6)
            return
        }
        let b = bricks.remove(at: i)
        combo += 1
        score += 10 * combo
        Sound.shared.play("brick\(min(8, combo))", volume: 0.6, gap: 0.02)
        Haptics.tap(.light, intensity: 0.4)
        let color: Color
        switch b.kind {
        case .heart:
            hearts.append(Heart(x: b.rect.midX, y: b.rect.midY))
            color = Theme.pink
        case .coin:
            score += 50
            Sound.shared.play("coin", volume: 0.5)
            color = Theme.yellow
        case .silver: color = Self.silver.0
        case .plain:
            color = Self.tints[b.tint].0
            if Int.random(in: 0..<100) < 4 { hearts.append(Heart(x: b.rect.midX, y: b.rect.midY)) }
        }
        for k in 0..<7 {
            let a = Double(k) / 7 * 2 * .pi
            bits.append(Bit(x: b.rect.midX, y: b.rect.midY, vx: cos(a) * Double.random(in: 6...14), vy: sin(a) * 8 - 6,
                            color: k % 3 == 0 ? Theme.ink : color, life: Double.random(in: 0.35...0.6)))
        }
        if bricks.isEmpty {
            over = true
            score += lives * 50
            finish(true, score)
        }
    }
}
