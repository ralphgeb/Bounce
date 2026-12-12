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
            if !game.canPlay {
                Text(game.pet.asleep ? L.t("sleeping_now") : L.t("too_tired"))
                    .font(Theme.label(15))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .retro(Theme.peach, step: 5)
            }
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                    ForEach(ArcadeGame.allCases) { g in card(g) }
                }
                .padding(.horizontal, 2).padding(.vertical, 6)
                if !Plus.shared.active { PlusCard(compact: true).padding(.top, 10).padding(.horizontal, 2) }
                if !game.toys.isEmpty { toys.padding(.top, 10) }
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

    private func card(_ g: ArcadeGame) -> some View {
        let best = game.arcadeBest(g.rawValue)
        let done = game.playedToday(g) && !Plus.shared.active
        return Button {
            Sound.shared.play("select")
            Haptics.tap(.light)
            playing = g
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    PixelArt(rows: g.art, colors: Art.iconColors(accent: Theme.yellow, second: Theme.sky), pixel: 4)
                    Spacer(minLength: 0)
                    if best > 0 {
                        PixelText("HI \(best)", dot: 1.5)
                    }
                }
                Text(g.title).font(Theme.label(16)).lineLimit(1).minimumScaleFactor(0.7)
                Text(g.line).font(Theme.body(11)).foregroundStyle(Theme.ink.opacity(0.7))
                    .lineLimit(3, reservesSpace: true).multilineTextAlignment(.leading)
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
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(done ? 0.6 : 1)
        }
        .buttonStyle(RetroButtonStyle(fill: g.color, step: 6))
        .disabled(!game.canPlay)
        .opacity(game.canPlay ? 1 : 0.5)
    }

    private var toys: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("toys")).font(Theme.label(16))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(game.toys, id: \.self) { id in
                        Button {
                            game.playToy(id)
                            dismiss()
                        } label: {
                            VStack(spacing: 6) {
                                Icon(id, dot: 4).frame(height: 36)
                                Text(L.t("item." + id)).font(Theme.label(12))
                            }
                            .frame(width: 96).padding(.vertical, 10)
                        }
                        .buttonStyle(RetroButtonStyle(fill: Theme.white))
                    }
                }
                .padding(.vertical, 6).padding(.horizontal, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
