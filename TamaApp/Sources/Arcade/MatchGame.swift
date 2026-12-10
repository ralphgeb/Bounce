import SwiftUI

/// Match: a 7 × 7 board of snacks. Swipe one into its neighbour; three or more in a line clear,
/// the rest drop down, and chains score double, triple… 20 moves, 600 points to win.
struct MatchGame: View {
    let finish: (Bool, Int) -> Void

    private struct Tile: Identifiable, Equatable {
        let id: Int
        var kind: Int
        var flash = false
    }

    private static let n = 7
    private static let kinds = ["apple", "fish", "cookie", "candy", "strawberry", "donut"]
    private static let goal = 600
    private static let moveCount = 20

    @State private var grid: [[Tile?]] = []
    @State private var nextID = 0
    @State private var score = 0
    @State private var moves = Self.moveCount
    @State private var busy = false
    @State private var over = false
    @State private var chainShown = 0
    @State private var selected: (Int, Int)?

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("\(score)/\(Self.goal)", dot: 3, color: score >= Self.goal ? Theme.yellow : .white)
                Spacer()
                HudText("MOVES \(moves)", dot: 3, color: moves <= 3 ? Theme.pink : .white)
            }
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height)
                let cell = (side / CGFloat(Self.n)).rounded(.down)
                let dot = max(2, (cell / 12).rounded(.down))
                ZStack(alignment: .topLeading) {
                    checker(cell: cell)
                    ForEach(tiles, id: \.tile.id) { item in
                        tileView(item.tile, dot: dot, cell: cell, picked: selected.map { $0 == (item.r, item.c) } ?? false)
                            .offset(x: CGFloat(item.c) * cell, y: CGFloat(item.r) * cell)
                    }
                    if chainShown > 1 {
                        HudText("CHAIN X\(chainShown)", dot: 3, color: Theme.yellow)
                            .padding(10).retro(Theme.night, step: 5)
                            .frame(width: cell * CGFloat(Self.n), height: cell * CGFloat(Self.n))
                            .transition(.scale)
                    }
                }
                .frame(width: cell * CGFloat(Self.n), height: cell * CGFloat(Self.n))
                .gameScreen()
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onEnded { v in
                    let c = Int(v.startLocation.x / cell), r = Int(v.startLocation.y / cell)
                    let dx = v.translation.width, dy = v.translation.height
                    guard r >= 0, c >= 0, r < Self.n, c < Self.n else { return }
                    if max(abs(dx), abs(dy)) < 12 {
                        tap(r, c)
                    } else if abs(dx) > abs(dy) {
                        swap(r, c, r, c + (dx > 0 ? 1 : -1))
                    } else {
                        swap(r, c, r + (dy > 0 ? 1 : -1), c)
                    }
                })
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .onAppear { if grid.isEmpty { fill() } }
    }

    private var tiles: [(r: Int, c: Int, tile: Tile)] {
        var out: [(Int, Int, Tile)] = []
        for (r, row) in grid.enumerated() {
            for (c, t) in row.enumerated() { if let t { out.append((r, c, t)) } }
        }
        return out.map { (r: $0.0, c: $0.1, tile: $0.2) }
    }

    private func checker(cell: CGFloat) -> some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.paper))
            for r in 0..<Self.n {
                for c in 0..<Self.n where (r + c) % 2 == 0 {
                    ctx.fill(Path(CGRect(x: CGFloat(c) * cell, y: CGFloat(r) * cell, width: cell, height: cell)), with: .color(Color(hex: 0xF3E6D2)))
                }
            }
        }
    }

    private func tileView(_ t: Tile, dot: CGFloat, cell: CGFloat, picked: Bool) -> some View {
        ZStack {
            if picked {
                Notched(step: dot * 2).stroke(Theme.ink, lineWidth: dot)
                    .padding(dot)
            }
            if t.flash {
                Notched(step: dot * 2).fill(Color.white).padding(dot)
            } else {
                Icon(Self.kinds[t.kind], dot: dot)
            }
        }
        .frame(width: cell, height: cell)
        .animation(.linear(duration: 0.12), value: t)
    }

    // MARK: Rules

    private func make(_ kind: Int) -> Tile {
        nextID += 1
        return Tile(id: nextID, kind: kind)
    }

    private func fill() {
        var g: [[Tile?]] = Array(repeating: Array(repeating: nil, count: Self.n), count: Self.n)
        for r in 0..<Self.n {
            for c in 0..<Self.n {
                var k = Int.random(in: 0..<Self.kinds.count)
                while (c >= 2 && g[r][c - 1]?.kind == k && g[r][c - 2]?.kind == k) ||
                        (r >= 2 && g[r - 1][c]?.kind == k && g[r - 2][c]?.kind == k) {
                    k = Int.random(in: 0..<Self.kinds.count)
                }
                g[r][c] = make(k)
            }
        }
        grid = g
    }

    private func tap(_ r: Int, _ c: Int) {
        guard !busy, !over else { return }
        if let s = selected {
            let (sr, sc) = s
            selected = nil
            if abs(sr - r) + abs(sc - c) == 1 { swap(sr, sc, r, c) }
            return
        }
        selected = (r, c)
        Sound.shared.play("tap", volume: 0.5)
    }

    private func swap(_ r1: Int, _ c1: Int, _ r2: Int, _ c2: Int) {
        guard !busy, !over, r2 >= 0, c2 >= 0, r2 < Self.n, c2 < Self.n else { return }
        selected = nil
        busy = true
        withAnimation(.linear(duration: 0.12)) {
            let a = grid[r1][c1]
            grid[r1][c1] = grid[r2][c2]
            grid[r2][c2] = a
        }
        Sound.shared.play("swap", volume: 0.6)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(140))
            if matches().isEmpty {
                withAnimation(.linear(duration: 0.12)) {
                    let a = grid[r1][c1]
                    grid[r1][c1] = grid[r2][c2]
                    grid[r2][c2] = a
                }
                Sound.shared.play("nope", volume: 0.5)
                busy = false
                return
            }
            moves -= 1
            await resolve()
            busy = false
            if moves <= 0 || score >= Self.goal * 2 {
                over = true
                try? await Task.sleep(for: .milliseconds(300))
                finish(score >= Self.goal, score)
            } else if !hasMove() {
                fill()
            }
        }
    }

    private func matches() -> Set<[Int]> { Self.matches(in: grid) }

    private static func matches(in grid: [[Tile?]]) -> Set<[Int]> {
        var out = Set<[Int]>()
        for r in 0..<Self.n {
            for c in 0..<Self.n {
                guard let k = grid[r][c]?.kind else { continue }
                if c + 2 < Self.n, grid[r][c + 1]?.kind == k, grid[r][c + 2]?.kind == k {
                    var e = c
                    while e < Self.n, grid[r][e]?.kind == k { out.insert([r, e]); e += 1 }
                }
                if r + 2 < Self.n, grid[r + 1][c]?.kind == k, grid[r + 2][c]?.kind == k {
                    var e = r
                    while e < Self.n, grid[e][c]?.kind == k { out.insert([e, c]); e += 1 }
                }
            }
        }
        return out
    }

    private func resolve() async {
        var chain = 0
        while true {
            let found = matches()
            if found.isEmpty { break }
            chain += 1
            chainShown = chain
            score += found.count * 10 * chain
            Sound.shared.play("chain\(min(8, chain))", volume: 0.7)
            Haptics.tap(chain > 1 ? .medium : .light)
            // Blink twice, like an old handheld, then vanish.
            for i in 0..<4 {
                for p in found { grid[p[0]][p[1]]?.flash = i % 2 == 0 }
                try? await Task.sleep(for: .milliseconds(70))
            }
            for p in found { grid[p[0]][p[1]] = nil }
            // Drop and refill.
            withAnimation(.linear(duration: 0.16)) {
                for c in 0..<Self.n {
                    var column: [Tile] = []
                    for r in (0..<Self.n).reversed() { if let t = grid[r][c] { column.append(t) } }
                    for r in (0..<Self.n).reversed() {
                        let i = Self.n - 1 - r
                        grid[r][c] = i < column.count ? column[i] : make(Int.random(in: 0..<Self.kinds.count))
                    }
                }
            }
            Sound.shared.play("drop", volume: 0.4)
            try? await Task.sleep(for: .milliseconds(200))
        }
        withAnimation { chainShown = 0 }
    }

    /// Whether any swap would make a line.
    private func hasMove() -> Bool {
        var grid = grid
        for r in 0..<Self.n {
            for c in 0..<Self.n {
                for (dr, dc) in [(0, 1), (1, 0)] where r + dr < Self.n && c + dc < Self.n {
                    let a = grid[r][c]
                    grid[r][c] = grid[r + dr][c + dc]
                    grid[r + dr][c + dc] = a
                    let ok = !Self.matches(in: grid).isEmpty
                    grid[r + dr][c + dc] = grid[r][c]
                    grid[r][c] = a
                    if ok { return true }
                }
            }
        }
        return false
    }
}
