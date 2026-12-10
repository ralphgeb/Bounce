import SwiftUI

enum Sheet: String, Identifiable {
    case feed, play, walk, shop, album, friends, settings
    var id: String { rawValue }
}

/// The main screen: the pet's world on top, the care buttons, and the care bars.
struct HomeView: View {
    @Bindable var game: Game
    @State private var sheet: Sheet?
    @State private var prefs = Prefs.shared

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 32, 520)
            let pixel = max(7, ((width - 28) * 0.43 / 14).rounded(.down))
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    topBar
                    screen(width: width, pixel: pixel)
                    actions
                    care
                    stats
                    Color.clear.frame(height: 20)
                }
                .frame(width: width)
                .padding(.top, 8)
                .frame(maxWidth: .infinity)
            }
        }
        .background(background.ignoresSafeArea())
        .sheet(item: $sheet) { s in
            sheetView(s)
                .presentationCornerRadius(28)
                .presentationBackground(Theme.paper)
        }
        .overlay(alignment: .top) { toast }
        .onChange(of: game.requestedSheet) { _, s in
            if let s { sheet = s; game.requestedSheet = nil }
        }
        .onAppear {
            if let s = game.requestedSheet { sheet = s; game.requestedSheet = nil }
        }
    }

    private var background: some View {
        ZStack {
            Theme.paper
            GridSky(cell: 26).opacity(0.35)
        }
    }

    // MARK: Top

    private var topBar: some View {
        let p = game.pet
        return HStack(spacing: 10) {
            Badge(text: L.t("gen", p.generation), fill: Theme.yellow)
            Badge(text: L.t("day", Int(p.ageDays(game.simNow)) + 1), fill: Theme.pink)
            Spacer(minLength: 4)
            Button { sheet = .shop } label: {
                HStack(spacing: 5) {
                    Icon("coin", dot: 2)
                    PixelText("\(game.coins)", dot: 2)
                }
                .padding(.horizontal, 9).frame(height: 38)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
            .accessibilityLabel("\(L.t("coins")): \(game.coins)")
            iconButton("book", L.t("album")) { sheet = .album }
            iconButton("gear", L.t("settings")) { sheet = .settings }
        }
    }

    private func iconButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: { Sound.shared.play("tap", volume: 0.6); action() }) {
            Icon(icon, dot: 2.5).frame(width: 38, height: 38)
        }
        .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
        .accessibilityLabel(label)
    }

    // MARK: The screen

    private func screen(width: CGFloat, pixel: CGFloat) -> some View {
        let p = game.pet
        return VStack(alignment: .leading, spacing: 12) {
            PetStage(game: game, pixel: pixel)
                .frame(height: pixel * 16 + pixel * 3)
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    if p.stage == .egg {
                        Text(L.t("st.egg")).font(Theme.label(24))
                    } else {
                        Text(p.name).font(Theme.label(24)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    HStack(spacing: 6) {
                        if p.stage != .egg {
                            Chip(text: "\(L.species(p.species)) · \(L.stage(p.stage))", fill: p.form == 1 ? Theme.yellow : Theme.peach, icon: p.form == 1 ? "star" : nil)
                        }
                        Chip(text: L.t(Sim.status(p, now: game.simNow)), fill: statusColor)
                    }
                }
                Spacer(minLength: 0)
                Button { sheet = .friends } label: {
                    Icon("friends", dot: 2.5).frame(width: 46, height: 46)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.mint, radius: 12))
                .accessibilityLabel(L.t("friends"))
            }
            .foregroundStyle(Theme.ink)
        }
        .padding(14)
        .chunky(Theme.white, radius: 20)
    }

    private var statusColor: Color {
        switch Sim.status(game.pet, now: game.simNow) {
        case "ok", "asleep", "egg_status": return Theme.mint
        case "sick", "weak", "hungry": return Theme.pink
        default: return Theme.yellow
        }
    }

    // MARK: Buttons

    private var actions: some View {
        let p = game.pet
        let off = p.stage == .egg || !p.alive
        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                action("onigiri", "feed", Theme.yellow, off) { sheet = .feed }
                action("ball", "play", Theme.lilac, off) { sheet = .play }
                action("sparkle", "wash", Theme.mint, off) { game.clean() }
                action("bulb", "light", p.lightsOff ? Theme.night : Theme.white, off) { game.toggleLight() }
            }
            HStack(spacing: 12) {
                action("pill", "medicine", Theme.pink, off) { game.medicine() }
                action("bang", "scold", Theme.white, off) { game.scold() }
                action("foot", "walk", Theme.mint, false) { sheet = .walk }
                action("coin", "shop", Theme.yellow, false) { sheet = .shop }
            }
        }
    }

    private func action(_ icon: String, _ key: String, _ fill: Color, _ disabled: Bool, run: @escaping () -> Void) -> some View {
        Button {
            Sound.shared.play("tap", volume: 0.6)
            Haptics.tap(.light)
            run()
        } label: {
            VStack(spacing: 6) {
                Icon(icon, dot: 3).frame(height: 30)
                Text(L.t(key)).font(Theme.label(12)).lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(fill == Theme.night ? Theme.white : Theme.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        }
        .buttonStyle(ChunkyStyle(fill: fill, radius: 14))
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }

    // MARK: Care bars

    private var care: some View {
        let p = game.pet
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                PixelText(L.t("care"), dot: 2.5)
                Spacer()
                if p.careMistakes > 0 {
                    Text("\(L.t("mistakes")) \(p.careMistakes)").font(Theme.label(12)).foregroundStyle(Theme.muted)
                }
            }
            bar("hunger", p.hunger, Theme.yellow)
            bar("happy", p.happy, Theme.pink)
            bar("energy", p.energy, Theme.lilac)
            bar("clean", p.hygiene, Theme.mint)
            bar("health", p.health, Theme.peach)
            bar("discipline", p.discipline, Theme.sky)
        }
        .padding(16)
        .chunky(Theme.white, radius: 20)
        .opacity(p.stage == .egg ? 0.5 : 1)
    }

    private func bar(_ key: String, _ value: Double, _ color: Color) -> some View {
        HStack(spacing: 10) {
            Text(L.t(key)).font(Theme.label(13)).frame(width: 92, alignment: .leading).lineLimit(1).minimumScaleFactor(0.7)
            PixelBar(value: value, fill: color)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Stats

    private var stats: some View {
        let p = game.pet
        return HStack(spacing: 10) {
            stat("\(p.weight)G", L.t("weight"))
            stat("\(Int(p.ageDays(game.simNow)))", L.t("age"))
            stat("\(game.stepsToday)", L.t("steps"))
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            PixelText(value, dot: 2.5)
            Text(label).font(Theme.label(11)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .chunky(Theme.white, radius: 14)
    }

    // MARK: Sheets

    @ViewBuilder private func sheetView(_ s: Sheet) -> some View {
        switch s {
        case .feed: FeedSheet(game: game)
        case .play: PlaySheet(game: game)
        case .walk: WalkSheet(game: game)
        case .shop: ShopSheet(game: game)
        case .album: AlbumSheet(game: game)
        case .friends: FriendsSheet(game: game)
        case .settings: SettingsSheet(game: game)
        }
    }

    @ViewBuilder private var toast: some View {
        if let t = game.toast {
            Text(t)
                .font(Theme.label(14))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .chunky(Theme.yellow, radius: 12, shadow: 3)
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
