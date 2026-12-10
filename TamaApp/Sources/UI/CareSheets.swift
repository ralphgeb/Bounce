import SwiftUI

/// Meal, snack, and anything special bought in the shop.
struct FeedSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss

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

/// Play: the left-or-right guessing game, or a toy from the shop.
struct PlaySheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var round = 0
    @State private var hits: [Bool] = []
    @State private var side = 0           // -1 left, 1 right, 0 middle
    @State private var picked: Int?
    @State private var over = false
    @State private var mode = 0           // 0 left or right, 1 catch

    var body: some View {
        VStack(spacing: 16) {
            SheetHeader(title: L.t("play")) { dismiss() }
            if game.canPlay && round == 0 && !over {
                HStack(spacing: 10) {
                    modeButton(0, L.t("guess"))
                    modeButton(1, L.t("catch_title"))
                }
            }
            if !game.canPlay && !over {
                Text(game.pet.asleep ? L.t("sleeping_now") : L.t("too_tired"))
                    .font(Theme.label(18)).padding(.top, 30)
                Spacer()
            } else if mode == 1 {
                CatchGame(game: game)
                if !game.toys.isEmpty { toys }
                Spacer(minLength: 0)
            } else {
                Text(L.t("game_line", game.pet.name))
                    .font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.75))
                    .frame(maxWidth: .infinity, alignment: .leading)
                arena
                dots
                if over { result } else { choices }
                if !game.toys.isEmpty && !over && round == 0 { toys }
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
    }

    private func modeButton(_ m: Int, _ title: String) -> some View {
        Button {
            Sound.shared.play("tap")
            mode = m
        } label: {
            Text(title).font(Theme.label(14)).frame(maxWidth: .infinity).padding(.vertical, 10)
        }
        .buttonStyle(ChunkyStyle(fill: mode == m ? Theme.yellow : Theme.white, radius: 12))
    }

    private var arena: some View {
        let p = game.pet
        return ZStack(alignment: .bottom) {
            GridSky(cell: 20)
            Rectangle().fill(Theme.mint).frame(height: 12).overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
            PetSprite(species: p.species, stage: p.stage, mood: picked == nil ? .idle : (hits.last == true ? .happy : .sad),
                      hat: p.hat, pixel: 9, flipped: side < 0)
                .offset(x: CGFloat(side) * 90, y: -10)
                .animation(.easeOut(duration: 0.18), value: side)
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink, lineWidth: Theme.border))
    }

    private var dots: some View {
        HStack(spacing: 8) {
            PixelText(L.t("round", min(5, round + 1)), dot: 2)
            Spacer()
            ForEach(0..<5, id: \.self) { i in
                Icon(i < hits.count ? (hits[i] ? "heart" : "heart_empty") : "heart_empty", dot: 2.5)
                    .opacity(i < hits.count ? 1 : 0.3)
            }
        }
    }

    private var choices: some View {
        HStack(spacing: 14) {
            Button { guess(-1) } label: {
                Label(L.t("left"), systemImage: "arrowshape.left.fill").font(Theme.label(18)).frame(maxWidth: .infinity).padding(.vertical, 16)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.lilac))
            Button { guess(1) } label: {
                Label(L.t("right"), systemImage: "arrowshape.right.fill").labelStyle(TrailingIcon()).font(Theme.label(18)).frame(maxWidth: .infinity).padding(.vertical, 16)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.yellow))
        }
        .disabled(picked != nil)
    }

    private var result: some View {
        let won = hits.filter { $0 }.count >= 3
        return VStack(spacing: 12) {
            Text(won ? L.t("win", Game.winCoins) : L.t("lose")).font(Theme.label(22))
            HStack(spacing: 12) {
                Button { reset() } label: {
                    Text(L.t("again")).font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white))
                .disabled(!game.canPlay)
                Button { dismiss() } label: {
                    Text(L.t("done")).font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.yellow))
            }
        }
    }

    private var toys: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("toys")).font(Theme.label(16))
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
                    .buttonStyle(ChunkyStyle(fill: Theme.white))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func guess(_ dir: Int) {
        picked = dir
        let way = Bool.random() ? -1 : 1
        Sound.shared.play("tap")
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.25))
            side = way
            let hit = way == dir
            hits.append(hit)
            Sound.shared.play(hit ? "yes" : "no")
            Haptics.tap(hit ? .medium : .light)
            try? await Task.sleep(for: .seconds(0.9))
            side = 0
            picked = nil
            round += 1
            if round >= 5 {
                over = true
                let score = hits.filter { $0 }.count
                game.finishGame(score: score)
                Sound.shared.play(score >= 3 ? "win" : "sad")
                if score >= 3 { Haptics.notify(.success) }
            }
        }
    }

    private func reset() {
        round = 0
        hits = []
        over = false
        side = 0
    }
}

struct TrailingIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) { configuration.title; configuration.icon }
    }
}

/// Walks: real steps from the phone feed into the pet.
struct WalkSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var checking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SheetHeader(title: L.t("walk_title")) { dismiss() }
            HStack(spacing: 14) {
                Icon("foot", dot: 6)
                VStack(alignment: .leading, spacing: 6) {
                    PixelText("\(game.stepsToday)", dot: 4)
                    Text(L.t("walk_next", game.nextStepTreat)).font(Theme.label(13)).foregroundStyle(Theme.muted)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .chunky(Theme.mint, radius: 18)
            PixelBar(value: Double(game.stepsToday % 2000) / 20, fill: Theme.mint, segments: 10)
            Text(L.t("walk_line", game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name))
                .font(Theme.body(14)).foregroundStyle(Theme.ink.opacity(0.8))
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
            Spacer(minLength: 0)
        }
        .padding(20)
        .foregroundStyle(Theme.ink)
        .presentationDetents([.medium, .large])
        .task { if Steps.allowed { await game.updateSteps() } }
    }
}
