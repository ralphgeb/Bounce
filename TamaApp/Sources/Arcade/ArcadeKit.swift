import SwiftUI

// The arcade looks just like the pet's own screens: the cream page with its grid, white rounded
// cards with a thick ink outline and a hard shadow, the pet's grid sky inside each game, the
// pixel font for numbers in little coloured badges, pixel arrows, and things moving in whole
// pixel steps.

/// The arcade games.
enum ArcadeGame: String, CaseIterable, Identifiable {
    case guess, catcher, maze, bounce, match, flap, memory, hop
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
        case .flap: return Theme.sky
        case .memory: return Theme.lavender
        case .hop: return Color(hex: 0xB9D97A)
        }
    }

    /// The music loop that plays under it.
    var song: String {
        switch self {
        case .maze: return "loop_maze"
        case .match, .memory: return "loop_calm"
        default: return "loop_arcade"
        }
    }

    /// Coins for a win. Playing costs half of it (and one energy box).
    var prize: Int {
        switch self {
        case .guess: return 10
        case .match, .memory, .flap: return 30
        default: return 20
        }
    }

    var fee: Int { prize / 2 }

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

extension View {
    /// A card in the pet game's style (kept under its old name for the games).
    func retro(_ fill: Color = Theme.white, step: CGFloat = 6, shadow: CGFloat = Theme.shadow) -> some View {
        chunky(fill, radius: max(10, step * 2.4), shadow: shadow)
    }

    /// A game's window, framed like the pet's screen on the home page: a rounded window with an
    /// ink outline, inside a white card.
    func gameScreen(step: CGFloat = 8) -> some View {
        self
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
            .padding(10)
            .chunky(Theme.white, radius: 20)
    }
}

/// The pet game's chunky button (kept under its old name for the games).
struct RetroButtonStyle: ButtonStyle {
    var fill: Color = Theme.yellow
    var step: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        ChunkyStyle(fill: fill, radius: max(10, step * 2.4)).makeBody(configuration: configuration)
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

/// Numbers and labels over a game: ink pixel letters, like the home screen. Given a colour, it
/// sits in a little badge of that colour (like GEN and DAY on the home page).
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
        if color == .white {
            PixelText(text, dot: dot)
        } else {
            PixelText(text, dot: dot)
                .padding(.horizontal, dot * 3).padding(.vertical, dot * 2.5)
                .chunky(color, radius: 8, shadow: 3)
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
            Color.white.opacity(0.35)
            PixelText(L.t("tap_start"), dot: 3)
                .padding(.horizontal, 16).padding(.vertical, 13)
                .chunky(Theme.yellow, radius: 12)
                .opacity(on ? 1 : 0.35)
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

/// Numbers that repeat for the same seed (a fixed maze for screenshots, the same puzzles).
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
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    @Environment(\.inPane) private var inPane
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }
    @State private var result: ArcadeResult?
    @State private var round = 0
    @State private var howTo = false
    /// Paid for this round (the fee and an energy box), and coins picked up during it.
    @State private var paid = false
    @State private var picked = 0

    var body: some View {
        ZStack {
            VStack(spacing: 14) {
                header
                if howTo {
                    HowToCard(kind: kind) {
                        Sound.shared.play("select")
                        HowToCard.markSeen(kind)
                        withAnimation(.snappy) { howTo = false }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else if !paid {
                    EntryCard(game: game, kind: kind, pay: pay) {
                        Game.shared.requestedShopTab = 3
                        Game.shared.requestedSheet = .shop
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                } else {
                    content
                        .id(round)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
            if let r = result {
                Theme.ink.opacity(0.35).ignoresSafeArea()
                resultCard(r)
                    .padding(28)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.22), value: result)
        // Full screen it gets a phone-shaped column; in the right-hand pane it fills the pane,
        // so the board always fits inside it.
        .modifier(FullScreenColumn(on: !inPane))
        .environment(\.layoutDirection, .leftToRight)
        .onAppear {
            Sound.shared.music(kind.song)
            if !HowToCard.seen(kind) { howTo = true }
            if game.demoAutoPay && !howTo {
                game.addCoins(kind.fee)
                game.addBoxes(1)
                pay()
            }
        }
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
                Image(systemName: "xmark").font(.system(size: 15, weight: .black)).frame(width: 40, height: 40)
            }
            .buttonStyle(RetroButtonStyle(fill: Theme.white, step: 4))
            .accessibilityLabel(L.t("close"))
            Text(kind.title).font(Theme.label(24)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Button {
                Sound.shared.play("tap", volume: 0.6)
                withAnimation(.snappy) { howTo.toggle() }
                if !howTo && paid { round += 1 }
            } label: {
                Text("?").font(Theme.label(20)).frame(width: 40, height: 40)
            }
            .buttonStyle(ChunkyStyle(fill: howTo ? Theme.yellow : Theme.white, radius: 10))
            .accessibilityLabel(L.t("how_to_play"))
            let best = game.arcadeBest(kind.rawValue)
            if best > 0 {
                HudText("HI \(best)", dot: 2, color: Theme.yellow)
            }
        }
    }

    @ViewBuilder private var content: some View {
        let p = game.pet
        switch kind {
        case .guess: GuessGame(pet: p, finish: finish)
        case .catcher: CatchGame(pet: p, finish: finish)
        case .maze: MazeGame(pet: p, seed: ProcessInfo.processInfo.arguments.contains("-demo") ? 42 : UInt64.random(in: 1...UInt64.max), finish: finish)
        case .bounce: BounceGame(pet: p, finish: finish, picked: { picked += $0 })
        case .match: MatchGame(finish: finish)
        case .flap: FlapGame(pet: p, finish: finish)
        case .memory: MemoryGame(finish: finish)
        case .hop: HopGame(pet: p, finish: finish)
        }
    }

    private func pay() {
        guard game.enterArcade(kind) else { return }
        picked = 0
        withAnimation(.snappy) { paid = true }
        round += 1
    }

    private func finish(_ won: Bool, _ score: Int) {
        guard result == nil else { return }
        let r = game.finishArcade(kind.rawValue, won: won, score: score, picked: picked)
        paid = false
        picked = 0
        Sound.shared.play(won ? "win" : "sad")
        if won { Haptics.notify(.success) }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.5))
            result = ArcadeResult(won: won, score: score, coins: r.coins, best: r.best)
        }
    }

    private func resultCard(_ r: ArcadeResult) -> some View {
        VStack(spacing: 16) {
            Text(r.won ? L.t("clear") : L.t("game_over")).font(Theme.label(28)).foregroundStyle(Theme.ink)
            ZStack(alignment: .bottom) {
                GridSky(cell: 10)
                Rectangle().fill(Theme.mint).frame(height: 10)
                    .overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
                PetSprite(species: game.pet.species, stage: game.pet.stage, mood: r.won ? .happy : .sad,
                          hat: game.pet.hat, pixel: 5, form: game.pet.form)
                    .padding(.bottom, 4)
            }
            .frame(height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
            HudText("SCORE \(r.score)", dot: 3, color: Theme.lavender)
            if r.best {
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
                    if game.entry(kind) == .ok { pay() }
                } label: {
                    VStack(spacing: 3) {
                        Text(L.t("again")).font(Theme.label(17))
                        HStack(spacing: 4) {
                            Icon("coin", dot: 1.5)
                            Text("\(kind.fee)").font(Theme.label(12))
                            Icon("bolt", dot: 1.5)
                            Text("1").font(Theme.label(12))
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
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
            EnergyRow(boxes: game.boxes, dot: 2)
        }
        .padding(20)
        .frame(maxWidth: 380)
        .chunky(Theme.white, radius: 24)
    }
}

/// How to play a game: a big picture, three steps each with a little picture, the goal and the
/// reward. Shown the first time a game opens, and from the ? button.
struct HowToCard: View {
    let kind: ArcadeGame
    let play: () -> Void

    static func seen(_ k: ArcadeGame) -> Bool { UserDefaults.standard.bool(forKey: "howto." + k.rawValue) }
    static func markSeen(_ k: ArcadeGame) { UserDefaults.standard.set(true, forKey: "howto." + k.rawValue) }

    /// A little picture for each step.
    private var icons: [String] {
        switch kind {
        case .guess: return ["ball", "bang", "heart"]
        case .catcher: return ["star", "ball", "skull"]
        case .maze: return ["bulb", "foot", "book"]
        case .bounce: return ["ball", "sparkle", "coin"]
        case .match: return ["apple", "candy", "sparkle"]
        case .flap: return ["heart", "clover", "coin"]
        case .memory: return ["cookie", "donut", "bang"]
        case .hop: return ["foot", "poop", "coin"]
        }
    }

    var body: some View {
        GeometryReader { geo in
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    PixelArt(rows: kind.art, colors: Art.iconColors(accent: Theme.yellow, second: Theme.sky), pixel: 6)
                        .padding(12)
                        .chunky(kind.color, radius: 16)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L.t("how_to_play")).font(Theme.label(13)).foregroundStyle(Theme.muted)
                        Text(kind.title).font(Theme.label(24))
                    }
                }
                ForEach(0..<3, id: \.self) { i in
                    HStack(alignment: .center, spacing: 12) {
                        ZStack {
                            Circle().fill(Theme.paper)
                            Icon(icons[i], dot: 2.5)
                        }
                        .frame(width: 44, height: 44)
                        .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2.5))
                        Text(L.t("g.\(kind.rawValue).s\(i + 1)")).font(Theme.body(15))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                HStack(alignment: .center, spacing: 10) {
                    Icon("star", dot: 2.5)
                    Text(L.t("g.\(kind.rawValue).goal")).font(Theme.label(15))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .chunky(Theme.yellow, radius: 14, shadow: 3)
                HStack(alignment: .center, spacing: 10) {
                    Icon("coin", dot: 2.5)
                    Text(L.t("g.reward", kind.fee, kind.prize)).font(Theme.body(13)).foregroundStyle(Theme.ink.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(action: play) {
                    Text(L.t("lets_play")).font(Theme.label(18)).frame(maxWidth: .infinity).padding(.vertical, 15)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.mint))
                .padding(.top, 4)
            }
            .padding(18)
            .chunky(Theme.white, radius: 24)
            .padding(.bottom, 8)
                .frame(minHeight: geo.size.height)
        }
        }
        .foregroundStyle(Theme.ink)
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
        "flap": [
            "kkk.......", "kek.......", "kek...kkk.", "kek...kek.", "kkk.kkkek.",
            "....kwwkek", "...kwwwkkk", "kkk.kkk...", "kek.......", "kek.......",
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

/// Energy boxes: one bolt per box, lit or empty.
struct EnergyRow: View {
    let boxes: Int
    var dot: CGFloat = 2

    var body: some View {
        HStack(spacing: dot * 2) {
            ForEach(0..<Game.maxBoxes, id: \.self) { i in
                Icon("bolt", dot: dot)
                    .padding(dot * 1.5)
                    .background(RoundedRectangle(cornerRadius: dot * 2.5).fill(i < boxes ? Theme.yellow : Theme.paper))
                    .overlay(RoundedRectangle(cornerRadius: dot * 2.5).strokeBorder(Theme.ink, lineWidth: max(1.5, dot * 0.9)))
                    .opacity(i < boxes ? 1 : 0.45)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(L.t("energy_boxes")): \(boxes)/\(Game.maxBoxes)")
    }
}

/// Before each game: what it costs (coins and an energy box) and what a win pays. Out of energy,
/// vitamins or electrolytes can be bought and given right here; out of coins, the coin shop.
struct EntryCard: View {
    @Bindable var game: Game
    let kind: ArcadeGame
    let pay: () -> Void
    let getCoins: () -> Void

    var body: some View {
        let entry = game.entry(kind)
        GeometryReader { geo in
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                PixelArt(rows: kind.art, colors: Art.iconColors(accent: Theme.yellow, second: Theme.sky), pixel: 7)
                    .padding(14)
                    .chunky(kind.color, radius: 18)
                Text(kind.title).font(Theme.label(26))
                HStack(spacing: 12) {
                    priceBox(L.t("entry_cost")) {
                        HStack(spacing: 6) {
                            Icon("coin", dot: 2.5)
                            PixelText("\(kind.fee)", dot: 2.5)
                            Text("+").font(Theme.label(16))
                            Icon("bolt", dot: 2.5)
                            PixelText("1", dot: 2.5)
                        }
                    }
                    priceBox(L.t("entry_win")) {
                        HStack(spacing: 6) {
                            Icon("coin", dot: 2.5)
                            PixelText("\(kind.prize)", dot: 2.5)
                        }
                    }
                }
                VStack(spacing: 8) {
                    EnergyRow(boxes: game.boxes, dot: 2.5)
                    HStack(spacing: 6) {
                        Icon("coin", dot: 2)
                        PixelText("\(game.coins)", dot: 2)
                    }
                }
                switch entry {
                case .ok:
                    Button(action: pay) {
                        Text(L.t("play_now")).font(Theme.label(20)).frame(maxWidth: .infinity).padding(.vertical, 16)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.mint))
                case .asleep:
                    note(game.pet.asleep ? L.t("sleeping_now") : L.t("too_tired"), Theme.peach)
                case .playedToday:
                    note(L.t("once_a_day"), Theme.sky)
                    PlusCard(compact: true)
                case .noEnergy:
                    note(L.t("no_energy"), Theme.peach)
                    HStack(spacing: 10) {
                        refill("vitamin")
                        refill("drink")
                    }
                case .noCoins:
                    note(L.t("no_coins"), Theme.peach)
                    Button(action: getCoins) {
                        Text(L.t("get_coins")).font(Theme.label(18)).frame(maxWidth: .infinity).padding(.vertical, 15)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.yellow))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .chunky(Theme.white, radius: 24)
            .padding(.bottom, 8)
                .frame(minHeight: geo.size.height)
        }
        }
        .foregroundStyle(Theme.ink)
    }

    private func priceBox<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(spacing: 8) {
            Text(title).font(Theme.label(12)).foregroundStyle(Theme.muted)
            content()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .chunky(Theme.paper, radius: 14, shadow: 3)
    }

    private func note(_ text: String, _ fill: Color) -> some View {
        Text(text).font(Theme.label(14)).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(12)
            .chunky(fill, radius: 14, shadow: 3)
    }

    /// Buy vitamins or electrolytes and give them now (or use one you already have).
    private func refill(_ id: String) -> some View {
        let item = Item.find(id)
        let have = game.count(id)
        return Button {
            if have > 0, let item { game.feed(item) } else { game.buyAndUse(id) }
            Haptics.notify(.success)
        } label: {
            VStack(spacing: 5) {
                Icon(id, dot: 3.5).frame(height: 36)
                Text(L.t("item." + id)).font(Theme.label(13)).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 3) {
                    Icon("bolt", dot: 1.5)
                    Text("+\(item?.boxes ?? 0)").font(Theme.label(12))
                }
                if have > 0 {
                    Text(L.t("use_one", have)).font(Theme.label(12))
                } else {
                    HStack(spacing: 3) {
                        Icon("coin", dot: 1.5)
                        Text("\(item?.price ?? 0)").font(Theme.label(12))
                    }
                    .opacity(game.coins >= (item?.price ?? 0) ? 1 : 0.45)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        }
        .buttonStyle(ChunkyStyle(fill: Theme.white))
    }
}


/// A game played full screen: the phone-shaped column, without the status bar.
private struct FullScreenColumn: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on {
            content.appColumn().statusBarHidden()
        } else {
            content
        }
    }
}
