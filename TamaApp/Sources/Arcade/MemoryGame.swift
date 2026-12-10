import SwiftUI

/// Memory: sixteen cards face down, eight pairs of snacks. Turn two at a time; a pair stays
/// up. Find them all in 60 seconds.
struct MemoryGame: View {
    let finish: (Bool, Int) -> Void

    private static let faces = ["apple", "fish", "cookie", "candy", "strawberry", "donut", "sushi", "burger"]
    private static let length = 60.0

    @State private var deck: [Int] = (0..<16).map { $0 % 8 }.shuffled()
    @State private var up: Set<Int> = []
    @State private var found: Set<Int> = []
    @State private var left = Self.length
    @State private var busy = false
    @State private var over = false
    @State private var tries = 0
    private let timer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                HudText("PAIRS \(found.count / 2)/8", dot: 3)
                Spacer()
                HudText("TIME \(Int(left.rounded(.up)))", dot: 3, color: left < 10 ? Theme.pink : .white)
            }
            GeometryReader { geo in
                let gap: CGFloat = 10
                let cell = min((geo.size.width - gap * 3) / 4, (geo.size.height - gap * 3) / 4).rounded(.down)
                let dot = max(2, (cell / 14).rounded(.down))
                VStack(spacing: gap) {
                    ForEach(0..<4, id: \.self) { r in
                        HStack(spacing: gap) {
                            ForEach(0..<4, id: \.self) { c in
                                card(r * 4 + c, size: cell, dot: dot)
                            }
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .onReceive(timer) { _ in
            guard !over else { return }
            left -= 0.25
            if left <= 0 {
                over = true
                finish(false, found.count / 2 * 10)
            }
        }
    }

    private func card(_ i: Int, size: CGFloat, dot: CGFloat) -> some View {
        let shown = up.contains(i) || found.contains(i)
        return Button { turn(i) } label: {
            ZStack {
                if shown {
                    Icon(Self.faces[deck[i]], dot: dot)
                } else {
                    // The back: a little checked pattern and a question mark.
                    Canvas { ctx, s in
                        let u = dot * 2
                        var y: CGFloat = 0
                        var row = 0
                        while y < s.height {
                            var x: CGFloat = CGFloat(row % 2) * u
                            while x < s.width {
                                ctx.fill(Path(CGRect(x: x, y: y, width: u, height: u)), with: .color(.white.opacity(0.18)))
                                x += u * 2
                            }
                            y += u
                            row += 1
                        }
                    }
                    PixelText("?", dot: dot * 1.5, color: .white)
                }
            }
            .frame(width: size - 8, height: size - 8)
        }
        .buttonStyle(RetroButtonStyle(fill: found.contains(i) ? Theme.mint : (shown ? Theme.white : Theme.lilac), step: 5))
        .frame(width: size, height: size)
        .disabled(busy || shown || over)
        .accessibilityLabel(shown ? L.t("item." + Self.faces[deck[i]]) : "?")
    }

    private func turn(_ i: Int) {
        up.insert(i)
        Sound.shared.play("flip", volume: 0.6)
        guard up.count == 2 else { return }
        tries += 1
        let pair = Array(up)
        if deck[pair[0]] == deck[pair[1]] {
            found.formUnion(pair)
            up = []
            Sound.shared.play("pair", volume: 0.7)
            Haptics.tap(.medium)
            if found.count == 16 {
                over = true
                let score = 80 + Int(left) * 2 + max(0, 30 - tries) * 2
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    finish(true, score)
                }
            }
        } else {
            busy = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(650))
                up = []
                busy = false
            }
        }
    }
}
