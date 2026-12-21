import SwiftUI

/// Big moments over the home screen: hatching, growing up, a friend's visit, goodbye, how to play.
struct OverlayView: View {
    @Bindable var game: Game
    let overlay: Overlay
    /// How much of the screen the keyboard covers: the card moves up above it (naming a pet).
    @State private var keyboard: CGFloat = 0

    var body: some View {
        ZStack {
            Theme.ink.opacity(0.55).ignoresSafeArea()
            Group {
                switch overlay {
                case .hatch: HatchCard(game: game)
                case .evolve(let from, let to): EvolveCard(game: game, from: from, to: to)
                case .death(let m): GoodbyeCard(game: game, memory: m)
                case .visit(let f, let came): VisitCard(game: game, friend: f, came: came)
                case .tutorial: TutorialCard(game: game)
                case .away(let r): AwayCard(game: game, report: r)
                case .sage: SageCard(game: game)
                }
            }
            .padding(20)
            .frame(maxWidth: 460)
            .padding(.bottom, keyboard)
        }
        .foregroundStyle(Theme.ink)
        .animation(.easeOut(duration: 0.25), value: keyboard)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            keyboard = Self.covered(note)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboard = 0
        }
    }

    /// The keyboard's height over the bottom of the screen, less the home-bar space the card
    /// already keeps clear of.
    @MainActor private static func covered(_ note: Notification) -> CGFloat {
        guard let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return 0 }
        let screen = UIScreen.main.bounds
        // A floating or split keyboard on an iPad doesn't sit along the bottom: leave the card be.
        guard end.maxY >= screen.maxY - 1, end.width >= screen.width - 1 else { return 0 }
        let over = max(0, screen.maxY - end.minY)
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        return max(0, over - (window?.safeAreaInsets.bottom ?? 0))
    }
}

/// A sky window for the big moments.
struct SkyWindow<Content: View>: View {
    var night = false
    var height: CGFloat = 230
    @ViewBuilder var content: Content

    var body: some View {
        ZStack(alignment: .bottom) {
            GridSky(night: night, cell: 20)
            Rectangle().fill(Theme.mint).frame(height: 14).overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
            content.padding(.bottom, 14)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: Theme.border))
    }
}

struct Sparkles: View {
    let beat: Int
    var body: some View {
        Canvas { ctx, s in
            let spots: [(CGFloat, CGFloat)] = [(0.15, 0.2), (0.8, 0.18), (0.25, 0.65), (0.75, 0.6), (0.5, 0.1), (0.9, 0.4), (0.1, 0.42)]
            for (i, p) in spots.enumerated() where (beat + i) % 3 != 0 {
                let d: CGFloat = (beat + i) % 2 == 0 ? 8 : 5
                ctx.fill(Path(CGRect(x: p.0 * s.width, y: p.1 * s.height, width: d, height: d)), with: .color(i % 2 == 0 ? Theme.yellow : Theme.white))
            }
        }
        .allowsHitTesting(false)
    }
}

struct BigButton: View {
    let title: String
    var fill: Color = Theme.yellow
    let run: () -> Void
    var body: some View {
        Button(action: run) {
            Text(title).font(Theme.label(18)).frame(maxWidth: .infinity).padding(.vertical, 15)
        }
        .buttonStyle(ChunkyStyle(fill: fill))
    }
}

/// The egg cracks, the pet appears, and you name it.
struct HatchCard: View {
    @Bindable var game: Game
    @State private var revealed = false
    @State private var beat = 0
    @State private var name = ""
    @FocusState private var typing: Bool
    private let timer = Timer.publish(every: 0.3, on: .main, in: .common).autoconnect()

    var body: some View {
        let p = game.pet
        VStack(spacing: typing ? 10 : 16) {
            // While the keyboard is up the picture shrinks, so the name box and button fit above it.
            SkyWindow(height: typing ? 120 : 230) {
                ZStack(alignment: .bottom) {
                    if revealed { Sparkles(beat: beat) }
                    if revealed {
                        PetSprite(species: p.species, stage: p.stage, mood: .happy, pixel: typing ? 5.5 : 11)
                            .offset(y: beat % 2 == 0 ? 0 : -6)
                            .transition(.scale(scale: 0.4).combined(with: .opacity))
                    } else {
                        PetSprite(species: p.species, stage: .egg, pixel: 11, cracking: beat > 2)
                            .offset(x: beat % 2 == 0 ? -5 : 5)
                    }
                }
            }
            if revealed {
                if p.species == .unicorn { Chip(text: L.t("secret"), fill: Theme.lavender, icon: "sparkle") }
                Text(L.t("hatched", L.species(p.species))).font(Theme.label(24)).multilineTextAlignment(.center)
                Text(L.t("name_title")).font(Theme.label(15)).foregroundStyle(Theme.muted)
                TextField(L.species(p.species), text: $name)
                    .font(Theme.label(22))
                    .multilineTextAlignment(.center)
                    .focused($typing)
                    .submitLabel(.done)
                    .onSubmit { done() }
                    .padding(12)
                    .chunky(Theme.paper, radius: 14, shadow: 3)
                BigButton(title: L.t("name_ok")) { done() }
            }
        }
        .padding(typing ? 16 : 20)
        .chunky(Theme.white, radius: 24)
        .animation(.easeOut(duration: 0.25), value: typing)
        .onReceive(timer) { _ in
            beat += 1
            if beat == 6 {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { revealed = true }
                Sound.shared.play("evolve")
                Haptics.notify(.success)
            }
        }
    }

    private func done() {
        typing = false
        Sound.shared.play("yes")
        game.name(name)
    }
}

/// The old look flickers into the new one.
struct EvolveCard: View {
    @Bindable var game: Game
    let from: Stage
    let to: Stage
    @State private var beat = 0
    private let timer = Timer.publish(every: 0.18, on: .main, in: .common).autoconnect()

    var body: some View {
        let p = game.pet
        let settled = beat > 12
        VStack(spacing: 16) {
            SkyWindow {
                ZStack(alignment: .bottom) {
                    if settled { Sparkles(beat: beat / 2) }
                    PetSprite(species: p.species, stage: settled || beat % 2 == 1 ? to : from, mood: .happy, hat: p.hat, pixel: 11,
                              form: settled || beat % 2 == 1 ? p.form : nil)
                        .offset(y: settled && (beat / 3) % 2 == 0 ? -6 : 0)
                }
            }
            PixelText(L.t("level_up"), dot: 3)
            Text(L.t("evolved", L.stage(to))).font(Theme.label(22)).multilineTextAlignment(.center)
            if to == .adult, let f = p.form, f > 0 {
                Text(L.t(f == 1 ? "form_star" : "form_scruffy")).font(Theme.body(14)).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            Chip(text: "+25", fill: Theme.yellow, icon: "coin")
            BigButton(title: "OK") { game.overlay = nil }
        }
        .padding(20)
        .chunky(Theme.white, radius: 24)
        .onReceive(timer) { _ in
            beat += 1
            if beat == 13 { Haptics.notify(.success) }
        }
    }
}

/// Goodbye: the pet lies there with X eyes and its little ghost floats up; it goes in the album;
/// a new egg.
struct GoodbyeCard: View {
    @Bindable var game: Game
    let memory: Memory
    @State private var beat = 0
    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        // The pet that just died is still the one on screen (with its hat); an older memory is
        // drawn from the album.
        let p = game.pet
        let same = !p.alive && p.generation == memory.generation && p.species == memory.species
        VStack(spacing: 14) {
            SkyWindow(night: true) {
                ZStack(alignment: .bottom) {
                    Sparkles(beat: beat)
                    if memory.stage != .egg {
                        PetSprite(species: memory.species, stage: memory.stage, mood: .dead, hat: same ? p.hat : nil,
                                  pixel: 7, form: memory.form)
                    }
                    Icon("ghost", dot: 6)
                        .offset(x: beat % 4 < 2 ? -6 : 6, y: -118 - CGFloat(beat % 4) * 5)
                        .opacity(0.85)
                }
            }
            Text(L.t("died_title", memory.name)).font(Theme.label(21)).multilineTextAlignment(.center)
            Text(L.t("died_line", lived(memory.days), memory.generation)).font(Theme.body(15))
            Text(L.t("cause." + memory.cause.rawValue)).font(Theme.body(14)).foregroundStyle(Theme.muted)
            BigButton(title: L.t("new_egg")) {
                Sound.shared.play("hatch")
                game.newEgg()
            }
        }
        .padding(20)
        .chunky(Theme.white, radius: 24)
        .onReceive(timer) { _ in beat += 1 }
    }
}

/// A friend's pet comes over and they bounce about together.
struct VisitCard: View {
    @Bindable var game: Game
    let friend: Friend
    var came = false
    @State private var beat = 0
    private let timer = Timer.publish(every: 0.35, on: .main, in: .common).autoconnect()

    var body: some View {
        let p = game.pet
        VStack(spacing: 14) {
            SkyWindow {
                ZStack(alignment: .bottom) {
                    Sparkles(beat: beat)
                    HStack(alignment: .bottom, spacing: 0) {
                        if p.stage != .egg {
                            PetSprite(species: p.species, stage: p.stage, mood: .happy, hat: p.hat, pixel: 7, flipped: true)
                                .offset(y: beat % 2 == 0 ? 0 : -7)
                        }
                        Icon("heart", dot: 4).offset(y: -60 - CGFloat(beat % 3) * 4)
                        PetSprite(species: friend.species, stage: friend.stage, mood: .happy, hat: friend.hat, pixel: 7)
                            .offset(y: beat % 2 == 1 ? 0 : -7)
                    }
                }
            }
            PixelText(L.t("visit"), dot: 3)
            Text(L.t(came ? "visit_line" : "visited_line", friend.name, p.name.isEmpty ? L.t("st.egg") : p.name))
                .font(Theme.label(18)).multilineTextAlignment(.center)
            Text(L.t("visit_bonus")).font(Theme.body(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            BigButton(title: "OK") { game.closeVisit() }
        }
        .padding(20)
        .chunky(Theme.white, radius: 24)
        .onReceive(timer) { _ in beat += 1 }
    }
}

/// What friends did for a shared pet while you were away: "Sam fed it 2×, cleaned it".
struct AwayCard: View {
    @Bindable var game: Game
    let report: AwayReport
    @State private var beat = 0
    private let timer = Timer.publish(every: 0.45, on: .main, in: .common).autoconnect()
    private static let order = ["fed", "snack", "cleaned", "medicine", "calmed", "taught", "played", "light"]

    var body: some View {
        let p = game.pet
        VStack(spacing: 14) {
            SkyWindow {
                HStack(alignment: .bottom, spacing: 10) {
                    PetSprite(species: p.species, stage: p.stage, mood: p.alive ? .happy : .dead, hat: p.hat, pixel: 7, form: p.form)
                        .offset(y: beat % 2 == 0 ? 0 : -6)
                    Icon("heart", dot: 4).offset(y: -60 - CGFloat(beat % 3) * 4)
                }
            }
            PixelText(L.t("away_title"), dot: 3)
            Text(L.t("away_line", report.pet)).font(Theme.label(17)).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(report.lines) { line in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "person.fill").font(.system(size: 13, weight: .bold))
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Theme.mint))
                            .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(line.name).font(Theme.label(15))
                            Text(words(line)).font(Theme.body(13)).foregroundStyle(Theme.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .chunky(Theme.paper, radius: 14, shadow: 3)
            BigButton(title: L.t("away_ok")) { game.overlay = nil }
        }
        .padding(20)
        .chunky(Theme.white, radius: 24)
        .onReceive(timer) { _ in beat += 1 }
    }

    private func words(_ line: AwayLine) -> String {
        let keys = Self.order.filter { line.deeds[$0] != nil } + line.deeds.keys.filter { !Self.order.contains($0) }.sorted()
        return keys.map { k in
            let n = line.deeds[k] ?? 1
            return L.t("did." + k) + (n > 1 ? " ×\(n)" : "")
        }.joined(separator: ", ")
    }
}

/// How to play, in ten cards: the egg, feeding, cleaning and medicine, day and night, calls and
/// care mistakes, growing up, walks, the arcade, the shop, and friends.
struct TutorialCard: View {
    @Bindable var game: Game
    @State private var page = Game.shared.requestedTutorialPage ?? 0
    @State private var beat = 0
    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    static let pages = 10

    var body: some View {
        VStack(spacing: 16) {
            SkyWindow(night: page == 3) {
                picture.frame(maxWidth: .infinity)
            }
            HStack(spacing: 5) {
                ForEach(0..<Self.pages, id: \.self) { i in
                    Rectangle().fill(i == page ? Theme.ink : Theme.ink.opacity(0.2)).frame(width: i == page ? 16 : 7, height: 7)
                }
            }
            Text(L.t("tut\(page + 1)_t")).font(Theme.label(22))
            Text(L.t("tut\(page + 1)_b")).font(Theme.body(15)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 104, alignment: .top)
            HStack(spacing: 12) {
                if page > 0 {
                    Button {
                        Sound.shared.play("tap", volume: 0.6)
                        withAnimation(.easeOut(duration: 0.2)) { page -= 1 }
                    } label: {
                        Image(systemName: "chevron.left").font(.system(size: 16, weight: .black)).frame(width: 48, height: 48)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 14))
                    .accessibilityLabel("Back")
                } else {
                    Button(L.t("skip")) { game.finishTutorial() }
                        .font(Theme.label(15)).foregroundStyle(Theme.muted).padding(.horizontal, 8)
                }
                BigButton(title: page < Self.pages - 1 ? L.t("next") : L.t("start")) {
                    Sound.shared.play("tap")
                    if page < Self.pages - 1 { withAnimation(.easeOut(duration: 0.2)) { page += 1 } } else { game.finishTutorial() }
                }
            }
        }
        .padding(20)
        .chunky(Theme.white, radius: 24)
        .onReceive(timer) { _ in beat += 1 }
    }

    static let grownStages: [Stage] = [.baby, .child, .teen, .adult, .senior]

    @ViewBuilder private var picture: some View {
        let up: CGFloat = beat % 2 == 0 ? 0 : -6
        switch page {
        case 0:
            HStack(alignment: .bottom, spacing: 14) {
                PetSprite(species: .cat, stage: .egg, pixel: 6).offset(x: beat % 2 == 0 ? -3 : 3)
                Text("?").font(Theme.label(40)).offset(y: -40 + up)
            }
        case 1:
            HStack(alignment: .bottom, spacing: 10) {
                Icon(beat % 4 < 2 ? "onigiri" : "burger", dot: 5).offset(y: -40)
                PetSprite(species: .rabbit, stage: .child, mood: beat % 4 < 2 ? .eat : .happy, pixel: 8).offset(y: up)
                Icon("cake", dot: 4).offset(y: -20)
            }
        case 2:
            HStack(alignment: .bottom, spacing: 10) {
                Icon(beat % 4 < 2 ? "poop" : "sparkle", dot: 4)
                PetSprite(species: .fox, stage: .child, mood: beat % 4 < 2 ? .sick : .happy, pixel: 8).offset(y: up)
                Icon("pill", dot: 4).offset(y: -50)
            }
        case 3:
            HStack(alignment: .bottom, spacing: 10) {
                PetSprite(species: .bear, stage: .teen, mood: .sleep, pixel: 8)
                Icon("z", dot: 4).colorInvert().offset(y: -120 + up)
            }
        case 4:
            HStack(alignment: .bottom, spacing: 10) {
                PetSprite(species: .penguin, stage: .child, mood: beat % 2 == 0 ? .sad : .idle, pixel: 8)
                VStack(spacing: 6) {
                    Icon("bang", dot: 4).opacity(beat % 2 == 0 ? 1 : 0.3)
                    Icon("onigiri", dot: 3)
                }
                .offset(y: -60)
            }
        case 5:
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<5, id: \.self) { i in
                    PetSprite(species: .dog, stage: Self.grownStages[i], mood: .happy, pixel: 3.6, form: i == 3 ? 1 : nil)
                        .offset(y: beat % 5 == i ? -6 : 0)
                }
            }
        case 6:
            HStack(alignment: .bottom, spacing: 12) {
                PetSprite(species: .chick, stage: .teen, mood: .happy, pixel: 7).offset(y: up)
                VStack(spacing: 8) {
                    Icon("steps", dot: 4).offset(y: beat % 2 == 0 ? -3 : 3)
                    Icon("coin", dot: 4)
                }
                .offset(y: -40)
            }
        case 7:
            HStack(spacing: 10) {
                ForEach([ArcadeGame.maze, .bounce, .match, .hop], id: \.self) { g in
                    PixelArt(rows: g.art, colors: Art.iconColors(accent: Theme.yellow, second: Theme.sky), pixel: 4)
                        .padding(6)
                        .chunky(g.color, radius: 10, shadow: 3)
                        .offset(y: beat % 4 == ArcadeGame.allCases.firstIndex(of: g)! % 4 ? -6 : 0)
                }
            }
            .padding(.bottom, 30)
        case 8:
            HStack(alignment: .bottom, spacing: 10) {
                PetSprite(species: .cat, stage: .adult, mood: .happy, hat: ["hat_party", "hat_crown", "hat_witch", "hat_bow"][beat / 2 % 4], pixel: 6)
                VStack(spacing: 6) {
                    Icon("fries", dot: 3)
                    Icon("icecream", dot: 3)
                }
                .offset(y: -40 + up)
            }
        default:
            HStack(alignment: .bottom, spacing: 0) {
                PetSprite(species: .chick, stage: .teen, mood: .happy, pixel: 7, flipped: true).offset(y: up)
                Icon("heart", dot: 4).offset(y: -60)
                PetSprite(species: .cat, stage: .teen, mood: .happy, pixel: 7).offset(y: -6 - up)
            }
        }
    }
}
