import SwiftUI

/// Tower: a block slides from side to side above the tower; tap to drop it. Whatever hangs over
/// the edge breaks off and falls, so the next block is narrower. Land three perfectly in a row
/// and the block grows back a little. Your pet rides on top. Build 12 floors to win.
struct StackGame: View {
    let pet: Pet
    let finish: (Bool, Int) -> Void

    private static let cols = 9
    private static let goal = 12

    private struct Floor: Equatable {
        var left: Int
        var width: Int
        var tint: Int
    }

    /// A broken-off piece, falling.
    private struct Chip: Identifiable {
        let id = UUID()
        var left: Int
        var width: Int
        var floor: Int
        var drop = 0.0
        var vy = 0.0
        var spin = 0.0
        let tint: Int
    }

    /// Fill, light edge, dark edge (the same candy colours as the bricks in Bounce).
    private static let tints: [(Color, Color, Color)] = [
        (Color(hex: 0xF7A8BD), Color(hex: 0xFFD3DF), Color(hex: 0xD9809A)),
        (Color(hex: 0xFFC49B), Color(hex: 0xFFE2CC), Color(hex: 0xE39A6C)),
        (Color(hex: 0xFFD45C), Color(hex: 0xFFEBA3), Color(hex: 0xDDAA1E)),
        (Color(hex: 0x9FE2C4), Color(hex: 0xD2F4E4), Color(hex: 0x6CC29E)),
        (Color(hex: 0x82C8FF), Color(hex: 0xC2E4FF), Color(hex: 0x5AA6E6)),
        (Color(hex: 0x9D8CF5), Color(hex: 0xD2C9FF), Color(hex: 0x7564D8)),
    ]

    @State private var floors: [Floor] = [Floor(left: 2, width: 5, tint: 5)]
    @State private var mover = Floor(left: 0, width: 5, tint: 0)
    @State private var dir = 1
    @State private var acc = 0.0
    @State private var chips: [Chip] = []
    @State private var running = false
    @State private var over = false
    @State private var streak = 0
    @State private var score = 0
    @State private var camera = 0.0
    @State private var sparkle = 0.0
    @State private var landed = 0.0
    private let timer = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    private var built: Int { floors.count - 1 }
    private var interval: Double { max(0.05, 0.17 - Double(built) * 0.0095) }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("FLOOR \(built)/\(Self.goal)", dot: 3, color: built >= Self.goal ? Theme.mint : .white)
                Spacer()
                if streak > 0 {
                    HudText("PERFECT x\(streak)", dot: 2, color: Theme.yellow)
                }
            }
            GeometryReader { geo in
                ZStack {
                    field(size: geo.size)
                    if !running && !over { PressStart { running = true } }
                }
                .contentShape(Rectangle())
                .onTapGesture { drop() }
            }
            .gameScreen()
            Text(L.t("g.stack_line")).font(Theme.label(13)).foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .onReceive(timer) { _ in tick() }
    }

    // MARK: Drawing

    private func field(size: CGSize) -> some View {
        let petRows = Art.pet(pet.species, pet.stage, over && built < Self.goal ? .sad : (sparkle > 0 ? .happy : .idle))
        let petColors = Art.colors(pet.species, form: pet.form)
        let star = Art.icon("star")
        let iconColors = Art.iconColors(accent: Theme.yellow)
        return Canvas { ctx, size in
            let cell = (size.width / CGFloat(Self.cols + 1)).rounded(.down)
            let bh = (cell * 0.72).rounded(.down)
            let left = (size.width - cell * CGFloat(Self.cols)) / 2
            let ground = cell * 0.9
            func floorY(_ i: Double) -> CGFloat { size.height - ground - bh * CGFloat(i + 1) + bh * CGFloat(camera) }

            // Sky with its grid, a little deeper blue the higher you go.
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.sky))
            var gx: CGFloat = 0
            while gx < size.width { ctx.fill(Path(CGRect(x: gx, y: 0, width: 1.5, height: size.height)), with: .color(Theme.skyGrid)); gx += cell / 2 }
            var gy = size.height.truncatingRemainder(dividingBy: cell / 2) + CGFloat(camera * Double(bh)).truncatingRemainder(dividingBy: cell / 2)
            while gy < size.height { ctx.fill(Path(CGRect(x: 0, y: gy, width: size.width, height: 1.5)), with: .color(Theme.skyGrid)); gy += cell / 2 }

            // The goal: a dashed line with a star at floor 12.
            let gyLine = floorY(Double(Self.goal)) - 2
            if gyLine > -20 {
                var x: CGFloat = 0
                while x < size.width {
                    ctx.fill(Path(CGRect(x: x, y: gyLine, width: cell * 0.35, height: 3)), with: .color(Theme.ink.opacity(0.55)))
                    x += cell * 0.6
                }
                ctx.pixels(star, iconColors, at: CGPoint(x: size.width - cell * 1.1, y: gyLine - cell * 0.9), pixel: cell / 8)
            }

            // The ground.
            let gtop = size.height - ground + bh * CGFloat(camera)
            if gtop < size.height {
                ctx.fill(Path(CGRect(x: 0, y: gtop, width: size.width, height: size.height - gtop)), with: .color(Color(hex: 0xE2B07A)))
                ctx.fill(Path(CGRect(x: 0, y: gtop, width: size.width, height: cell * 0.3)), with: .color(Color(hex: 0x7CCB7A)))
                ctx.fill(Path(CGRect(x: 0, y: gtop, width: size.width, height: 3)), with: .color(Theme.ink))
            }

            // The tower.
            for (i, f) in floors.enumerated() {
                let y = floorY(Double(i))
                guard y < size.height + bh, y > -bh else { continue }
                let squash = i == floors.count - 1 ? CGFloat(landed) * bh * 0.15 : 0
                block(ctx, f, x: left + CGFloat(f.left) * cell, y: y + squash, w: CGFloat(f.width) * cell, h: bh - squash, face: i == floors.count - 1)
            }

            // Pieces breaking off.
            for c in chips {
                var cc = ctx
                let x = left + CGFloat(c.left) * cell
                let y = floorY(Double(c.floor)) + CGFloat(c.drop) * bh
                cc.translateBy(x: x + CGFloat(c.width) * cell / 2, y: y + bh / 2)
                cc.rotate(by: .degrees(c.spin))
                block(cc, Floor(left: 0, width: c.width, tint: c.tint), x: -CGFloat(c.width) * cell / 2, y: -bh / 2,
                      w: CGFloat(c.width) * cell, h: bh, face: false)
            }

            // The pet, riding on top of the tower.
            let top = floors[floors.count - 1]
            let p = (cell * 2.1 / 16).rounded(.down) + 0.5
            let px = left + (CGFloat(top.left) + CGFloat(top.width) / 2) * cell - 8 * p
            let py = floorY(Double(floors.count - 1)) - 16 * p + p
            ctx.pixels(petRows, petColors, at: CGPoint(x: px.rounded(), y: py.rounded()), pixel: p)
            if sparkle > 0 {
                var sc = ctx
                sc.opacity = min(1, sparkle * 2)
                let sp = Art.icon("sparkle")
                sc.pixels(sp, iconColors, at: CGPoint(x: px - p * 6, y: py), pixel: p * 1.2)
                sc.pixels(sp, iconColors, at: CGPoint(x: px + p * 17, y: py + p * 4), pixel: p)
            }

            // The sliding block, one floor up.
            if !over {
                block(ctx, mover, x: left + CGFloat(mover.left) * cell, y: floorY(Double(floors.count)) - cell * 0.15,
                      w: CGFloat(mover.width) * cell, h: bh, face: true)
            }
        }
    }

    /// A floor: an ink outline with rounded corners, candy colour, a light top with a shine, a
    /// darker bottom, faint seams between the cells, and a little face.
    private func block(_ ctx: GraphicsContext, _ f: Floor, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, face: Bool) {
        let (fill, light, dark) = Self.tints[f.tint % Self.tints.count]
        let r = RoundedRectangle(cornerRadius: h * 0.22, style: .continuous).path(in: CGRect(x: x, y: y, width: w, height: h))
        ctx.fill(r, with: .color(fill))
        let e = max(2, h * 0.14)
        ctx.fill(Path(CGRect(x: x + e, y: y + e * 0.6, width: w - e * 2, height: e)), with: .color(light))
        ctx.fill(Path(CGRect(x: x + e, y: y + h - e * 1.7, width: w - e * 2, height: e)), with: .color(dark))
        ctx.fill(Path(CGRect(x: x + e * 1.2, y: y + e * 0.6, width: e * 1.6, height: e)), with: .color(.white))
        if f.width > 1 {
            let cw = w / CGFloat(f.width)
            for k in 1..<f.width {
                ctx.fill(Path(CGRect(x: x + cw * CGFloat(k) - 1, y: y + h * 0.3, width: 2, height: h * 0.4)), with: .color(dark.opacity(0.6)))
            }
        }
        if face {
            let cx = x + w / 2
            let eye = max(2, h * 0.13)
            ctx.fill(Path(CGRect(x: cx - eye * 3, y: y + h * 0.38, width: eye, height: eye * 1.6)), with: .color(Theme.ink))
            ctx.fill(Path(CGRect(x: cx + eye * 2, y: y + h * 0.38, width: eye, height: eye * 1.6)), with: .color(Theme.ink))
            ctx.fill(Path(CGRect(x: cx - eye * 0.5, y: y + h * 0.62, width: eye, height: eye * 0.8)), with: .color(Theme.ink))
            let blush = Color(hex: 0xF27BA0).opacity(0.7)
            ctx.fill(Path(CGRect(x: cx - eye * 5, y: y + h * 0.6, width: eye * 1.6, height: eye * 0.8)), with: .color(blush))
            ctx.fill(Path(CGRect(x: cx + eye * 3.4, y: y + h * 0.6, width: eye * 1.6, height: eye * 0.8)), with: .color(blush))
        }
        ctx.stroke(r, with: .color(Theme.ink), lineWidth: max(2, h * 0.09))
    }

    // MARK: Play

    private func tick() {
        let dt = 1.0 / 60
        // The camera follows the tower up, keeping room for the pet and the next block.
        let target = max(0, Double(floors.count) - 7)
        camera += (target - camera) * 0.12
        sparkle = max(0, sparkle - dt)
        landed = max(0, landed - dt * 5)
        chips = chips.compactMap { c in
            var c = c
            c.vy += 26 * dt
            c.drop += c.vy * dt
            c.spin += (c.left < mover.left ? -1 : 1) * 200 * dt
            return c.drop < 30 ? c : nil
        }
        guard running, !over else { return }
        acc += dt
        while acc >= interval {
            acc -= interval
            mover.left += dir
            if mover.left + mover.width >= Self.cols { mover.left = Self.cols - mover.width; dir = -1 }
            if mover.left <= 0 { mover.left = 0; dir = 1 }
        }
    }

    private func drop() {
        guard running, !over else { return }
        let top = floors[floors.count - 1]
        let lo = max(top.left, mover.left)
        let hi = min(top.left + top.width, mover.left + mover.width)
        let w = hi - lo
        let floorIndex = floors.count
        if w <= 0 {
            chips.append(Chip(left: mover.left, width: mover.width, floor: floorIndex, tint: mover.tint))
            over = true
            Sound.shared.play("bump")
            Haptics.tap(.heavy)
            let s = score
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(700))
                finish(false, s)
            }
            return
        }
        if mover.left < lo { chips.append(Chip(left: mover.left, width: lo - mover.left, floor: floorIndex, tint: mover.tint)) }
        if mover.left + mover.width > hi { chips.append(Chip(left: hi, width: mover.left + mover.width - hi, floor: floorIndex, tint: mover.tint)) }
        var placed = Floor(left: lo, width: w, tint: mover.tint)
        if w == mover.width {
            streak += 1
            score += 15
            sparkle = 0.6
            Sound.shared.play("pair", volume: 0.7)
            Haptics.tap(.medium)
            // Three perfect in a row: the block grows back by one.
            if streak % 3 == 0 && placed.width < 5 {
                if placed.left + placed.width < Self.cols { placed.width += 1 } else { placed.left -= 1; placed.width += 1 }
                Sound.shared.play("life_up", volume: 0.6)
            }
        } else {
            streak = 0
            score += 10
            Sound.shared.play("brick\(min(8, floors.count))", volume: 0.6)
            Haptics.tap(.light)
        }
        floors.append(placed)
        landed = 1
        if built >= Self.goal {
            over = true
            let s = score + 50
            Sound.shared.play("levelup")
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                finish(true, s)
            }
            return
        }
        // The next block comes in from alternating sides.
        let fromLeft = floors.count % 2 == 0
        mover = Floor(left: fromLeft ? 0 : Self.cols - placed.width, width: placed.width, tint: (mover.tint + 1) % Self.tints.count)
        dir = fromLeft ? 1 : -1
        acc = 0
    }
}
