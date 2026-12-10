import SwiftUI

/// A maze of brick walls, seen from above. Your pet (its head from above: a round face and its
/// ears) has to find the star before time runs out. It's pitch dark: your pet carries a torch, so
/// you only see a beam ahead of it (and the squares right beside it), and the light stops at
/// walls. Squares you've walked stay faintly on the map. Swipe or use the pad: the pet slides
/// until a wall or a turning. Every game is a new maze of the same size, so it's always as hard.
struct MazeGame: View {
    let pet: Pet
    let finish: (Bool, Int) -> Void

    @State private var maze: Grid
    @State private var pos: Point
    @State private var seen: Set<Int> = []
    @State private var moves = 0
    @State private var left: Double
    @State private var sliding = false
    @State private var queued: PixelArrow.Way?
    @State private var over = false
    @State private var twinkle = false
    @State private var facing: PixelArrow.Way = .up
    private let timer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    struct Point: Hashable { var x: Int; var y: Int }

    /// Walls and floor, in squares (walls between rooms take a square, as in the old games).
    struct Grid {
        let w: Int
        let h: Int
        var wall: [Bool]
        var start = Point(x: 1, y: 1)
        var exit = Point(x: 1, y: 1)

        func isWall(_ x: Int, _ y: Int) -> Bool {
            x < 0 || y < 0 || x >= w || y >= h || wall[y * w + x]
        }

        /// A winding maze: rooms carved from the bottom left, the star at the room that's the
        /// longest walk away. The same size every time; only the layout changes.
        static let rooms = (w: 6, h: 8)
        static let seconds = 80.0

        static func make(seed: UInt64) -> Grid {
            let cw = rooms.w
            let ch = rooms.h
            var g = Grid(w: cw * 2 + 1, h: ch * 2 + 1, wall: Array(repeating: true, count: (cw * 2 + 1) * (ch * 2 + 1)))
            var rng = SeededRandom(seed: seed)
            var visited = Array(repeating: false, count: cw * ch)
            var stack = [(0, ch - 1)]
            visited[(ch - 1) * cw] = true
            g.wall[(2 * (ch - 1) + 1) * g.w + 1] = false
            while let top = stack.last {
                let (cx, cy) = top
                var next: [(Int, Int)] = []
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    let nx = cx + dx, ny = cy + dy
                    if nx >= 0, ny >= 0, nx < cw, ny < ch, !visited[ny * cw + nx] { next.append((nx, ny)) }
                }
                if next.isEmpty { stack.removeLast(); continue }
                let (nx, ny) = next[Int(rng.next() % UInt64(next.count))]
                visited[ny * cw + nx] = true
                g.wall[(2 * ny + 1) * g.w + (2 * nx + 1)] = false
                g.wall[(cy + ny + 1) * g.w + (cx + nx + 1)] = false
                stack.append((nx, ny))
            }
            g.start = Point(x: 1, y: g.h - 2)
            // The farthest square by walking.
            var dist = Array(repeating: -1, count: g.w * g.h)
            var queue = [g.start]
            dist[g.start.y * g.w + g.start.x] = 0
            var far = g.start
            var i = 0
            while i < queue.count {
                let p = queue[i]; i += 1
                let d = dist[p.y * g.w + p.x]
                if d > dist[far.y * g.w + far.x] { far = p }
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    let q = Point(x: p.x + dx, y: p.y + dy)
                    if !g.isWall(q.x, q.y) && dist[q.y * g.w + q.x] < 0 {
                        dist[q.y * g.w + q.x] = d + 1
                        queue.append(q)
                    }
                }
            }
            g.exit = far
            return g
        }
    }

    init(pet: Pet, seed: UInt64 = UInt64.random(in: 1...UInt64.max), finish: @escaping (Bool, Int) -> Void) {
        self.pet = pet
        self.finish = finish
        let g = Grid.make(seed: seed)
        _maze = State(initialValue: g)
        _pos = State(initialValue: g.start)
        _left = State(initialValue: Grid.seconds)
    }

    /// How far the torch reaches.
    private static let reach = 5

    /// What the torch lights: 1 is bright, less is the dim end of the beam or the glow beside the
    /// pet. A square is lit only if a straight line to it from the pet doesn't pass a wall.
    private func lit() -> [Int: Double] {
        var out: [Int: Double] = [pos.y * maze.w + pos.x: 1]
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            let x = pos.x + dx, y = pos.y + dy
            if x >= 0, y >= 0, x < maze.w, y < maze.h { out[y * maze.w + x] = 0.55 }
        }
        let (fx, fy) = delta(facing)
        for f in 1...Self.reach {
            let spread = f / 2
            for sd in -spread...spread {
                let x = pos.x + fx * f + (fy != 0 ? sd : 0)
                let y = pos.y + fy * f + (fx != 0 ? sd : 0)
                guard x >= 0, y >= 0, x < maze.w, y < maze.h, clear(to: x, y) else { continue }
                let b = f >= Self.reach ? 0.5 : (f == Self.reach - 1 || abs(sd) == spread && spread > 0 ? 0.8 : 1)
                out[y * maze.w + x] = max(out[y * maze.w + x] ?? 0, b)
            }
        }
        return out
    }

    /// Whether light gets from the pet to a square without crossing a wall on the way.
    private func clear(to x: Int, _ y: Int) -> Bool {
        let steps = max(abs(x - pos.x), abs(y - pos.y)) * 3
        guard steps > 0 else { return true }
        for i in 1..<steps {
            let t = Double(i) / Double(steps)
            let cx = Int((Double(pos.x) + 0.5 + Double(x - pos.x) * t).rounded(.down))
            let cy = Int((Double(pos.y) + 0.5 + Double(y - pos.y) * t).rounded(.down))
            if cx == x && cy == y { break }
            if maze.isWall(cx, cy) { return false }
        }
        return true
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("MOVES \(moves)", dot: 3)
                Spacer()
                HudText("TIME \(Int(left.rounded(.up)))", dot: 3, color: left < 10 ? Theme.pink : .white)
            }
            GeometryReader { geo in
                let tile = (min(geo.size.width / CGFloat(maze.w), geo.size.height / CGFloat(maze.h))).rounded(.down)
                let bw = tile * CGFloat(maze.w)
                let bh = tile * CGFloat(maze.h)
                board(tile: tile)
                    .frame(width: bw, height: bh)
                    .gameScreen(step: max(4, tile / 3))
                    .frame(width: geo.size.width, height: geo.size.height)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 14).onEnded { v in
                let dx = v.translation.width, dy = v.translation.height
                if abs(dx) > abs(dy) { go(dx > 0 ? .right : .left) } else { go(dy > 0 ? .down : .up) }
            })
            DPad(size: 50) { go($0) }
                .disabled(over)
        }
        .onAppear { look() }
        .onReceive(timer) { _ in
            twinkle.toggle()
            guard !over else { return }
            left -= 0.25
            if left <= 0 {
                over = true
                finish(false, 0)
            }
        }
    }

    // MARK: Drawing

    private func board(tile t: CGFloat) -> some View {
        let wallColor = Color(hex: 0x7F70E0)
        let mortar = Color(hex: 0x5A4DB8)
        let floor = Theme.sky
        let dark = Theme.night
        let top = Art.top(pet.species)
        let colors = Art.colors(pet.species, form: pet.form)
        let star = Art.icon("star")
        let px = t / 14
        let light = lit()
        return Canvas { ctx, _ in
            for y in 0..<maze.h {
                for x in 0..<maze.w {
                    let r = CGRect(x: CGFloat(x) * t, y: CGFloat(y) * t, width: t + 0.5, height: t + 0.5)
                    let b = light[y * maze.w + x] ?? 0
                    let edge = b > 0 && b < 0.7
                    let known = seen.contains(y * maze.w + x)
                    ctx.fill(Path(r), with: .color(dark))
                    if b == 0 && !known { continue }
                    var c = ctx
                    c.opacity = b > 0 ? max(0.75, b) : 0.22
                    if maze.isWall(x, y) {
                        c.fill(Path(r), with: .color(wallColor))
                        // Bricks: a mortar line across the middle and offset joints.
                        let m = max(1, (t / 10).rounded())
                        c.fill(Path(CGRect(x: r.minX, y: r.minY + t / 2 - m / 2, width: t, height: m)), with: .color(mortar))
                        c.fill(Path(CGRect(x: r.minX, y: r.maxY - m, width: t, height: m)), with: .color(mortar))
                        c.fill(Path(CGRect(x: r.minX + t / 2, y: r.minY, width: m, height: t / 2)), with: .color(mortar))
                        c.fill(Path(CGRect(x: r.minX + t / 4, y: r.minY + t / 2, width: m, height: t / 2)), with: .color(mortar))
                        c.fill(Path(CGRect(x: r.minX, y: r.minY, width: t, height: m)), with: .color(.white.opacity(0.35)))
                    } else {
                        c.fill(Path(r), with: .color(floor))
                        let m = max(1, (t / 12).rounded())
                        c.fill(Path(CGRect(x: r.minX, y: r.minY, width: m, height: m)), with: .color(Theme.skyGrid))
                    }
                    if edge {
                        // A dithered edge to the light: every other little square dark.
                        let n = 4
                        let s = t / CGFloat(n)
                        for j in 0..<n {
                            for i in 0..<n where (i + j + x + y) % 2 == 0 {
                                ctx.fill(Path(CGRect(x: r.minX + CGFloat(i) * s, y: r.minY + CGFloat(j) * s, width: s + 0.3, height: s + 0.3)),
                                         with: .color(dark))
                            }
                        }
                    }
                }
            }
            // The star, only when the torch is on it.
            let e = maze.exit
            if light[e.y * maze.w + e.x] != nil {
                let sp = t / 9
                let o = CGPoint(x: CGFloat(e.x) * t + (t - 8 * sp) / 2, y: CGFloat(e.y) * t + (t - 8 * sp) / 2 - (twinkle ? sp : 0))
                ctx.pixels(star, Art.iconColors(accent: Theme.yellow), at: o, pixel: sp)
            }
            // The pet, from above, turned the way it's going.
            var pc = ctx
            let cx = CGFloat(pos.x) * t + t / 2
            let cy = CGFloat(pos.y) * t + t / 2
            pc.translateBy(x: cx, y: cy)
            pc.rotate(by: angle(facing))
            pc.pixels(top, colors, at: CGPoint(x: -7 * px, y: -7 * px), pixel: px)
        }
        .animation(nil, value: pos)
    }

    private func angle(_ w: PixelArrow.Way) -> Angle {
        switch w {
        case .up: return .zero
        case .right: return .degrees(90)
        case .down: return .degrees(180)
        case .left: return .degrees(270)
        }
    }

    // MARK: Moving

    private func delta(_ w: PixelArrow.Way) -> (Int, Int) {
        switch w {
        case .up: return (0, -1)
        case .down: return (0, 1)
        case .left: return (-1, 0)
        case .right: return (1, 0)
        }
    }

    private func go(_ w: PixelArrow.Way) {
        guard !over else { return }
        if sliding { queued = w; return }
        let (dx, dy) = delta(w)
        guard !maze.isWall(pos.x + dx, pos.y + dy) else {
            facing = w          // turns to shine the torch that way
            Sound.shared.play("nope", volume: 0.4, gap: 0.12)
            Haptics.tap(.light, intensity: 0.4)
            return
        }
        sliding = true
        facing = w
        moves += 1
        Sound.shared.play("tap", volume: 0.35, gap: 0.05)
        Task { @MainActor in
            while true {
                pos = Point(x: pos.x + dx, y: pos.y + dy)
                look()
                if pos == maze.exit {
                    over = true
                    sliding = false
                    Haptics.notify(.success)
                    finish(true, Int(left.rounded(.up)))
                    return
                }
                try? await Task.sleep(for: .milliseconds(55))
                if maze.isWall(pos.x + dx, pos.y + dy) { break }
                // Stop at a turning.
                let sideA = dx == 0 ? !maze.isWall(pos.x - 1, pos.y) : !maze.isWall(pos.x, pos.y - 1)
                let sideB = dx == 0 ? !maze.isWall(pos.x + 1, pos.y) : !maze.isWall(pos.x, pos.y + 1)
                if sideA || sideB { break }
            }
            sliding = false
            if let q = queued {
                queued = nil
                go(q)
            }
        }
    }

    /// Remembers the squares walked on, so your path stays faintly on the map.
    private func look() {
        seen.insert(pos.y * maze.w + pos.x)
    }
}
