import SwiftUI

/// Hue: a picture of colours blending from corner to corner, shuffled. Tap two squares to swap
/// them and put it back in order. The squares with a dot are already in place. Each level is a
/// bigger board.
struct HueGame: View {
    let level: Int
    let finish: (Bool, Int) -> Void

    @State private var order: [Int]          // order[place] = which colour sits there
    @State private var picked: Int?
    @State private var swaps = 0
    @State private var done = false
    private let cols: Int
    private let rows: Int
    private let colors: [Color]
    private let locked: Set<Int>

    private static let corners: [[UInt32]] = [
        [0xF7A8BD, 0xFFD45C, 0x8F7EF2, 0x9FE2C4],
        [0xEE6B6E, 0xFFE680, 0x546082, 0x82C8FF],
        [0xFFC49B, 0xB8E986, 0x9D8CF5, 0x6EBEFF],
        [0xFFFFFF, 0xF79646, 0x5A4DB8, 0x7CCB7A],
        [0xFFD45C, 0xF4A3B8, 0x413C78, 0x9FE2C4],
    ]

    init(level: Int, finish: @escaping (Bool, Int) -> Void) {
        self.level = level
        self.finish = finish
        let c = min(3 + level / 2, 6)
        let r = min(4 + (level - 1) / 2, 8)
        cols = c
        rows = r
        let k = Self.corners[(level - 1) % Self.corners.count].map { Self.rgb($0) }
        var cs: [Color] = []
        for y in 0..<r {
            for x in 0..<c {
                let fx = Double(x) / Double(c - 1), fy = Double(y) / Double(r - 1)
                var v = [0.0, 0.0, 0.0]
                for i in 0..<3 {
                    let top = k[0][i] * (1 - fx) + k[1][i] * fx
                    let bottom = k[2][i] * (1 - fx) + k[3][i] * fx
                    v[i] = top * (1 - fy) + bottom * fy
                }
                cs.append(Color(red: v[0], green: v[1], blue: v[2]))
            }
        }
        colors = cs
        // Corners stay put; from level 4, so does the middle of each edge row.
        var lock: Set<Int> = [0, c - 1, (r - 1) * c, r * c - 1]
        if level >= 4 { lock.insert(c / 2); lock.insert((r - 1) * c + c / 2) }
        locked = lock
        var rng = SeededRandom(seed: UInt64(level) &* 31_337)
        var free = (0..<(r * c)).filter { !lock.contains($0) }
        let places = free
        free.shuffle(using: &rng)
        var o = Array(0..<(r * c))
        for (i, p) in places.enumerated() { o[p] = free[i] }
        // Make sure nothing free starts in its own place.
        for p in places where o[p] == p {
            if let q = places.first(where: { $0 != p && o[$0] != p && o[p] != $0 }) { o.swapAt(p, q) }
        }
        _order = State(initialValue: o)
    }

    private static func rgb(_ hex: UInt32) -> [Double] {
        [Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255]
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("LV \(level)", dot: 3, color: Theme.yellow)
                Spacer()
                HudText("SWAPS \(swaps)", dot: 3)
            }
            GeometryReader { geo in
                let cell = min(geo.size.width / CGFloat(cols), geo.size.height / CGFloat(rows)).rounded(.down)
                let u = max(2, (cell / 14).rounded(.down))
                VStack(spacing: 0) {
                    ForEach(0..<rows, id: \.self) { y in
                        HStack(spacing: 0) {
                            ForEach(0..<cols, id: \.self) { x in
                                square(y * cols + x, size: cell, u: u)
                            }
                        }
                    }
                }
                .gameScreen()
                .frame(width: geo.size.width, height: geo.size.height)
            }
            Text(L.t("g.hue_line")).font(Theme.label(13)).foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
        }
    }

    private func square(_ place: Int, size: CGFloat, u: CGFloat) -> some View {
        let isPicked = picked == place
        return ZStack {
            Rectangle().fill(colors[order[place]])
            // A pixel bevel: light top and left, dark bottom and right.
            VStack(spacing: 0) {
                Rectangle().fill(.white.opacity(0.35)).frame(height: u)
                Spacer(minLength: 0)
                Rectangle().fill(.black.opacity(0.15)).frame(height: u)
            }
            HStack(spacing: 0) {
                Rectangle().fill(.white.opacity(0.25)).frame(width: u)
                Spacer(minLength: 0)
                Rectangle().fill(.black.opacity(0.12)).frame(width: u)
            }
            if locked.contains(place) {
                Rectangle().fill(Theme.ink).frame(width: u * 2, height: u * 2)
            }
            if isPicked {
                Notched(step: u * 2).stroke(Theme.ink, lineWidth: u * 1.5).padding(u)
                Notched(step: u * 2).stroke(Color.white, lineWidth: u * 0.75).padding(u * 2.2)
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(isPicked ? 0.9 : 1)
        .contentShape(Rectangle())
        .onTapGesture { tap(place) }
    }

    private func tap(_ place: Int) {
        guard !done, !locked.contains(place) else {
            if locked.contains(place) { Sound.shared.play("nope", volume: 0.4, gap: 0.15) }
            return
        }
        guard let first = picked else {
            picked = place
            Sound.shared.play("tap", volume: 0.5)
            return
        }
        picked = nil
        guard first != place else { return }
        order.swapAt(first, place)
        swaps += 1
        let home = (order[first] == first ? 1 : 0) + (order[place] == place ? 1 : 0)
        Sound.shared.play(home > 0 ? "home" : "swap", volume: 0.6)
        if home > 0 { Haptics.tap(.light, intensity: 0.6) }
        if order.enumerated().allSatisfy({ $0.offset == $0.element }) {
            done = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                finish(true, level)
            }
        }
    }
}
