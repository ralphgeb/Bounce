import SwiftUI

/// Hue: a picture of colours blending from corner to corner, shuffled. Tap a square, then
/// another, and they swap places. The squares with a pin are already home. Each level is a
/// bigger board.
struct HueGame: View {
    let level: Int
    let finish: (Bool, Int) -> Void

    @State private var order: [Int]          // order[place] = which colour sits there
    @State private var picked: Int?
    @State private var swaps = 0
    @State private var done = false
    @State private var wave = -1
    @State private var justHome: Set<Int> = []
    private let cols: Int
    private let rows: Int
    private let colors: [Color]
    private let locked: Set<Int>

    /// Corner colours for each level (top left, top right, bottom left, bottom right).
    private static let corners: [[UInt32]] = [
        [0xFF9EBB, 0xFFD45C, 0x8F7EF2, 0x6FD6B0],
        [0xFF7A7A, 0xFFE680, 0x5C6BC0, 0x5EC8FF],
        [0xFFB37A, 0xB8E986, 0xB07CF5, 0x4FA9F0],
        [0xFFF1C9, 0xF79646, 0x6A5AE0, 0x45B887],
        [0xFFD45C, 0xF472B6, 0x4B44A8, 0x7EE0C3],
        [0xA0E7FF, 0xFFA8D8, 0x7C6CF0, 0xFFC857],
    ]

    init(level: Int, finish: @escaping (Bool, Int) -> Void) {
        self.level = level
        self.finish = finish
        let c = min(3 + level / 2, 6)
        let r = min(4 + (level - 1) / 2, 8)
        cols = c
        rows = r
        let k = Self.corners[(level - 1) % Self.corners.count].map { Self.oklab($0) }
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
                cs.append(Self.color(oklab: v))
            }
        }
        colors = cs
        // Corners stay put; from level 4, so does the middle of the top and bottom rows.
        var lock: Set<Int> = [0, c - 1, (r - 1) * c, r * c - 1]
        if level >= 4 { lock.insert(c / 2); lock.insert((r - 1) * c + c / 2) }
        locked = lock
        var rng = SeededRandom(seed: UInt64(level) &* 31_337)
        let places = (0..<(r * c)).filter { !lock.contains($0) }
        var shuffled = places
        shuffled.shuffle(using: &rng)
        var o = Array(0..<(r * c))
        for (i, p) in places.enumerated() { o[p] = shuffled[i] }
        // Nothing free starts at home.
        for p in places where o[p] == p {
            if let q = places.first(where: { $0 != p && o[$0] != p && o[p] != $0 }) { o.swapAt(p, q) }
        }
        _order = State(initialValue: o)
    }

    // MARK: Colour maths (OKLab blends stay bright in the middle instead of going grey)

    private static func oklab(_ hex: UInt32) -> [Double] {
        func lin(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let r = lin(Double((hex >> 16) & 0xFF) / 255), g = lin(Double((hex >> 8) & 0xFF) / 255), b = lin(Double(hex & 0xFF) / 255)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s]
    }

    private static func color(oklab v: [Double]) -> Color {
        let l = pow(v[0] + 0.3963377774 * v[1] + 0.2158037573 * v[2], 3)
        let m = pow(v[0] - 0.1055613458 * v[1] - 0.0638541728 * v[2], 3)
        let s = pow(v[0] - 0.0894841775 * v[1] - 1.2914855480 * v[2], 3)
        func gam(_ c: Double) -> Double {
            let x = max(0, min(1, c))
            return x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055
        }
        return Color(red: gam(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
                     green: gam(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
                     blue: gam(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s))
    }

    // MARK: Board

    private var placed: Int { order.enumerated().filter { $0.offset == $0.element }.count }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("HOME \(placed)/\(order.count)", dot: 3, color: done ? Theme.mint : .white)
                Spacer()
                HudText("SWAPS \(swaps)", dot: 3)
            }
            GeometryReader { geo in
                let pad: CGFloat = 8
                let cell = min((geo.size.width - pad * 2) / CGFloat(cols), (geo.size.height - pad * 2) / CGFloat(rows)).rounded(.down)
                let gap = max(4, (cell * 0.1).rounded())
                ZStack(alignment: .topLeading) {
                    ForEach(0..<order.count, id: \.self) { colour in
                        let place = order.firstIndex(of: colour) ?? colour
                        tile(colour: colour, place: place, size: cell - gap)
                            .offset(x: CGFloat(place % cols) * cell + gap / 2,
                                    y: CGFloat(place / cols) * cell + gap / 2 + (wave == place / cols ? -8 : 0))
                            .zIndex(picked == place ? 2 : 1)
                    }
                }
                .frame(width: cell * CGFloat(cols), height: cell * CGFloat(rows), alignment: .topLeading)
                .padding(pad)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.paper))
                .gameScreen()
                .frame(width: geo.size.width, height: geo.size.height)
            }
            Text(L.t("g.hue_line")).font(Theme.label(13)).foregroundStyle(Theme.ink.opacity(0.7))
                .multilineTextAlignment(.center)
        }
    }

    private func tile(colour: Int, place: Int, size: CGFloat) -> some View {
        let isPicked = picked == place
        let pin = locked.contains(place)
        let r = max(8, size * 0.2)
        let fill = colors[colour]
        return ZStack {
            RoundedRectangle(cornerRadius: r, style: .continuous).fill(Theme.ink).offset(x: 3, y: isPicked ? 7 : 3)
            RoundedRectangle(cornerRadius: r, style: .continuous).fill(fill)
            // A soft shine on top and a shade at the bottom, like the pet's buttons.
            RoundedRectangle(cornerRadius: r * 0.6, style: .continuous)
                .fill(.white.opacity(0.35))
                .frame(width: size * 0.42, height: size * 0.12)
                .offset(x: -size * 0.16, y: -size * 0.3)
            RoundedRectangle(cornerRadius: r, style: .continuous)
                .strokeBorder(Theme.ink, lineWidth: 3)
            if pin {
                Circle().fill(.white).frame(width: size * 0.2, height: size * 0.2)
                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2.5))
            }
            if justHome.contains(place) {
                Icon("sparkle", dot: max(2, (size / 18).rounded(.down)))
            }
            if isPicked {
                RoundedRectangle(cornerRadius: r + 4, style: .continuous)
                    .strokeBorder(Theme.yellow, lineWidth: 4)
                    .padding(-6)
            }
        }
        .frame(width: size, height: size)
        .offset(y: isPicked ? -4 : 0)
        .contentShape(Rectangle())
        .onTapGesture { tap(place) }
        .animation(.spring(response: 0.28, dampingFraction: 0.75), value: order)
        .animation(.snappy(duration: 0.15), value: isPicked)
        .animation(.spring(response: 0.25, dampingFraction: 0.5), value: wave)
        .accessibilityLabel(pin ? "Pinned" : "Square \(place + 1)")
    }

    private func tap(_ place: Int) {
        guard !done else { return }
        if locked.contains(place) {
            Sound.shared.play("nope", volume: 0.4, gap: 0.15)
            Haptics.tap(.light, intensity: 0.4)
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
        var home: Set<Int> = []
        if order[first] == first { home.insert(first) }
        if order[place] == place { home.insert(place) }
        Sound.shared.play(home.isEmpty ? "swap" : "home", volume: 0.6)
        if !home.isEmpty {
            Haptics.tap(.light, intensity: 0.6)
            justHome = home
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(700))
                justHome.subtract(home)
            }
        }
        if order.enumerated().allSatisfy({ $0.offset == $0.element }) {
            done = true
            Task { @MainActor in
                // A little wave across the finished picture.
                for row in 0..<rows {
                    wave = row
                    try? await Task.sleep(for: .milliseconds(90))
                }
                wave = -1
                try? await Task.sleep(for: .milliseconds(300))
                finish(true, level)
            }
        }
    }
}
