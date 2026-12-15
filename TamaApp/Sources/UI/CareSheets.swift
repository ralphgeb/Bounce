import SwiftUI

/// Meal, snack, and anything special bought in the shop.
struct FeedSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SheetHeader(title: L.t("feed")) { dismiss() }
            HStack(spacing: 12) {
                food("onigiri", L.t("meal"), L.t("meal_line"), Theme.yellow) { game.feedMeal() }
                food("cake", L.t("snack"), L.t("snack_line"), Theme.pink) { game.feedSnack() }
            }
            if !game.foods.isEmpty {
                Text(L.t("food")).font(Theme.label(16))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(game.foods) { item in
                            Button {
                                game.feed(item)
                                dismiss()
                            } label: {
                                VStack(spacing: 6) {
                                    Icon(item.icon, dot: 4).frame(height: 40)
                                    Text(L.t("item." + item.id)).font(Theme.label(12))
                                    Text("×\(game.count(item.id))").font(Theme.label(11)).foregroundStyle(Theme.muted)
                                }
                                .frame(width: 92).padding(.vertical, 10)
                            }
                            .buttonStyle(ChunkyStyle(fill: Theme.white))
                        }
                    }
                    .padding(.vertical, 6).padding(.horizontal, 2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .presentationDetents([.height(game.foods.isEmpty ? 290 : 450)])
    }

    private func food(_ icon: String, _ title: String, _ line: String, _ fill: Color, run: @escaping () -> Void) -> some View {
        Button {
            run()
            dismiss()
        } label: {
            VStack(spacing: 8) {
                Icon(icon, dot: 5).frame(height: 48)
                Text(title).font(Theme.label(17))
                Text(line).font(Theme.body(12)).multilineTextAlignment(.center).foregroundStyle(Theme.ink.opacity(0.7))
            }
            .frame(maxWidth: .infinity)
            .padding(14)
        }
        .buttonStyle(ChunkyStyle(fill: fill, radius: 18))
    }
}

/// Play: the arcade. Eight little games in the same pixel style as the pet, each opening full
/// screen; and any toys from the shop.
struct PlaySheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }
    @State private var playing: ArcadeGame?
    @Environment(\.inPane) private var inPane

    var body: some View {
        if inPane, let g = playing {
            // In the right-hand pane, a game is played right there.
            ArcadeScreen(game: game, kind: g)
                .environment(\.paneClose, { playing = nil })
        } else {
            list
        }
    }

    private var list: some View {
        VStack(spacing: 14) {
            SheetHeader(title: L.t("arcade")) { dismiss() }
            HStack(spacing: 10) {
                EnergyRow(boxes: game.boxes, dot: 2)
                Spacer(minLength: 4)
                HStack(spacing: 5) {
                    Icon("coin", dot: 2)
                    PixelText("\(game.coins)", dot: 2)
                }
            }
            Text(L.t("arcade_line")).font(Theme.body(12)).foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            ToyBox(game: game) {
                dismiss()
                // Once this sheet has gone, the Shop opens.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(550))
                    game.requestedSheet = .shop
                }
            }
            if !game.canPlay {
                Text(game.pet.asleep ? L.t("sleeping_now") : L.t("too_tired"))
                    .font(Theme.label(15))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .retro(Theme.peach, step: 5)
            }
            if inPane {
                // In the right-hand pane (an iPad on its side) every game fits, no scrolling:
                // the cards share the height that is left. When that's too little to read them
                // (an open iPhone Duo on its side), they keep their full size and scroll.
                GeometryReader { geo in
                    let rows = CGFloat((ArcadeGame.allCases.count + 1) / 2)
                    let h = ((geo.size.height - 12 - 14 * (rows - 1)) / rows).rounded(.down)
                    if h >= 150 {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                            ForEach(ArcadeGame.allCases) { g in card(g, height: min(h, 190)) }
                        }
                        .padding(.horizontal, 2).padding(.vertical, 6)
                    } else {
                        ScrollView(showsIndicators: false) {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                                ForEach(ArcadeGame.allCases) { g in card(g) }
                            }
                            .padding(.horizontal, 2).padding(.vertical, 6)
                            if !Plus.shared.active { PlusCard(compact: true).padding(.top, 10).padding(.horizontal, 2) }
                        }
                    }
                }
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                        ForEach(ArcadeGame.allCases) { g in card(g) }
                    }
                    .padding(.horizontal, 2).padding(.vertical, 6)
                    if !Plus.shared.active { PlusCard(compact: true).padding(.top, 10).padding(.horizontal, 2) }
                }
            }
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .fullScreenCover(item: Binding(get: { inPane ? nil : playing }, set: { playing = $0 })) { g in
            ArcadeScreen(game: game, kind: g)
        }
        .onAppear {
            if let g = game.requestedArcade {
                game.requestedArcade = nil
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(500))
                    playing = g
                }
            }
        }
    }

    /// One game's card. `height`: a fixed height to fit (the iPad pane); short cards get a
    /// smaller picture and a shorter line, and the shortest drop the line.
    private func card(_ g: ArcadeGame, height: CGFloat? = nil) -> some View {
        let best = game.arcadeBest(g.rawValue)
        let done = game.playedToday(g) && !Plus.shared.active
        let short = (height ?? 999) < 165
        let tiny = (height ?? 999) < 122
        return Button {
            Sound.shared.play("select")
            Haptics.tap(.light)
            playing = g
        } label: {
            VStack(alignment: .leading, spacing: short ? 5 : 8) {
                HStack(alignment: .top) {
                    PixelArt(rows: g.art, colors: Art.iconColors(accent: Theme.yellow, second: Theme.sky), pixel: short ? 3 : 4)
                    Spacer(minLength: 0)
                    if best > 0 {
                        PixelText("HI \(best)", dot: 1.5)
                    }
                }
                Text(g.title).font(Theme.label(16)).lineLimit(1).minimumScaleFactor(0.7)
                if !tiny {
                    Text(g.line).font(Theme.body(11)).foregroundStyle(Theme.ink.opacity(0.7))
                        .lineLimit(short ? 2 : 3, reservesSpace: !short).multilineTextAlignment(.leading)
                }
                if height != nil { Spacer(minLength: 0) }
                if done {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark").font(.system(size: 10, weight: .black))
                        Text(L.t("played_today")).font(Theme.label(11))
                    }
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Theme.white.opacity(0.85)))
                } else {
                    HStack(spacing: 4) {
                        Icon("coin", dot: 1.5)
                        Text("\(g.fee)").font(Theme.label(11))
                        Icon("bolt", dot: 1.5)
                        Text("1").font(Theme.label(11))
                        Spacer(minLength: 2)
                        Text(L.t("win_short", g.prize)).font(Theme.label(11))
                    }
                }
            }
            .padding(short ? 10 : 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height, alignment: .topLeading)
            .opacity(done ? 0.6 : 1)
        }
        .buttonStyle(RetroButtonStyle(fill: g.color, step: 6))
        .disabled(!game.canPlay)
        .opacity(game.canPlay ? 1 : 0.5)
    }

}

/// The toy box, at the top of Play: your pet in its little window with the toys you own lying
/// about on the grass. Tap one and it plays with it right there. No toys yet? Empty outlines
/// of what the Shop has, and a way there.
struct ToyBox: View {
    @Bindable var game: Game
    var openShop: () -> Void
    @State private var beat = 0
    @State private var using: String?
    @State private var spot: CGFloat = 0
    private let timer = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()

    var body: some View {
        let toys = game.toys
        let p = game.pet
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L.t("toy_box")).font(Theme.label(16))
                Spacer()
                Text(toys.isEmpty ? L.t("toy_box_none") : L.t(using == nil ? "toy_box_tap" : "toy_box_fun"))
                    .font(Theme.label(12)).foregroundStyle(Theme.muted)
            }
            ZStack(alignment: .bottomLeading) {
                GridSky(cell: 16)
                Rectangle().fill(Theme.mint).frame(height: 12)
                    .overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
                GeometryReader { g in
                    let n = max(1, toys.isEmpty ? 4 : toys.count)
                    let slot = (g.size.width - 70) / CGFloat(n)
                    ZStack(alignment: .bottomLeading) {
                        // The toys, each bobbing to its own beat.
                        if toys.isEmpty {
                            ForEach(Array(["ball", "kite", "yarn", "robot"].enumerated()), id: \.offset) { i, id in
                                Icon(id, dot: 3).saturation(0).opacity(0.25)
                                    .offset(x: 70 + CGFloat(i) * slot + (slot - 36) / 2, y: -14)
                            }
                        } else {
                            ForEach(Array(toys.enumerated()), id: \.element) { i, id in
                                Button { play(id, at: 70 + CGFloat(i) * slot + (slot - 36) / 2) } label: {
                                    Icon(id, dot: 3)
                                        .frame(width: 40, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(!game.canPlay)
                                .offset(x: 70 + CGFloat(i) * slot + (slot - 40) / 2,
                                        y: -12 - ((beat + i) % 3 == 0 ? 4 : 0) - (using == id ? 18 : 0))
                                .accessibilityLabel(L.t("item." + id))
                            }
                        }
                        // The pet, who runs over to the toy you tapped.
                        PetSprite(species: p.species, stage: p.stage,
                                  mood: p.asleep ? .sleep : (using != nil ? .happy : (beat % 6 == 0 ? .blink : .idle)),
                                  hat: p.hat, pixel: 3, flipped: spot > 0, form: p.form)
                            .offset(x: 8 + spot, y: -12 - (using != nil && beat % 2 == 0 ? 6 : 0))
                            .animation(.snappy(duration: 0.35), value: spot)
                        if using != nil {
                            Icon("heart", dot: 2.5).offset(x: 30 + spot, y: -70 - CGFloat(beat % 2) * 4)
                        }
                    }
                    .frame(width: g.size.width, height: g.size.height, alignment: .bottomLeading)
                }
            }
            .frame(height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
            if toys.isEmpty {
                Button(action: openShop) {
                    HStack(spacing: 8) {
                        Icon("kite", dot: 2).frame(height: 20)
                        Text(L.t("toy_box_shop")).font(Theme.label(14))
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 12))
            }
        }
        .onReceive(timer) { _ in beat += 1 }
    }

    private func play(_ id: String, at x: CGFloat) {
        guard using == nil else { return }
        spot = max(0, x - 50)
        using = id
        Haptics.tap(.light)
        game.playToy(id)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            using = nil
            spot = 0
        }
    }
}

struct TrailingIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) { configuration.title; configuration.icon }
    }
}

/// Walks: real steps from the phone feed into the pet. Shows exactly what each kind of step gives.
struct WalkSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }
    @State private var checking = false

    var body: some View {
        let steps = game.stepsToday
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("walk_title")) { dismiss() }
                HStack(spacing: 14) {
                    Icon("steps", dot: 5)
                    VStack(alignment: .leading, spacing: 6) {
                        PixelText("\(steps)", dot: 4)
                        Text(L.t("walk_today_label")).font(Theme.label(13)).foregroundStyle(Theme.ink.opacity(0.7))
                    }
                    Spacer()
                }
                .padding(16)
                .chunky(Theme.mint, radius: 18)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(steps >= Game.stepCap ? L.t("walk_capped") : L.t("walk_next", game.nextStepCoins)).font(Theme.label(14))
                        Spacer()
                        Text("\(steps % Game.stepLot)/\(Game.stepLot)").font(Theme.label(12)).foregroundStyle(Theme.muted)
                    }
                    PixelBar(value: steps >= Game.stepCap ? 100 : Double(steps % Game.stepLot) / Double(Game.stepLot) * 100, fill: Theme.yellow, segments: 10)
                }
                Text(L.t("walk_how")).font(Theme.label(17))
                VStack(spacing: 0) {
                    reward("coin", L.t("walk_r1_t"), L.t("walk_r1_b"), L.t("walk_r1_s", min(steps, Game.stepCap) / Game.stepLot * Game.lotCoins), done: steps >= Game.stepCap)
                    Divider()
                    reward("heart", L.t("walk_r2_t"), L.t("walk_r2_b"), L.t("walk_r2_s", steps / 2000), done: false)
                    Divider()
                    reward("star", L.t("walk_r3_t"), L.t("walk_r3_b"), steps >= 10_000 ? L.t("walk_done") : L.t("walk_left", 10_000 - steps), done: steps >= 10_000)
                    Divider()
                    reward("friends", L.t("walk_r4_t"), L.t("walk_r4_b"), nil, done: false)
                }
                .padding(.horizontal, 14)
                .chunky(Theme.white, radius: 16)
                Text(L.t("walk_note")).font(Theme.body(12)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if Steps.denied {
                    Text(L.t("walk_none")).font(Theme.body(13)).foregroundStyle(Theme.ink)
                        .padding(12).chunky(Theme.pink, radius: 12, shadow: 3)
                } else if !Steps.allowed {
                    Button {
                        checking = true
                        Task {
                            Prefs.shared.stepsAsked = true
                            await game.updateSteps()
                            checking = false
                        }
                    } label: {
                        Text(L.t("walk_allow")).font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 15)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.yellow))
                    .disabled(checking)
                }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .task { if Steps.allowed { await game.updateSteps() } }
    }

    private func reward(_ icon: String, _ title: String, _ body: String, _ status: String?, done: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Icon(icon, dot: 3).frame(width: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Theme.label(15))
                Text(body).font(Theme.body(13)).foregroundStyle(Theme.ink.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                if let status {
                    Text(status).font(Theme.label(12)).foregroundStyle(done ? Theme.ink : Theme.muted)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(done ? Theme.mint : Theme.paper))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
    }
}
