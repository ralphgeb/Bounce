import SwiftUI

enum Sheet: String, Identifiable {
    case feed, play, walk, shop, album, friends, settings, pets
    var id: String { rawValue }
}

/// The main screen: the pet's world on top, the care buttons, and the care bars.
struct HomeView: View {
    @Bindable var game: Game
    @State private var sheet: Sheet?
    @State private var prefs = Prefs.shared
    @State private var aboutTeach = false
    @State private var heldKey: String?
    @AppStorage("teach.explained") private var teachExplained = false

    @Environment(\.screenInsets) private var screenInsets
    @State private var drag: CGFloat = 0
    @State private var swipedForward = true

    var body: some View {
        GeometryReader { geo in
            if Layout.split(CGSize(width: geo.size.width - screenInsets.leading - screenInsets.trailing,
                                   height: geo.size.height - screenInsets.top - screenInsets.bottom)) {
                split(geo.size)
            } else {
                let width = min(geo.size.width - 32, 520)   // the margins every row lines up with
                let tight = geo.size.height < 640
                VStack(spacing: tight ? 8 : 12) {
                    topBar
                    petTabs
                    page(VStack(spacing: tight ? 8 : 12) {
                        screen(width: width)
                            .frame(maxHeight: .infinity)
                        actions(tight: tight)
                        care(tight: tight)
                    })
                }
                .frame(width: width)
                .padding(.top, 6)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .sheet(item: $sheet) { s in
                    sheetView(s)
                        .presentationCornerRadius(28)
                        .presentationBackground(Theme.paper)
                }
            }
        }
        .overlay(alignment: .top) { toast }
        .overlayPreferenceValue(CoachKey.self) { anchors in
            // First launch: a tour of this screen, one part lit up at a time.
            if !prefs.onboarded {
                GeometryReader { proxy in
                    Tour(anchors: anchors, proxy: proxy) { withAnimation(.easeOut(duration: 0.3)) { prefs.onboarded = true } }
                }
                .transition(.opacity)
            }
        }
        .alert(L.t("teach_title"), isPresented: $aboutTeach) {
            Button(L.t("teach_now")) { teachExplained = true; game.scold() }
            Button(L.t("got_it"), role: .cancel) { teachExplained = true }
        } message: {
            Text(L.t("teach_body", Int(Pet.calmPoints), Int(Pet.lessonPoints), Pet.lessonsPerDay, Int(Pet.spoilPoints), Int(game.pet.discipline)))
        }
        .onChange(of: sheet) { _, s in if let s { Stats.shared.tap("open:" + s.rawValue) } }
        .onChange(of: game.requestedSheet) { _, s in
            if let s { sheet = s; game.requestedSheet = nil }
        }
        .onAppear {
            if let s = game.requestedSheet { sheet = s; game.requestedSheet = nil }
        }
    }

    // MARK: Sideways on a big screen

    /// A foldable opened sideways (or an iPad): the pet's page fills the left half, and the right
    /// half has everything else. Feed, Play, the shop and the rest open in the right half too (a
    /// game is played there), and the left half then shows the pet as a quiet emblem.
    private func split(_ size: CGSize) -> some View {
        // Edge to edge: an even gap from the glass, so each pane's corners follow the screen's.
        let gap = Layout.gap
        let pad = EdgeInsets(top: max(gap, screenInsets.top + 2), leading: max(gap, screenInsets.leading),
                             bottom: gap, trailing: max(gap, screenInsets.trailing))
        let r = Layout.paneRadius
        let half = (size.width - pad.leading - pad.trailing - 16) / 2
        let tight = size.height < 640
        return HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 12) {
                petTabs
                if let s = sheet {
                    emblem(open: s)
                } else {
                    page(screen(width: half, radius: r).frame(maxHeight: .infinity))
                }
            }
            .frame(width: half)
            .frame(maxHeight: .infinity)
            Group {
                if let s = sheet {
                    sheetView(s)
                        .environment(\.paneClose, { withAnimation(.snappy(duration: 0.25)) { sheet = nil } })
                        .environment(\.inPane, true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Theme.paper)
                        .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
                        .id(s)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    VStack(spacing: tight ? 8 : 12) {
                        topBar
                        Spacer(minLength: 0)
                        actions(tight: tight)
                        care(tight: tight)
                    }
                    .transition(.opacity)
                }
            }
            .frame(width: half)
            .frame(maxHeight: .infinity)
        }
        .padding(pad)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.snappy(duration: 0.25), value: sheet)
    }

    /// The pet, pressed into the paper like a stamp, while the right half is busy. Tap to go back.
    private func emblem(open: Sheet) -> some View {
        let p = game.pet
        return Button {
            Sound.shared.play("tap", volume: 0.6)
            sheet = nil
        } label: {
            GeometryReader { g in
                let pixel = max(6, min(g.size.width, g.size.height) / 26)
                VStack(spacing: 18) {
                    Spacer(minLength: 0)
                    ZStack {
                        // Light below and right, a soft dark edge above and left: raised from the paper.
                        PetSprite(species: p.species, stage: p.stage, mood: p.alive ? .idle : .dead, hat: p.hat, pixel: pixel, form: p.form)
                            .colorMultiply(.white).saturation(0).brightness(1).opacity(0.9)
                            .offset(x: 3, y: 3)
                        PetSprite(species: p.species, stage: p.stage, mood: p.alive ? .idle : .dead, hat: p.hat, pixel: pixel, form: p.form)
                            .saturation(0).colorMultiply(Theme.skyGrid).opacity(0.85)
                    }
                    if p.stage != .egg {
                        Text(p.name).font(Theme.label(22)).foregroundStyle(Theme.ink.opacity(0.35))
                    }
                    Text(L.t("pane_back")).font(Theme.label(13)).foregroundStyle(Theme.muted)
                    Spacer(minLength: 0)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
            .background(RoundedRectangle(cornerRadius: Layout.paneRadius, style: .continuous).fill(Theme.sky.opacity(0.55)))
            .overlay(RoundedRectangle(cornerRadius: Layout.paneRadius, style: .continuous).strokeBorder(Theme.ink.opacity(0.15), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.t("pane_back"))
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
        .coach("top")
    }

    /// Your pets along the top (a friend's pet you joined gets its own tab), and + for Your pets:
    /// hatch another or join a friend's (Kibi Plus). A dot means that pet is calling for you.
    private var petTabs: some View {
        let tabs = game.pages
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(tabs) { t in
                    let current = t.slot == nil
                    let shared = t.share != nil, mine = t.share?.mine ?? true
                    Button {
                        guard let id = t.slot else { return }
                        Sound.shared.play("select", volume: 0.6)
                        Haptics.tap(.light)
                        show(id)
                    } label: {
                        HStack(spacing: 6) {
                            PetSprite(species: t.pet.species, stage: t.pet.stage, mood: t.pet.alive ? .idle : .dead, pixel: 1.6)
                                .frame(width: 26, height: 26)
                            Text(t.pet.stage == .egg || t.pet.name.isEmpty ? L.t("st.egg") : t.pet.name)
                                .font(Theme.label(13)).lineLimit(1)
                            if shared && !mine {
                                Image(systemName: "person.2.fill").font(.system(size: 10, weight: .bold))
                            }
                            if !current && (!t.pet.calls.isEmpty || !t.pet.alive) {
                                Circle().fill(Theme.pink).frame(width: 9, height: 9)
                                    .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 1.5))
                            }
                        }
                        .padding(.horizontal, 10).frame(height: 36)
                    }
                    .buttonStyle(ChunkyStyle(fill: current ? Theme.yellow : Theme.white, radius: 10))
                    .accessibilityLabel(t.pet.name + (current ? ", " + L.t("on_screen") : ""))
                }
                Button {
                    Sound.shared.play("tap", volume: 0.6)
                    sheet = .pets
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus").font(.system(size: 13, weight: .black))
                        if game.petCount == 1 { Text(L.t("pets_add")).font(Theme.label(13)) }
                    }
                    .padding(.horizontal, game.petCount == 1 ? 10 : 0)
                    .frame(minWidth: 36).frame(height: 36)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 10))
                .accessibilityLabel(L.t("pets_title"))
                .coach("pets")
            }
            .padding(.horizontal, 1).padding(.bottom, 4)
        }
    }

    static func today(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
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
    private func screen(width: CGFloat, radius: CGFloat = 20) -> some View {
        let p = game.pet
        let byWidth = max(5, ((width - 28) * 0.43 / 14).rounded(.down))
        return VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                let pixel = max(4, min(byWidth, (g.size.height / 19).rounded(.down)))
                PetStage(game: game, pixel: pixel)
                    .frame(width: g.size.width, height: g.size.height)
            }
            .frame(minHeight: 120)
            .overlay(alignment: .topTrailing) { sharedBadge.padding(8) }
            .coach("pet")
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
                .coach("friends")
            }
            .foregroundStyle(Theme.ink)
        }
        .padding(12)
        .chunky(Theme.white, radius: radius)
    }

    /// A whole page per pet: swiping moves everything below the top bar (the pet, its buttons and
    /// its bars). The pages cross-fade with a short slide, inside one stack, so nothing around
    /// them moves.
    private func page<V: View>(_ content: V) -> some View {
        let shift: CGFloat = 36
        return ZStack {
            content
                .id(game.data.pet.laid)
                .transition(.asymmetric(insertion: .offset(x: swipedForward ? shift : -shift).combined(with: .opacity),
                                        removal: .offset(x: swipedForward ? -shift : shift).combined(with: .opacity)))
        }
        .offset(x: drag)
        .contentShape(Rectangle())
        .simultaneousGesture(swipe, including: game.petCount > 1 ? .all : .subviews)
    }

    /// Shows another pet, sliding the way its tab lies.
    private func show(_ id: UUID) {
        let list = game.pages
        let from = list.firstIndex { $0.slot == nil } ?? 0, to = list.firstIndex { $0.slot == id } ?? 0
        swipedForward = to > from
        withAnimation(Self.turn) { game.switchPet(to: id) }
    }

    static let turn = Animation.easeInOut(duration: 0.3)

    /// Swipe left or right on the pet for your other pets (a friend's shared pet has its own page).
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onChanged { v in
                guard abs(v.translation.width) > abs(v.translation.height) else { return }
                // A little give, firmer the further you pull.
                let x = v.translation.width
                drag = x / (1 + abs(x) / 160) * 0.5
            }
            .onEnded { v in
                let dx = v.translation.width
                let step = dx < 0 ? 1 : -1
                if abs(dx) > 70 && abs(dx) > abs(v.translation.height) {
                    swipedForward = step > 0
                    var moved = false
                    withAnimation(Self.turn) {
                        moved = game.swipePet(step)
                        drag = 0
                    }
                    if moved {
                        Sound.shared.play("select", volume: 0.6)
                        Haptics.tap(.light)
                    } else {
                        Haptics.tap(.rigid)
                    }
                } else {
                    withAnimation(.snappy(duration: 0.2)) { drag = 0 }
                }
            }
    }

    /// On a shared pet: who else looks after it, on the pet's window (tap for Together).
    @ViewBuilder private var sharedBadge: some View {
        if let share = game.data.share {
            let co = CoParent.shared
            let others = co.members.filter { $0.id != co.me && $0.gone != true && !co.removed.contains($0.id) }.map(\.name)
            Button {
                Sound.shared.play("tap", volume: 0.6)
                sheet = .friends
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "person.2.fill").font(.system(size: 11, weight: .bold))
                    Text(others.isEmpty ? L.t(share.mine ? "shared_waiting" : "shared_badge")
                                        : L.t("shared_with", others.joined(separator: ", ")))
                        .font(Theme.label(12)).lineLimit(1)
                }
                .padding(.horizontal, 9).frame(height: 26)
                .background(Capsule().fill(Theme.lavender))
                .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2))
                .foregroundStyle(Theme.ink)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: 220, alignment: .trailing)
            .accessibilityLabel(L.t("tab_together"))
        }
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
                action("teach", "teach", game.pet.tantrum ? Theme.lavender : Theme.white, off, hold: { aboutTeach = true }) {
                    // The first time, say what Teach does before doing it.
                    if teachExplained { game.scold() } else { aboutTeach = true }
                }
                action("steps", "walk", Theme.mint, false) { sheet = .walk }
                action("coin", "shop", Theme.yellow, false) { sheet = .shop }
            }
        }
        .coach("actions")
    }

    /// A care button. `hold`: what pressing and holding it does (Teach explains itself).
    private func action(_ icon: String, _ key: String, _ fill: Color, _ disabled: Bool, hold: (() -> Void)? = nil,
                        run: @escaping () -> Void) -> some View {
        Button {
            // A hold already did its thing: don't also tap.
            if heldKey == key { heldKey = nil; return }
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
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in
            guard let hold else { return }
            heldKey = key
            Haptics.tap(.medium)
            hold()
        })
        .disabled(disabled)
        .opacity(disabled ? 0.45 : 1)
        .coach(key)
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
                    // Care mistakes share the discipline line, so every pet's page is the same
                    // height and swiping between them doesn't jump.
                    bar("discipline", p.discipline, Color(hex: 0xA38BE6),
                        note: p.careMistakes > 0 ? L.t("mistakes_short", p.careMistakes) : nil)
                }
            }
        }
        .padding(12)
        .chunky(Theme.white, radius: 18)
        .opacity(p.stage == .egg ? 0.5 : 1)
        .coach("bars")
    }

    private func bar(_ key: String, _ value: Double, _ color: Color, note: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(L.t(key)).font(Theme.label(11)).lineLimit(1).minimumScaleFactor(0.7)
                if let note {
                    Spacer(minLength: 2)
                    Text(note).font(Theme.label(10)).foregroundStyle(Theme.pink).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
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
        case .pets: PetsSheet(game: game)
        }
    }

    @ViewBuilder private var toast: some View {
        if let t = game.toast {
            Text(t)
                .font(Theme.label(14))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .chunky(Theme.yellow, radius: 12, shadow: 3)
                .padding(.horizontal, 24)
                // Below the top bar, over the pet's window: the coins and buttons stay in sight.
                .padding(.top, 118 + screenInsets.top)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
