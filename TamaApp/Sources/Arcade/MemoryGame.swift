import SwiftUI

/// Memory: 24 cards face down, 12 pairs of snacks, some of them look-alikes (an apple and a
/// strawberry, a cookie and a donut…). Turn two at a time; a pair stays up. The twist: every
/// second miss, your pet gets impatient and swaps two of the hidden cards (you see which two
/// move). Find them all in two minutes.
struct MemoryGame: View {
    let finish: (Bool, Int) -> Void

    private struct Card: Identifiable, Equatable {
        let id: Int
        let face: Int
    }

    private static let faces = ["apple", "strawberry", "cookie", "donut", "candy", "cupcake",
                                "fish", "sushi", "burger", "fries", "icecream", "pizza"]
    private static let length = 120.0
    private static let cols = 4
    private static let rows = 6

    @State private var deck: [Card] = (0..<24).map { Card(id: $0, face: $0 % 12) }.shuffled()
    @State private var up: Set<Int> = []          // card ids face up for this turn
    @State private var found: Set<Int> = []       // card ids matched
    @State private var left = Self.length
    @State private var busy = false
    @State private var over = false
    @State private var misses = 0
    @State private var tries = 0
    @State private var moving: Set<Int> = []
    @State private var shuffleNote = false
    private let timer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                HudText("PAIRS \(found.count / 2)/12", dot: 3, color: found.count == 24 ? Theme.mint : .white)
                Spacer()
                HudText("TIME \(Int(left.rounded(.up)))", dot: 3, color: left < 15 ? Theme.pink : .white)
            }
            HStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { i in
                    Circle().fill(i < misses % 2 ? Theme.pink : Theme.white)
                        .frame(width: 12, height: 12)
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                }
                Text(L.t("memory_shuffle_hint")).font(Theme.label(12)).foregroundStyle(Theme.muted)
                Spacer()
            }
            GeometryReader { geo in
                let gap: CGFloat = 8
                let cw = (geo.size.width - gap * CGFloat(Self.cols - 1)) / CGFloat(Self.cols)
                let ch = (geo.size.height - gap * CGFloat(Self.rows - 1)) / CGFloat(Self.rows)
                let side = min(cw, ch * 1.05).rounded(.down)
                let w = side * CGFloat(Self.cols) + gap * CGFloat(Self.cols - 1)
                let h = side * CGFloat(Self.rows) + gap * CGFloat(Self.rows - 1)
                ZStack(alignment: .topLeading) {
                    ForEach(Array(deck.enumerated()), id: \.element.id) { i, card in
                        cardView(card, size: side)
                            .offset(x: CGFloat(i % Self.cols) * (side + gap), y: CGFloat(i / Self.cols) * (side + gap))
                            .zIndex(moving.contains(card.id) ? 2 : 1)
                    }
                    if shuffleNote {
                        Text(L.t("memory_shuffled")).font(Theme.label(16))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .chunky(Theme.yellow, radius: 12)
                            .frame(width: w, height: h)
                            .transition(.scale.combined(with: .opacity))
                            .zIndex(3)
                    }
                }
                .frame(width: w, height: h, alignment: .topLeading)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    private func cardView(_ c: Card, size: CGFloat) -> some View {
        let shown = up.contains(c.id) || found.contains(c.id)
        let dot = max(2, (size / 13).rounded(.down))
        return Button { turn(c) } label: {
            ZStack {
                if shown {
                    Icon(Self.faces[c.face], dot: dot)
                } else {
                    back(dot: dot)
                }
            }
            .frame(width: size - 6, height: size - 6)
        }
        .buttonStyle(ChunkyStyle(fill: found.contains(c.id) ? Theme.mint : (shown ? Theme.white : Theme.lilac), radius: 12))
        // A flip: the card narrows to nothing and opens out again.
        .keyframeAnimator(initialValue: 1.0, trigger: shown) { view, w in
            view.scaleEffect(x: w, y: 1)
        } keyframes: { _ in
            LinearKeyframe(0.0, duration: 0.11)
            LinearKeyframe(1.0, duration: 0.13)
        }
        .scaleEffect(moving.contains(c.id) ? 1.12 : 1)
        .frame(width: size, height: size)
        .disabled(busy || shown || over)
        .accessibilityLabel(shown ? L.t("item." + Self.faces[c.face]) : "?")
    }

    /// The back of a card: a little checked pattern and a paw.
    private func back(dot: CGFloat) -> some View {
        ZStack {
            Canvas { ctx, s in
                let u = dot * 2
                var y: CGFloat = 0
                var row = 0
                while y < s.height {
                    var x: CGFloat = CGFloat(row % 2) * u
                    while x < s.width {
                        ctx.fill(Path(CGRect(x: x, y: y, width: u, height: u)), with: .color(.white.opacity(0.16)))
                        x += u * 2
                    }
                    y += u
                    row += 1
                }
            }
            PixelArt(rows: [".k.k.", "k.k.k", ".....", ".kkk.", "kkkkk", ".kkk."], colors: ["k": .white], pixel: dot)
        }
    }

    private func turn(_ c: Card) {
        up.insert(c.id)
        Sound.shared.play("flip", volume: 0.6)
        guard up.count == 2 else { return }
        tries += 1
        let pair = deck.filter { up.contains($0.id) }
        if pair.count == 2 && pair[0].face == pair[1].face {
            busy = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(300))
                found.formUnion(up)
                up = []
                busy = false
                Sound.shared.play("pair", volume: 0.7)
                Haptics.tap(.medium)
                if found.count == deck.count {
                    over = true
                    let score = 100 + Int(left) * 2 + max(0, 40 - tries) * 3
                    try? await Task.sleep(for: .milliseconds(300))
                    finish(true, score)
                }
            }
        } else {
            busy = true
            misses += 1
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(800))
                up = []
                if misses % 2 == 0 { await shuffleTwo() }
                busy = false
            }
        }
    }

    /// The twist: two hidden cards trade places, slowly enough to follow.
    private func shuffleTwo() async {
        let hidden = deck.indices.filter { !found.contains(deck[$0].id) }
        guard hidden.count >= 4 else { return }
        let a = hidden.randomElement()!
        var b = hidden.randomElement()!
        while b == a { b = hidden.randomElement()! }
        withAnimation(.snappy) { shuffleNote = true }
        moving = [deck[a].id, deck[b].id]
        Sound.shared.play("swap", volume: 0.7)
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.easeInOut(duration: 0.6)) { deck.swapAt(a, b) }
        try? await Task.sleep(for: .milliseconds(700))
        moving = []
        withAnimation(.snappy) { shuffleNote = false }
    }
}
