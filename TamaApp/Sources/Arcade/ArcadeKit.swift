import SwiftUI

// The arcade's 8-bit look: boxes with stepped corners instead of round ones, hard drop shadows,
// the pixel font for every number, pixel arrows, a dark console around a bright game screen,
// and things that move in whole pixel steps.

/// The arcade games.
enum ArcadeGame: String, CaseIterable, Identifiable {
    case guess, catcher, maze, bounce, match, hue, memory, hop
    var id: String { rawValue }

    @MainActor var title: String { L.t("g." + rawValue) }
    @MainActor var line: String { L.t("g." + rawValue + "_line") }

    var color: Color {
        switch self {
        case .guess: return Theme.lilac
        case .catcher: return Theme.yellow
        case .maze: return Theme.mint
        case .bounce: return Theme.pink
        case .match: return Theme.peach
        case .hue: return Theme.sky
        case .memory: return Theme.lavender
        case .hop: return Color(hex: 0xB8E986)
        }
    }

    /// The music loop that plays under it.
    var song: String {
        switch self {
        case .maze: return "loop_maze"
        case .match, .hue, .memory: return "loop_calm"
        default: return "loop_arcade"
        }
    }

    /// Whether the best is a level reached rather than a score.
    var byLevel: Bool { self == .maze || self == .hue }

    /// The little picture on the game's card (10 × 10, icon colours).
    var art: [String] { ArcadeArt.cards[rawValue] ?? [] }
}

/// A rectangle with its corners stepped in, like a box drawn on an old console.
struct Notched: Shape {
    var step: CGFloat = 4

    func path(in r: CGRect) -> Path {
        let s = min(step, r.width / 4, r.height / 4)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + s, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.minY + s))
        p.closeSubpath()
        return p
    }
}

private struct RetroBox: ViewModifier {
    var fill: Color
    var step: CGFloat
    var shadow: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    Notched(step: step).fill(Theme.ink).offset(x: shadow, y: shadow)
                    Notched(step: step).fill(Theme.ink)
                    Notched(step: step).fill(fill).padding(3)
                    // A one-pixel highlight along the top, like a lit bevel.
                    Rectangle().fill(Color.white.opacity(0.45)).frame(height: 3)
                        .padding(.horizontal, step + 3).padding(.top, 3)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
            }
    }
}

extension View {
    /// A stepped-corner box with a hard shadow.
    func retro(_ fill: Color = Theme.white, step: CGFloat = 6, shadow: CGFloat = 4) -> some View {
        modifier(RetroBox(fill: fill, step: step, shadow: shadow))
    }

    /// A game screen: clipped to stepped corners with a thick ink frame.
    func gameScreen(step: CGFloat = 8) -> some View {
        self
            .clipShape(Notched(step: step))
            .overlay(Notched(step: step).stroke(Theme.ink, lineWidth: 4))
    }
}

/// A button that sinks into its shadow when pressed.
struct RetroButtonStyle: ButtonStyle {
    var fill: Color = Theme.yellow
    var step: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .foregroundStyle(Theme.ink)
            .retro(fill, step: step, shadow: down ? 0 : 4)
            .offset(x: down ? 4 : 0, y: down ? 4 : 0)
    }
}

/// A pixel arrow (no fonts, no symbols: drawn square by square).
struct PixelArrow: View {
    enum Way { case left, right, up, down }
    let way: Way
    var dot: CGFloat = 3
    var color: Color = Theme.ink

    var body: some View {
        let rows = ["...k...", "..kkk..", ".kkkkk.", "kkkkkkk", "..kkk..", "..kkk..", "..kkk.."]
        PixelArt(rows: rows, colors: ["k": color], pixel: dot)
            .rotationEffect(angle)
    }

    private var angle: Angle {
        switch way {
        case .up: return .zero
        case .right: return .degrees(90)
        case .down: return .degrees(180)
        case .left: return .degrees(270)
        }
    }
}

/// Four arrow buttons in a cross, like a console's control pad.
struct DPad: View {
    var size: CGFloat = 52
    let press: (PixelArrow.Way) -> Void

    var body: some View {
        VStack(spacing: 4) {
            key(.up)
            HStack(spacing: size + 8) {
                key(.left)
                key(.right)
            }
            key(.down)
        }
    }

    private func key(_ w: PixelArrow.Way) -> some View {
        Button {
            press(w)
        } label: {
            PixelArrow(way: w, dot: 3).frame(width: size, height: size * 0.8)
        }
        .buttonStyle(RetroButtonStyle(fill: Theme.white, step: 4))
        .accessibilityLabel(String(describing: w))
    }
}

/// Text for the dark console: the pixel font in white, with a dark drop shadow.
struct HudText: View {
    let text: String
    var dot: CGFloat = 2
    var color: Color = .white

    init(_ text: String, dot: CGFloat = 2, color: Color = .white) {
        self.text = text
        self.dot = dot
        self.color = color
    }

    var body: some View {
        ZStack {
            PixelText(text, dot: dot, color: Color.black.opacity(0.35)).offset(x: dot, y: dot)
            PixelText(text, dot: dot, color: color)
        }
    }
}

/// "TAP TO START", blinking, over a game that hasn't started.
struct PressStart: View {
    let start: () -> Void
    @State private var on = true
    private let blink = Timer.publish(every: 0.45, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.black.opacity(0.25)
            HudText(L.t("tap_start"), dot: 3)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .retro(Theme.night, step: 5)
                .opacity(on ? 1 : 0.15)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            Sound.shared.play("tap")
            start()
        }
        .onReceive(blink) { _ in on.toggle() }
    }
}

/// The ground in side views: grass with tufts on top of earth, all in pixel steps.
struct PixelGround: View {
    var unit: CGFloat = 4
    var scroll: CGFloat = 0

    var body: some View {
        Canvas { ctx, size in
            let u = unit
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xE2B07A)))
            ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: u * 3)), with: .color(Color(hex: 0x7CCB7A)))
            ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: u)), with: .color(Theme.ink))
            let shift = scroll.truncatingRemainder(dividingBy: u * 8)
            var x = -shift
            while x < size.width + u * 8 {
                let gx = (x / u).rounded(.down) * u
                ctx.fill(Path(CGRect(x: gx + u * 2, y: u * 3, width: u, height: u)), with: .color(Color(hex: 0x5DAE5B)))
                ctx.fill(Path(CGRect(x: gx + u * 5, y: u * 6, width: u * 2, height: u)), with: .color(Color(hex: 0xC8935E)))
                ctx.fill(Path(CGRect(x: gx + u, y: u * 9, width: u, height: u)), with: .color(Color(hex: 0xC8935E)))
                x += u * 8
            }
        }
        .accessibilityHidden(true)
    }
}

extension GraphicsContext {
    /// Draws pixel art from colour-letter rows inside a Canvas.
    func pixels(_ rows: [String], _ colors: [Character: Color], at origin: CGPoint, pixel: CGFloat) {
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                guard let c = colors[ch] else { continue }
                let r = CGRect(x: origin.x + CGFloat(x) * pixel, y: origin.y + CGFloat(y) * pixel,
                               width: pixel + 0.4, height: pixel + 0.4)
                fill(Path(r), with: .color(c))
            }
        }
    }
}

/// Numbers that repeat for everyone: the same mazes and puzzles at each level.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// What a game passes back when it ends.
struct ArcadeResult: Equatable {
    var won: Bool
    var score: Int
    var coins = 0
    var best = false
}

/// A game, full screen: the dark console, the title and close button, the game, and the
/// result card at the end.
struct ArcadeScreen: View {
    @Bindable var game: Game
    let kind: ArcadeGame
    @Environment(\.dismiss) private var dismiss
    @State private var result: ArcadeResult?
    @State private var round = 0

    var body: some View {
        ZStack {
            Theme.night.ignoresSafeArea()
            GridSky(night: true, cell: 24).opacity(0.6).ignoresSafeArea()
            VStack(spacing: 14) {
                header
                content
                    .id(round)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
            if let r = result {
                Color.black.opacity(0.45).ignoresSafeArea()
                resultCard(r)
                    .padding(28)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.22), value: result)
        .statusBarHidden()
        .onAppear { Sound.shared.music(kind.song) }
        .onDisappear { Sound.shared.music(nil) }
        .onChange(of: result) { _, r in
            Sound.shared.music(r == nil ? kind.song : nil)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                Sound.shared.play("tap", volume: 0.6)
                dismiss()
            } label: {
                PixelText("X", dot: 3).frame(width: 40, height: 36)
            }
            .buttonStyle(RetroButtonStyle(fill: Theme.white, step: 4))
            .accessibilityLabel(L.t("close"))
            HudText(kind.title, dot: 3)
                .lineLimit(1)
            Spacer(minLength: 0)
            let best = game.arcadeBest(kind.rawValue)
            if kind.byLevel {
                HudText("LV \(game.level(kind.rawValue))", dot: 2, color: Theme.yellow)
            } else if best > 0 {
                HudText("HI \(best)", dot: 2, color: Theme.yellow)
            }
        }
    }

    @ViewBuilder private var content: some View {
        let p = game.pet
        switch kind {
        case .guess: GuessGame(pet: p, finish: finish)
        case .catcher: CatchGame(pet: p, finish: finish)
        case .maze: MazeGame(pet: p, level: game.level("maze"), finish: finish)
        case .bounce: BounceGame(pet: p, finish: finish)
        case .match: MatchGame(finish: finish)
        case .hue: HueGame(level: game.level("hue"), finish: finish)
        case .memory: MemoryGame(finish: finish)
        case .hop: HopGame(pet: p, finish: finish)
        }
    }

    private func finish(_ won: Bool, _ score: Int) {
        guard result == nil else { return }
        let r = game.finishArcade(kind.rawValue, won: won, score: score)
        Sound.shared.play(won ? "win" : "sad")
        if won { Haptics.notify(.success) }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.5))
            result = ArcadeResult(won: won, score: score, coins: r.coins, best: r.best)
        }
    }

    private func resultCard(_ r: ArcadeResult) -> some View {
        VStack(spacing: 16) {
            HudText(r.won ? L.t("clear") : L.t("game_over"), dot: 4, color: r.won ? Theme.yellow : .white)
            PetSprite(species: game.pet.species, stage: game.pet.stage, mood: r.won ? .happy : .sad,
                      hat: game.pet.hat, pixel: 5, form: game.pet.form)
            HudText(kind.byLevel ? "LV \(r.score)" : "SCORE \(r.score)", dot: 3)
            if r.best && !kind.byLevel {
                HudText(L.t("new_best"), dot: 2, color: Theme.pink)
            }
            if r.coins > 0 {
                HStack(spacing: 6) {
                    Icon("coin", dot: 3)
                    HudText("+\(r.coins)", dot: 3, color: Theme.yellow)
                }
            }
            HStack(spacing: 12) {
                Button {
                    Sound.shared.play("tap")
                    result = nil
                    round += 1
                } label: {
                    Text(r.won && kind.byLevel ? L.t("next") : L.t("again"))
                        .font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 13)
                }
                .buttonStyle(RetroButtonStyle(fill: Theme.yellow))
                .disabled(!game.canPlay)
                .opacity(game.canPlay ? 1 : 0.5)
                Button {
                    Sound.shared.play("tap", volume: 0.6)
                    dismiss()
                } label: {
                    Text(L.t("done")).font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 13)
                }
                .buttonStyle(RetroButtonStyle(fill: Theme.white))
            }
            if !game.canPlay {
                Text(game.pet.asleep ? L.t("sleeping_now") : L.t("too_tired"))
                    .font(Theme.label(13)).foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(20)
        .frame(maxWidth: 380)
        .retro(Theme.night, step: 8)
    }
}

/// The pictures on the game cards, 10 × 10 in the icon colours.
enum ArcadeArt {
    static let cards: [String: [String]] = [
        "guess": [
            "..........", ".kk....kk.", "kak....kak", "kaak..kaak", "kaaakkaaak",
            "kaaakkaaak", "kaak..kaak", "kak....kak", ".kk....kk.", "..........",
        ],
        "catcher": [
            "....k.....", "...kyk....", "kkkyyykkk.", "kyyyyyyyk.", ".kyyyyyk..",
            "..kyyyk...", ".kyykyyk..", ".kyk.kyk..", ".kk...kk..", "..........",
        ],
        "maze": [
            "kkkkkkkkkk", "k...k....k", "k.k.k.kk.k", "k.k...k..k", "k.kkkkk.kk",
            "k.....k..k", "kkkk.kk.kk", "k......kyk", "k.kkkk..yk", "kkkkkkkkkk",
        ],
        "bounce": [
            "kkkkkkkkkk", "kppkmmkaak", "kkkkkkkkkk", "kyykeekllk", "kkkkkkkkkk",
            "..........", "....kk....", "...kwwk...", "...kwwk...", "..kkkkkk..",
        ],
        "match": [
            ".kk..kk...", "krrkkrrk..", "krrkkrrk..", ".kk..kk...", "...kk..kk.",
            "..kyykkeek", "..kyykkeek", "...kk..kk.", ".kk..kk...", "kllkkllk..",
        ],
        "hue": [
            "kkkkkkkkkk", "krrkaakyyk", "krrkaakyyk", "kkkkkkkkkk", "kppkmmkeek",
            "kppkmmkeek", "kkkkkkkkkk", "kllkmmkeek", "kllkmmkeek", "kkkkkkkkkk",
        ],
        "memory": [
            "kkkk..kkkk", "klllk.kwwk", "kl.lk.kwrk", "kll.k.kwwk", "kl.lk.kwwk",
            "kkkk..kkkk", "..........", "kkkk..kkkk", "kwyk..klll", "kkkk..kkkk",
        ],
        "hop": [
            "..........", "...kk.....", "..kbbk....", "..kbbbk...", "..kkkk....",
            "..........", ".......k..", "......kak.", ".....kaaak", "kkkkkkkkkk",
        ],
    ]
}
