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
    @State private var pageWidth: CGFloat = 380
    @State private var askStars = false

    var body: some View {
        GeometryReader { geo in
            if Layout.split(CGSize(width: geo.size.width - screenInsets.leading - screenInsets.trailing,
                                   height: geo.size.height - screenInsets.top - screenInsets.bottom)) {
                split(geo.size)
            } else {
                let width = min(geo.size.width - 32, 720)   // the margins every row lines up with (the column above sets the size)
                let tight = geo.size.height < 640
                VStack(spacing: tight ? 8 : 12) {
                    topBar
                    petTabs
                    page { peek in
                        VStack(spacing: tight ? 8 : 12) {
                            screen(width: width, peek: peek)
                                .frame(maxHeight: .infinity)
                            actions(tight: tight, peek: peek)
                            care(tight: tight, peek: peek)
                        }
                    }
                }
                .frame(width: width)
                .padding(.top, 6)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .sheet(item: $sheet) { s in
                    sheetView(s).readingDirection()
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
                        .readingDirection()
                }
                .transition(.opacity)
            }
        }
        .alert(L.t("to_stars_q", game.pet.stage == .egg || game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name), isPresented: $askStars) {
            Button(game.starsButton, role: .destructive) { game.sendToStars(nil) }
            Button(L.t("cancel"), role: .cancel) {}
        } message: {
            Text(game.starsBody)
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
        return Group {
            if let s = sheet {
                HStack(alignment: .top, spacing: 16) {
                    VStack(spacing: 12) {
                        petTabs
                        if s == .settings {
                            // Settings is about the app, not the pet: the pet waits as a quiet emblem.
                            emblem(open: s)
                        } else {
                            // Feed, Play, the shop…: the pet stays live on the left while you choose.
                            screen(width: half, radius: r).frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: half)
                    .frame(maxHeight: .infinity)
                    sheetView(s).readingDirection()
                        .environment(\.paneClose, { withAnimation(.snappy(duration: 0.25)) { sheet = nil } })
                        .environment(\.inPane, true)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Theme.paper)
                        .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
                        .id(s)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                        .frame(width: half)
                        .frame(maxHeight: .infinity)
                }
                .transition(.opacity)
            } else {
                // The tabs and the top bar stay put; the pet's window, its buttons and its bars
                // are one page, and a swipe carries the whole page across (the next pet's page,
                // the same layout, comes in behind it).
                VStack(spacing: 12) {
                    HStack(alignment: .center, spacing: 16) {
                        petTabs.frame(width: half, alignment: .leading)
                        topBar.frame(width: half)
                    }
                    page { peek in
                        HStack(alignment: .top, spacing: 16) {
                            screen(width: half, radius: r, peek: peek)
                                .frame(width: half)
                                .frame(maxHeight: .infinity)
                            VStack(spacing: tight ? 8 : 12) {
                                Spacer(minLength: 0)
                                actions(tight: tight, peek: peek)
                                care(tight: tight, peek: peek)
                            }
                            .frame(width: half)
                            .frame(maxHeight: .infinity)
                        }
                    }
                }
                .transition(.opacity)
            }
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
    /// `peek`: the same page for a pet next door, drawn still while it slides in.
    private func screen(width: CGFloat, radius: CGFloat = 20, peek: Game.Page? = nil) -> some View {
        let p = peek?.pet ?? game.pet
        let byWidth = max(5, ((width - 28) * 0.43 / 14).rounded(.down))
        return VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                let pixel = max(4, min(byWidth, (g.size.height / 19).rounded(.down)))
                if peek != nil {
                    stillWindow(p, pixel: pixel)
                        .frame(width: g.size.width, height: g.size.height)
                } else {
                    PetStage(game: game, pixel: pixel)
                        .frame(width: g.size.width, height: g.size.height)
                }
            }
            .frame(minHeight: 120)
            .overlay(alignment: .topTrailing) { if peek == nil { sharedBadge.padding(8) } }
            .coach("pet", peek == nil)
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    Group {
                        if p.stage == .egg {
                            Text(L.t("st.egg")).font(Theme.label(22))
                        } else {
                            Text(p.name).font(Theme.label(22)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                    // Press and hold the name: send this pet to the stars and start a new one.
                    .contextMenu {
                        if game.canSendToStars(nil) {
                            Button(role: .destructive) { askStars = true } label: { Label(L.t("to_stars"), systemImage: "sparkles") }
                        }
                    }
                    HStack(spacing: 6) {
                        if p.stage != .egg {
                            Chip(text: "\(L.species(p.species)) · \(p.sage == true ? L.t("sage") : L.stage(p.stage))", fill: p.form == 1 || p.sage == true ? Theme.yellow : Theme.peach, icon: p.form == 1 || p.sage == true ? "star" : nil)
                        }
                        Chip(text: L.t(Sim.status(p, now: game.simNow)), fill: statusColor(p))
                    }
                }
                Spacer(minLength: 0)
                Button { sheet = .friends } label: {
                    Icon("friends", dot: 2.5).frame(width: 44, height: 44)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.mint, radius: 12))
                .accessibilityLabel(L.t("friends"))
                .coach("friends", peek == nil)
            }
            .foregroundStyle(Theme.ink)
        }
        .padding(12)
        .chunky(Theme.white, radius: radius)
    }

    /// A whole page per pet. Swiping drags the whole page with your finger and the next pet's page
    /// (the very same layout, drawn still) comes in right behind it; let go past a third of the way
    /// (or flick) and it carries on across.
    private func page<V: View>(@ViewBuilder _ content: @escaping (Game.Page?) -> V) -> some View {
        let gap: CGFloat = 16
        return ZStack {
            content(nil)
                .offset(x: drag)
            if drag != 0, let n = neighbour(drag < 0 ? 1 : -1) {
                content(n)
                    .offset(x: drag + (drag < 0 ? 1 : -1) * (pageWidth + gap))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .background(GeometryReader { g in
            Color.clear
                .onAppear { pageWidth = g.size.width }
                .onChange(of: g.size.width) { _, w in pageWidth = w; drag = 0 }   // a new shape: no half-done swipe
        })
        .contentShape(Rectangle())
        .simultaneousGesture(swipe, including: game.petCount > 1 ? .all : .subviews)
    }

    /// The pet one step along (1 next, -1 previous), if there is one.
    private func neighbour(_ step: Int) -> Game.Page? {
        let list = game.pages
        guard let i = list.firstIndex(where: { $0.slot == nil }), list.indices.contains(i + step) else { return nil }
        return list[i + step]
    }

    /// The pet's window without the motion: its sky, ground, mess and the pet standing in the middle.
    private func stillWindow(_ p: Pet, pixel: CGFloat) -> some View {
        let night = Sim.isNight(p.stage == .egg ? .child : p.stage, game.simNow, zone: p.zone)
        let mood: Mood = !p.alive ? .dead : p.asleep ? .sleep : p.sick ? .sick : .idle
        return ZStack(alignment: .bottom) {
            GridSky(night: night, cell: pixel * 2)
            Rectangle().fill(Theme.mint).frame(height: pixel * 1.5)
                .overlay(Rectangle().fill(Theme.ink).frame(height: 2), alignment: .top)
            HStack(alignment: .bottom, spacing: pixel * 0.5) {
                ForEach(0..<p.poops, id: \.self) { _ in Icon("poop", dot: pixel * 0.45) }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, pixel).padding(.bottom, pixel * 1.5)
            PetSprite(species: p.species, stage: p.stage, mood: mood, hat: p.sage == true && p.hat == nil ? "hat_sage" : p.hat,
                      pixel: pixel, form: p.form)
                .offset(y: -pixel * 1.5)
            if p.lightsOff { Rectangle().fill(Theme.ink.opacity(0.78)) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink, lineWidth: Theme.border))
    }

    /// Slides the page off to one side, then shows the pet that came in (its card is already
    /// where the page was, so the swap is seamless).
    private func turn(_ step: Int, to id: UUID) {
        let gap: CGFloat = 16
        let target = (step > 0 ? -1 : 1) * (pageWidth + gap)
        Sound.shared.play("select", volume: 0.6)
        Haptics.tap(.light)
        withAnimation(.easeOut(duration: 0.24)) { drag = target } completion: {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                game.switchPet(to: id)
                drag = 0
            }
        }
    }

    /// Tapping a pet at the top: the same slide, the way its tab lies.
    private func show(_ id: UUID) {
        let list = game.pages
        let from = list.firstIndex { $0.slot == nil } ?? 0, to = list.firstIndex { $0.slot == id } ?? 0
        if abs(to - from) == 1 {
            turn(to - from, to: id)
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { game.switchPet(to: id) }
        }
    }

    /// Swipe left or right on the pet for your other pets (a friend's shared pet has its own page).
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { v in
                guard abs(v.translation.width) > abs(v.translation.height) else { return }
                let x = v.translation.width
                // With a pet that way, the page follows your finger; at the end of the row it resists.
                drag = neighbour(x < 0 ? 1 : -1) != nil ? x : x / (1 + abs(x) / 120) * 0.4
            }
            .onEnded { v in
                let dx = v.translation.width
                let flick = v.predictedEndTranslation.width
                let step = dx < 0 ? 1 : -1
                let far = abs(dx) > pageWidth / 3 || (abs(flick) > pageWidth * 0.6 && abs(dx) > 40)
                if far && abs(dx) > abs(v.translation.height), let n = neighbour(step), let id = n.slot {
                    Stats.shared.tap("swipe_pet")
                    turn(step, to: id)
                } else {
                    if abs(dx) > 70 && neighbour(step) == nil { Haptics.tap(.rigid) }
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { drag = 0 }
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

    private func statusColor(_ p: Pet) -> Color {
        switch Sim.status(p, now: game.simNow) {
        case "ok", "asleep", "egg_status": return Theme.mint
        case "sick", "weak", "hungry": return Theme.pink
        default: return Theme.yellow
        }
    }

    // MARK: Buttons

    private func actions(tight: Bool, peek: Game.Page? = nil) -> some View {
        let p = peek?.pet ?? game.pet
        let off = p.stage == .egg || !p.alive
        return VStack(spacing: tight ? 8 : 10) {
            HStack(spacing: 10) {
                action("onigiri", "feed", Theme.yellow, off, coach: peek == nil) { sheet = .feed }
                action("ball", "play", Theme.lilac, off, coach: peek == nil) { sheet = .play }
                action("sparkle", "wash", Theme.mint, off, coach: peek == nil) { game.clean() }
                action("bulb", "light", p.lightsOff ? Theme.night : Theme.white, off, coach: peek == nil) { game.toggleLight() }
            }
            HStack(spacing: 10) {
                action("pill", "medicine", Theme.pink, off, coach: peek == nil) { game.medicine() }
                action("teach", "teach", p.tantrum ? Theme.lavender : Theme.white, off, coach: peek == nil, hold: { aboutTeach = true }) {
                    // The first time, say what Teach does before doing it.
                    if teachExplained { game.scold() } else { aboutTeach = true }
                }
                action("steps", "walk", Theme.mint, false, coach: peek == nil) { sheet = .walk }
                action("coin", "shop", Theme.yellow, false, coach: peek == nil) { sheet = .shop }
            }
        }
        .coach("actions", peek == nil)
    }

    /// A care button. `hold`: what pressing and holding it does (Teach explains itself).
    private func action(_ icon: String, _ key: String, _ fill: Color, _ disabled: Bool, coach: Bool = true, hold: (() -> Void)? = nil,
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
        .coach(key, coach)
    }

    // MARK: Care bars

    /// Six short bars in two columns, with weight, age and steps on the header line.
    private func care(tight: Bool, peek: Game.Page? = nil) -> some View {
        let p = peek?.pet ?? game.pet
        return VStack(alignment: .leading, spacing: tight ? 6 : 8) {
            HStack(spacing: 10) {
                PixelText(L.t("care"), dot: 2)
                Spacer(minLength: 4)
                stat("\(p.weight)G", L.t("weight"))
                stat("\(Int(p.ageDays(game.simNow)))", L.t("age"))
                stat("\(p.careMistakes)", L.t("mistakes_stat"))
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
                    bar("discipline", p.discipline, Color(hex: 0xA38BE6))
                }
            }
        }
        .padding(12)
        .chunky(Theme.white, radius: 18)
        .opacity(p.stage == .egg ? 0.5 : 1)
        .coach("bars", peek == nil)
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
