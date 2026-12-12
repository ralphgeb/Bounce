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
            let width = min(geo.size.width - 32, 520)   // the margins every row lines up with
            let tight = geo.size.height < 640
            VStack(spacing: tight ? 8 : 12) {
                topBar
                screen(width: width)
                    .frame(maxHeight: .infinity)
                actions(tight: tight)
                care(tight: tight)
            }
            .frame(width: width)
            .padding(.top, 6)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheet(item: $sheet) { s in
            sheetView(s)
                .presentationCornerRadius(28)
                .presentationBackground(Theme.paper)
        }
        .overlay(alignment: .top) { toast }
        .onChange(of: sheet) { _, s in if let s { Stats.shared.tap("open:" + s.rawValue) } }
        .onChange(of: game.requestedSheet) { _, s in
            if let s { sheet = s; game.requestedSheet = nil }
        }
        .onAppear {
            if let s = game.requestedSheet { sheet = s; game.requestedSheet = nil }
        }
    }

    // MARK: Top

    private var topBar: some View {
        let p = game.pet
        return HStack(spacing: 8) {
            // Generation and day share one tile, so the row always fits between the margins.
            VStack(alignment: .leading, spacing: 4) {
                PixelText(L.t("gen", p.generation), dot: 1.5)
                PixelText(L.t("day", Int(p.ageDays(game.simNow)) + 1), dot: 1.5)
            }
            .padding(.horizontal, 8)
            .frame(height: 38)
            .chunky(Theme.yellow, radius: 10)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 2)
            Button { sheet = .shop } label: {
                HStack(spacing: 5) {
                    Icon("coin", dot: 2)
                    PixelText("\(game.coins)", dot: 2)
                }
                .padding(.horizontal, 8).frame(height: 38)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
            .accessibilityLabel("\(L.t("coins")): \(game.coins)")
            Button { sheet = .play } label: {
                HStack(spacing: 4) {
                    Icon("bolt", dot: 2)
                    PixelText("\(game.boxes)", dot: 2)
                }
                .padding(.horizontal, 9).frame(height: 38)
            }
            .buttonStyle(ChunkyStyle(fill: game.boxes == 0 ? Theme.peach : Theme.white, radius: 10))
            .accessibilityLabel("\(L.t("energy_boxes")): \(game.boxes)/\(Game.maxBoxes)")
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

    /// The pet's window. It takes whatever height is left, and the pixel size follows
    /// both the width and that height, so the whole home fits one screen.
    private func screen(width: CGFloat) -> some View {
        let p = game.pet
        let byWidth = max(5, ((width - 28) * 0.43 / 14).rounded(.down))
        return VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                let pixel = max(4, min(byWidth, (g.size.height / 19).rounded(.down)))
                PetStage(game: game, pixel: pixel)
                    .frame(width: g.size.width, height: g.size.height)
            }
            .frame(minHeight: 120)
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    if p.stage == .egg {
                        Text(L.t("st.egg")).font(Theme.label(22))
                    } else {
                        Text(p.name).font(Theme.label(22)).lineLimit(1).minimumScaleFactor(0.6)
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
                    Icon("friends", dot: 2.5).frame(width: 44, height: 44)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.mint, radius: 12))
                .accessibilityLabel(L.t("friends"))
            }
            .foregroundStyle(Theme.ink)
        }
        .padding(12)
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

    private func actions(tight: Bool) -> some View {
        let p = game.pet
        let off = p.stage == .egg || !p.alive
        return VStack(spacing: tight ? 8 : 10) {
            HStack(spacing: 10) {
                action("onigiri", "feed", Theme.yellow, off) { sheet = .feed }
                action("ball", "play", Theme.lilac, off) { sheet = .play }
                action("sparkle", "wash", Theme.mint, off) { game.clean() }
                action("bulb", "light", p.lightsOff ? Theme.night : Theme.white, off) { game.toggleLight() }
            }
            HStack(spacing: 10) {
                action("pill", "medicine", Theme.pink, off) { game.medicine() }
                action("bang", "scold", Theme.white, off) { game.scold() }
                action("steps", "walk", Theme.mint, false) { sheet = .walk }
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
            VStack(spacing: 4) {
                Icon(icon, dot: 2.5).frame(height: 26)
                Text(L.t(key)).font(Theme.label(12)).lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(fill == Theme.night ? Theme.white : Theme.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .buttonStyle(ChunkyStyle(fill: fill, radius: 14))
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
    }

    // MARK: Care bars

    /// Six short bars in two columns, with weight, age and steps on the header line.
    private func care(tight: Bool) -> some View {
        let p = game.pet
        return VStack(alignment: .leading, spacing: tight ? 6 : 8) {
            HStack(spacing: 10) {
                PixelText(L.t("care"), dot: 2)
                Spacer(minLength: 4)
                stat("\(p.weight)G", L.t("weight"))
                stat("\(Int(p.ageDays(game.simNow)))", L.t("age"))
                stat("\(game.stepsToday)", L.t("steps"))
            }
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: tight ? 5 : 7) {
                    bar("hunger", p.hunger, Theme.yellow)
                    bar("happy", p.happy, Theme.pink)
                    bar("rest", p.energy, Theme.lilac)
                }
                VStack(spacing: tight ? 5 : 7) {
                    bar("clean", p.hygiene, Theme.mint)
                    bar(p.sick ? "health_sick" : "health", p.health, p.sick ? Theme.pink : Color(hex: 0x8FCB6B))
                    bar("discipline", p.discipline, Theme.ink.opacity(0.55))
                }
            }
            if p.careMistakes > 0 {
                Text("\(L.t("mistakes")) \(p.careMistakes)").font(Theme.label(11)).foregroundStyle(Theme.muted)
            }
        }
        .padding(12)
        .chunky(Theme.white, radius: 18)
        .opacity(p.stage == .egg ? 0.5 : 1)
    }

    private func bar(_ key: String, _ value: Double, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(L.t(key)).font(Theme.label(11)).lineLimit(1).minimumScaleFactor(0.7)
            PixelBar(value: value, fill: color, segments: 8, height: 10)
        }
        .accessibilityElement(children: .combine)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(value).font(Theme.label(12)).foregroundStyle(Theme.ink)
            Text(label).font(Theme.label(10)).foregroundStyle(Theme.muted)
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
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
