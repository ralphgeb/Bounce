// Compiled into the widget, and into the app's debug builds only (to draw the widget in screenshots).
#if WIDGET || DEBUG
import AppIntents
import SwiftUI
import WidgetKit

// The pet on the home screen, just like in the app: its little sky window with the grid, the
// pet wandering about in pixel steps, its poops, what it's calling for, night and the lights,
// the care bars, and buttons that look after it right there (iOS 17 interactive widgets).
// A press is played back in the app at the moment it happened, so nothing is lost.

// MARK: Time

enum PetClock {
    /// Runs a pet forward on the game clock from `from` (real time) to `to`, with the same dice the
    /// app uses: colds, tantrums and the end come at the same moments here as in the app.
    static func advance(_ p: inout Pet, _ sim: inout Date, from: Date, to: Date, speed: Double) {
        let behind = max(0, to.timeIntervalSince(from)) * max(1, speed)
        var steps = min(Int(behind / 60), 14 * 24 * 60)
        while steps > 0 {
            sim = sim.addingTimeInterval(60)
            _ = Sim.step(&p, now: sim)
            steps -= 1
        }
    }
}

// MARK: The buttons

struct CareIntent: AppIntent {
    static var title: LocalizedStringResource { "Look after your pet" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Care") var action: String
    /// Which pet's widget it was ("" for the pet on screen).
    @Parameter(title: "Pet") var pet: String

    init() {}
    init(_ a: CareAction, pet key: String? = nil) {
        action = a.rawValue
        pet = key ?? ""
    }

    func perform() async throws -> some IntentResult {
        let key: String? = pet.isEmpty ? nil : pet
        guard let a = CareAction(rawValue: action), var s = Shared.loadSnapshot(pet: key) else { return .result() }
        let now = Date()
        var p = s.pet
        var sim = s.simNow
        PetClock.advance(&p, &sim, from: s.real, to: now, speed: s.speed)
        // The press goes in at its exact moment on the game clock, as the app will play it back.
        let exact = s.simNow.addingTimeInterval(now.timeIntervalSince(s.real) * max(1, s.speed))
        let did = p.care(a, now: max(sim, exact))
        s.pet = p
        // Still on the app's minutes: the pet is at `sim`, which was this long before now.
        s.real = now.addingTimeInterval(-max(0, exact.timeIntervalSince(sim)) / max(1, s.speed))
        s.simNow = sim
        // A press it can't take: while it sleeps it just sleeps on (no warning sign), otherwise a
        // short "no".
        s.reaction = did ? a.rawValue : (p.asleep ? "sleep" : "nope")
        s.reactionAt = now
        // Every press sends the pet hopping somewhere new.
        let old = s.spot ?? 0
        s.spot = ([-3, -2, -1, 0, 1, 2, 3].filter { abs($0 - old) >= 2 }).randomElement() ?? 0
        // The copy for this pet, and the on-screen copy too when it's the pet on screen.
        Shared.saveSnapshot(s, pet: p.widgetKey)
        if key == nil || Shared.loadSnapshot()?.pet.widgetKey == p.widgetKey { Shared.saveSnapshot(s) }
        if did { Shared.addAction(WidgetAction(action: a, at: now, pet: p.widgetKey)) }
        // Every Kibi widget on the home screen shows the same moment, not just the one tapped.
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: Which pet

/// One of your pets, to pick in the widget's settings (hold the widget › Edit Widget).
struct PetChoice: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Pet" }
    static var defaultQuery = PetChoiceQuery()
    var id: String
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct PetChoiceQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [PetChoice] {
        Shared.loadPets().filter { identifiers.contains($0.key) }.map { PetChoice(id: $0.key, name: $0.name) }
    }
    func suggestedEntities() async throws -> [PetChoice] {
        Shared.loadPets().map { PetChoice(id: $0.key, name: $0.name + ($0.shared == true ? " 👥" : "")) }
    }
}

struct PickPet: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Which pet" }
    static var description: IntentDescription { "Show one of your pets. Leave it empty for the pet on screen in the app." }
    @Parameter(title: "Pet") var pet: PetChoice?
    init() {}
}

// MARK: Timeline

struct PetEntry: TimelineEntry {
    let date: Date
    /// Which pet (nil: the one on screen in the app).
    var petKey: String? = nil
    let pet: Pet?
    let simNow: Date
    let japanese: Bool
    /// The app's language; nil from older snapshots (then English or Japanese).
    var langCode: String? = nil
    var lang: String { langCode ?? (japanese ? "ja" : "en") }
    var coins: Int?
    var boxes: Int?
    /// Which way it's wandering (a few cells either side), and a step of its little dance.
    var wander = 0
    var beat = 0
    var reaction: String?
}

struct PetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> PetEntry {
        var p = Pet(species: .cat, generation: 1, now: Date())
        p.stage = .teen
        p.name = "Kibi"
        p.hatched = Date().addingTimeInterval(-2 * 86400)
        p.poops = 1
        return PetEntry(date: Date(), pet: p, simNow: Date(), japanese: false, coins: 120, boxes: 3)
    }

    func snapshot(for configuration: PickPet, in context: Context) async -> PetEntry {
        context.isPreview ? placeholder(in: context) : (Self.entries(configuration.pet?.id).first ?? placeholder(in: context))
    }

    func timeline(for configuration: PickPet, in context: Context) async -> Timeline<PetEntry> {
        let list = Self.entries(configuration.pet?.id)
        return Timeline(entries: list.isEmpty ? [placeholder(in: context)] : list, policy: .atEnd)
    }

    /// Where the pet stands in a given minute: it wanders to a new spot every minute, the same
    /// spot for the same minute however often the timeline is rebuilt.
    static func spot(_ minute: Int) -> Int {
        let walk = [0, 2, -1, 3, 1, -2, -3, -1, 2, 0, 3, -2, 1, -3, 2, -1]
        return walk[((minute % walk.count) + walk.count) % walk.count]
    }

    /// Now (with a reaction to the last press, if it was just now), then a new spot every minute
    /// for an hour, then every five minutes for two more hours. The pet is run forward each time.
    static func entries(_ key: String? = nil) -> [PetEntry] {
        guard let s = Shared.loadSnapshot(pet: key) else { return [] }
        let chosen = key != nil && s.pet.widgetKey == key ? key : nil
        var p = s.pet
        var sim = s.simNow
        let now = Date()
        PetClock.advance(&p, &sim, from: s.real, to: now, speed: s.speed)
        var out: [PetEntry] = []
        func entry(_ d: Date, spot: Int, beat: Int, reaction: String? = nil) -> PetEntry {
            var e = PetEntry(date: d, petKey: chosen, pet: p, simNow: sim, japanese: s.japanese, coins: s.coins, boxes: s.boxes,
                             wander: spot, beat: beat, reaction: reaction)
            e.langCode = s.lang
            return e
        }
        var t = now
        let minuteNow = Int(now.timeIntervalSince1970 / 60)
        var lastSpot = Self.spot(minuteNow)
        let settle: Double = s.reaction == "nope" || s.reaction == "sleep" ? 8 : 40
        if let at = s.reactionAt, now.timeIntervalSince(at) < settle {
            // The reaction, then it settles where it hopped to.
            lastSpot = s.spot ?? lastSpot
            out.append(entry(now, spot: lastSpot, beat: 1, reaction: s.reaction))
            let calm = at.addingTimeInterval(settle)
            PetClock.advance(&p, &sim, from: t, to: calm, speed: s.speed)
            t = calm
            out.append(entry(t, spot: lastSpot, beat: 0))
        } else {
            out.append(entry(now, spot: lastSpot, beat: 0))
        }
        var next = Date(timeIntervalSince1970: Double(minuteNow + 1) * 60)
        if next <= t { next = next.addingTimeInterval(60) }
        var i = 0
        while out.count < 96 {
            let gap: Double = i < 60 ? 60 : 300
            PetClock.advance(&p, &sim, from: t, to: next, speed: s.speed)
            t = next
            let m = Int(t.timeIntervalSince1970 / 60)
            var sp = Self.spot(m)
            if sp == lastSpot { sp = Self.spot(m + 5) }
            lastSpot = sp
            out.append(entry(t, spot: sp, beat: m))
            next = t.addingTimeInterval(gap)
            i += 1
        }
        return out
    }
}

// MARK: Look

enum W {
    static let ink = Color(hex: 0x1E2A47)
    static let paper = Color(hex: 0xF8F2E7)
    static let sky = Color(hex: 0xDDE7C7)
    static let skyGrid = Color(hex: 0xCCD9AF)
    static let night = Color(hex: 0x22304F)
    static let nightGrid = Color(hex: 0x2C3B5F)
    static let mint = Color(hex: 0x5CCAB6)
    static let yellow = Color(hex: 0xFFBE45)
    static let pink = Color(hex: 0xFF8C6E)
    static let peach = Color(hex: 0xF7D3A6)
    static let lilac = Color(hex: 0x6E9BF5)
    static let lavender = Color(hex: 0xD6E6FA)
    static let muted = Color(hex: 0x75809A)

    static func font(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
}

/// Pixel art drawn into an image (widgets draw images most reliably).
struct WidgetPixels: View {
    let rows: [String]
    let colors: [Character: Color]
    var flipped = false

    var body: some View {
        let w = rows.map(\.count).max() ?? 1
        let h = max(1, rows.count)
        let scale = 8
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w * scale, height: h * scale))
        let img = renderer.image { ctx in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() where ch != "." {
                    guard let c = colors[ch] else { continue }
                    UIColor(c).setFill()
                    let px = flipped ? (w - 1 - x) : x
                    ctx.fill(CGRect(x: px * scale, y: y * scale, width: scale, height: scale))
                }
            }
        }
        Image(uiImage: img)
            .interpolation(.none)
            .resizable()
            .aspectRatio(CGFloat(w) / CGFloat(h), contentMode: .fit)
    }
}

/// A pet with its hat, drawn into one image: the hat may poke above the 16-cell sprite, so the
/// image grows `extra` rows on top.
struct WidgetPetImage: View {
    let rows: [String]
    let colors: [Character: Color]
    let hat: [String]
    let hatColors: [Character: Color]
    let hatTop: Int
    let extra: Int
    var flipped = false

    var body: some View {
        let w = 16
        let h = 16 + extra
        let scale = 8
        let img = UIGraphicsImageRenderer(size: CGSize(width: w * scale, height: h * scale)).image { ctx in
            func draw(_ rs: [String], _ cs: [Character: Color], x0: Int, y0: Int, flip: Bool) {
                let rw = rs.map(\.count).max() ?? 0
                for (y, row) in rs.enumerated() {
                    for (x, ch) in row.enumerated() where ch != "." {
                        guard let c = cs[ch] else { continue }
                        UIColor(c).setFill()
                        let px = flip ? (rw - 1 - x) : x
                        ctx.fill(CGRect(x: (x0 + px) * scale, y: (y0 + y) * scale, width: scale, height: scale))
                    }
                }
            }
            draw(rows, colors, x0: 0, y0: extra, flip: flipped)
            if !hat.isEmpty {
                let hw = hat.map(\.count).max() ?? 0
                draw(hat, hatColors, x0: 8 - hw / 2, y0: hatTop, flip: false)
            }
        }
        Image(uiImage: img)
            .interpolation(.none)
            .resizable()
            .aspectRatio(CGFloat(w) / CGFloat(h), contentMode: .fit)
    }
}

/// The grid lines of the pet's sky.
struct WidgetGrid: Shape {
    let cell: CGFloat
    func path(in r: CGRect) -> Path {
        var p = Path()
        // Dots, matching the app's sky.
        var y = r.minY + cell / 2
        while y <= r.maxY {
            var x = r.minX + cell / 2
            while x <= r.maxX { p.addRect(CGRect(x: x - 1.25, y: y - 1.25, width: 2.5, height: 2.5)); x += cell }
            y += cell
        }
        return p
    }
}

/// A chunky card: a fill, an ink outline and a hard shadow below, like the app's buttons.
struct WidgetCard: ViewModifier {
    let fill: Color
    var radius: CGFloat = 10
    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(W.ink).offset(y: 2.5)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
                    RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(W.ink, lineWidth: 2)
                }
            )
    }
}

extension View {
    func widgetCard(_ fill: Color, radius: CGFloat = 10) -> some View { modifier(WidgetCard(fill: fill, radius: radius)) }
}

// MARK: The widget

struct TamaWidgetView: View {
    let entry: PetEntry
    /// Set to draw a given size outside a widget (the app's screenshots).
    var size: WidgetFamily?
    /// Just the pet in its window, no buttons or bars (the second widget).
    var petOnly = false
    @Environment(\.widgetFamily) private var envFamily
    private var family: WidgetFamily { size ?? envFamily }

    var body: some View {
        Group {
            if let p = entry.pet, petOnly {
                bare(p)
            } else if let p = entry.pet {
                switch family {
                case .systemSmall: small(p)
                case .systemMedium: medium(p)
                case .systemLarge: large(p)
                case .accessoryCircular: circular(p)
                case .accessoryRectangular: rectangular(p)
                case .accessoryInline: Text("\(name(p)) · \(status(p))")
                default: small(p)
                }
            } else {
                VStack(spacing: 6) {
                    WidgetPixels(rows: Art.icon("egg"), colors: Art.iconColors()).frame(height: 46)
                    Text(t("open_kibi", "Open Kibi", "Kibiをひらいてね")).font(W.font(13)).foregroundStyle(W.ink)
                }
            }
        }
        .widgetURL(URL(string: "kibi://home"))
        .containerBackground(for: .widget) {
            if family == .accessoryCircular || family == .accessoryRectangular || family == .accessoryInline {
                Color.clear
            } else if petOnly {
                (isNight || entry.pet?.lightsOff == true) ? W.night : W.sky
            } else {
                W.paper
            }
        }
    }

    // MARK: Sizes

    /// The pet alone, filling the widget edge to edge, with its name in a little tag.
    private func bare(_ p: Pet) -> some View {
        let pixel: CGFloat = family == .systemLarge ? 10 : (family == .systemMedium ? 6 : 5)
        return window(p, pixel: pixel, framed: false)
            .overlay(alignment: .topLeading) {
                Text(name(p)).font(W.font(family == .systemSmall ? 11 : 13)).foregroundStyle(W.ink)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(.white))
                    .overlay(Capsule().strokeBorder(W.ink, lineWidth: 1.5))
                    .padding(10)
            }
    }

    private func small(_ p: Pet) -> some View {
        VStack(spacing: 6) {
            header(p, compact: true)
            window(p, pixel: 4)
            buttons(p, count: 3, labels: false)
        }
    }

    private func medium(_ p: Pet) -> some View {
        HStack(spacing: 10) {
            window(p, pixel: 5)
                .frame(width: 132)
            VStack(alignment: .leading, spacing: 5) {
                header(p, compact: false)
                bar(t("hunger", "Hunger", "おなか"), p.hunger, W.yellow)
                bar(t("happy", "Happy", "ごきげん"), p.happy, W.pink)
                bar(p.sick ? t("health_sick", "Health · sick", "けんこう・かぜ") : t("health", "Health", "けんこう"), p.health, p.sick ? W.pink : Color(hex: 0x8FCB6B))
                Spacer(minLength: 0)
                buttons(p, count: 4, labels: false)
            }
        }
    }

    private func large(_ p: Pet) -> some View {
        VStack(spacing: 8) {
            header(p, compact: false)
            window(p, pixel: 7)
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 4) {
                    bar(t("hunger", "Hunger", "おなか"), p.hunger, W.yellow)
                    bar(t("happy", "Happy", "ごきげん"), p.happy, W.pink)
                    bar(t("rest", "Rest", "やすみ"), p.energy, W.lilac)
                }
                VStack(spacing: 4) {
                    bar(t("clean", "Clean", "きれい"), p.hygiene, W.mint)
                    bar(p.sick ? t("health_sick", "Health · sick", "けんこう・かぜ") : t("health", "Health", "けんこう"), p.health, p.sick ? W.pink : Color(hex: 0x8FCB6B))
                    bar(t("discipline", "Discipline", "しつけ"), p.discipline, Color(hex: 0xA38BE6))
                }
            }
            VStack(spacing: 7) {
                HStack(spacing: 7) {
                    careButton(.meal, p, label: true)
                    careButton(.snack, p, label: true)
                    careButton(.pat, p, label: true)
                }
                HStack(spacing: 7) {
                    careButton(.clean, p, label: true)
                    careButton(.medicine, p, label: true)
                    careButton(.light, p, label: true)
                }
            }
        }
    }

    private func circular(_ p: Pet) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            sprite(p, height: 40).padding(5)
        }
        .widgetAccentable()
    }

    private func rectangular(_ p: Pet) -> some View {
        HStack(spacing: 8) {
            sprite(p, height: 40).frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(name(p)).font(W.font(15)).lineLimit(1)
                Text(status(p)).font(.system(size: 13, weight: .semibold, design: .rounded)).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .widgetAccentable()
    }

    // MARK: Pieces

    private func header(_ p: Pet, compact: Bool) -> some View {
        HStack(spacing: 5) {
            Text(name(p)).font(W.font(compact ? 13 : 15)).foregroundStyle(W.ink).lineLimit(1).minimumScaleFactor(0.7)
            if !compact {
                Text(status(p)).font(W.font(10)).foregroundStyle(W.ink)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(statusColor(p)))
                    .overlay(Capsule().strokeBorder(W.ink, lineWidth: 1.5))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            if family == .systemLarge, let c = entry.coins {
                HStack(spacing: 3) {
                    WidgetPixels(rows: Art.icon("coin"), colors: Art.iconColors(accent: W.yellow)).frame(height: 13)
                    Text("\(c)").font(W.font(12)).foregroundStyle(W.ink)
                }
                if let b = entry.boxes {
                    HStack(spacing: 3) {
                        WidgetPixels(rows: Art.icon("bolt"), colors: Art.iconColors()).frame(height: 13)
                        Text("\(b)").font(W.font(12)).foregroundStyle(W.ink)
                    }
                }
            } else if compact, let n = need(p) {
                WidgetPixels(rows: Art.icon(n), colors: Art.iconColors()).frame(height: 15)
            }
        }
    }

    private var isNight: Bool {
        guard let p = entry.pet else { return false }
        return Sim.isNight(p.stage == .egg ? .child : p.stage, entry.simNow, zone: p.zone)
    }

    /// The pet's little world: sky (or night) with the grid, the ground, its poops, the pet
    /// wandering, what it's calling for, and the dark when the light is off.
    private func window(_ p: Pet, pixel: CGFloat, framed: Bool = true) -> some View {
        let dark = isNight || p.lightsOff
        let off = !p.alive || p.stage == .egg
        // The whole window is a button: tap the pet and it gets a pat and hops somewhere new.
        return Button(intent: CareIntent(.pat, pet: entry.petKey)) {
            windowBody(p, pixel: pixel, dark: dark)
        }
        .buttonStyle(.plain)
        .disabled(off)
        .clipShape(RoundedRectangle(cornerRadius: framed ? 12 : 0, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: framed ? 12 : 0, style: .continuous).strokeBorder(W.ink, lineWidth: framed ? 2.5 : 0))
    }

    private func windowBody(_ p: Pet, pixel: CGFloat, dark: Bool) -> some View {
        GeometryReader { g in
            let ground = max(8, pixel * 2.5)
            let spriteH = pixel * 16
            let maxShift = max(0, (g.size.width - spriteH) / 2 - pixel * 2)
            let shift = min(maxShift, CGFloat(entry.wander) * pixel * 2.5)
            ZStack(alignment: .bottom) {
                (dark ? W.night : W.sky)
                WidgetGrid(cell: pixel * 4).fill(dark ? W.nightGrid : W.skyGrid)
                // Stars at night.
                if dark {
                    ForEach(0..<4, id: \.self) { i in
                        Rectangle().fill(W.yellow.opacity(0.8)).frame(width: pixel * 0.8, height: pixel * 0.8)
                            .position(x: g.size.width * [0.15, 0.4, 0.7, 0.88][i], y: g.size.height * [0.15, 0.3, 0.12, 0.35][i])
                    }
                }
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Rectangle().fill(W.ink).frame(height: 2)
                    Rectangle().fill(dark ? W.mint.opacity(0.55) : W.mint).frame(height: ground)
                }
                // Poops along the ground.
                HStack(spacing: pixel) {
                    ForEach(0..<min(p.poops, 3), id: \.self) { _ in
                        WidgetPixels(rows: Art.icon("poop"), colors: Art.iconColors(accent: Color(hex: 0xA8714A))).frame(height: pixel * 5)
                            .transition(.scale(scale: 0.2).combined(with: .opacity))
                    }
                    Spacer(minLength: 0)
                }
                .animation(.spring(response: 0.5, dampingFraction: 0.6), value: p.poops)
                .padding(.leading, pixel * 2)
                .padding(.bottom, ground - pixel)
                // It walks over to its new spot with a springy bounce (the animation plays as the
                // widget changes: every minute, and after each tap).
                sprite(p, height: spriteH)
                    .offset(x: shift, y: -ground + pixel + (entry.reaction != nil && !p.asleep ? -pixel * 3 : (entry.beat % 2 == 1 && !p.asleep ? -pixel : 0)))
                    .animation(.spring(response: 0.9, dampingFraction: 0.5), value: entry.wander)
                    .animation(.spring(response: 0.35, dampingFraction: 0.35), value: entry.reaction)
                // What it needs, in a bubble up top.
                if let n = entry.reaction.flatMap(reactionIcon) ?? need(p) {
                    VStack {
                        HStack {
                            Spacer()
                            WidgetPixels(rows: Art.icon(n), colors: Art.iconColors(accent: W.yellow))
                                .frame(height: pixel * 4.5)
                                .padding(pixel * 1.2)
                                .background(RoundedRectangle(cornerRadius: pixel * 1.5).fill(.white))
                                .overlay(RoundedRectangle(cornerRadius: pixel * 1.5).strokeBorder(W.ink, lineWidth: 1.5))
                                .id(n)
                                .transition(.scale(scale: 0.2, anchor: .bottomLeading).combined(with: .opacity))
                        }
                        Spacer()
                    }
                    .padding(pixel * 1.2)
                }
                if p.asleep {
                    VStack {
                        HStack {
                            WidgetPixels(rows: Art.icon("z"), colors: ["k": .white]).frame(height: pixel * 3)
                                .offset(x: shift + pixel * 9, y: 0)
                            Spacer()
                        }
                        Spacer()
                    }
                    .padding(.top, pixel * 3).padding(.leading, g.size.width / 2)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .contentShape(Rectangle())
        }
    }

    /// The pet (with its hat drawn on, as in the app), `height` tall for the 16-cell sprite.
    private func sprite(_ p: Pet, height: CGFloat) -> some View {
        Group {
            if p.stage == .egg {
                WidgetPixels(rows: Art.icon("egg"), colors: Art.iconColors()).frame(height: height * 0.7)
            } else {
                // A pet that died is drawn as itself with X eyes (mood .dead), its ghost above it.
                let rows = Art.pet(p.species, p.stage, mood(p))
                let hatRows = p.hat.map(Art.icon) ?? []
                let top = headTop(p.stage) - hatRows.count + ((p.hat == "hat_bow" || p.hat == "hat_flower") ? 1 : 0)
                let extra = hatRows.isEmpty ? 0 : max(0, -top)
                WidgetPetImage(rows: rows, colors: Art.colors(p.species, form: p.form),
                               hat: hatRows, hatColors: Art.iconColors(accent: W.yellow, second: W.lilac),
                               hatTop: top + extra, extra: extra, flipped: entry.wander < 0)
                    .frame(height: height * CGFloat(16 + extra) / 16)
            }
        }
    }

    /// The row where the head starts, per stage (as in the app).
    private func headTop(_ s: Stage) -> Int {
        switch s {
        case .egg, .baby: return 8
        case .child: return 7
        case .teen: return 6
        case .adult: return 5
        case .senior: return 6
        }
    }

    private func mood(_ p: Pet) -> Mood {
        if !p.alive { return .dead }
        // Asleep stays asleep, whatever was just pressed (as in the app).
        if p.asleep { return .sleep }
        if let r = entry.reaction {
            switch r {
            case "meal", "snack": return .eat
            case "nope": return .sad
            default: return .happy
            }
        }
        if p.sick { return .sick }
        if p.isHungry || p.isBored || p.isWeak || p.isDirty { return .sad }
        return entry.beat % 3 == 2 ? .blink : (entry.beat % 4 == 1 ? .happy : .idle)
    }

    private func reactionIcon(_ r: String) -> String? {
        switch r {
        case "meal": return "onigiri"
        case "snack": return "cake"
        case "pat": return "heart"
        case "clean": return "sparkle"
        case "medicine": return "pill"
        case "light": return "bulb"
        case "nope": return "bang"
        case "scold": return "teach"
        default: return nil
        }
    }

    private func need(_ p: Pet) -> String? {
        if !p.alive { return "ghost" }
        if p.stage == .egg { return nil }
        if p.sick { return "thermo" }
        if p.asleep && !p.lightsOff && isNight { return "bulb" }
        if p.isHungry { return "onigiri" }
        if p.poops > 0 { return "poop" }
        if p.tantrum { return "tantrum" }
        if p.isBored { return "heart_empty" }
        return nil
    }

    /// The buttons, always in the same places (so they don't jump about after a tap): meal, clean,
    /// pat (medicine instead while it's sick), light. The one it needs most is highlighted.
    private func picks(_ p: Pet, count: Int) -> [CareAction] {
        let all: [CareAction] = [.meal, .clean, p.sick ? .medicine : .pat, .light]
        if count >= 4 { return all }
        // Three: drop whichever matters least right now.
        if p.sick { return [.medicine, .meal, .clean] }
        if p.asleep || p.lightsOff || isNight { return [.meal, .clean, .light] }
        return [.meal, .clean, .pat]
    }

    private func buttons(_ p: Pet, count: Int, labels: Bool) -> some View {
        HStack(spacing: 6) {
            ForEach(picks(p, count: count), id: \.self) { careButton($0, p, label: labels) }
        }
    }

    private func careButton(_ a: CareAction, _ p: Pet, label: Bool) -> some View {
        let off = !p.alive || p.stage == .egg
        return Button(intent: CareIntent(a, pet: entry.petKey)) {
            VStack(spacing: 2) {
                WidgetPixels(rows: Art.icon(icon(a)), colors: Art.iconColors(accent: W.yellow))
                    .frame(height: label ? 18 : 17)
                if label {
                    Text(title(a)).font(W.font(10)).foregroundStyle(a == .light && p.lightsOff ? .white : W.ink).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, label ? 6 : 7)
            .widgetCard(fill(a, p), radius: 9)
        }
        .buttonStyle(.plain)
        .disabled(off)
        .opacity(off ? 0.45 : 1)
    }

    private func icon(_ a: CareAction) -> String {
        switch a {
        case .meal: return "onigiri"
        case .snack: return "cake"
        case .clean: return "sparkle"
        case .medicine: return "pill"
        case .pat: return "heart"
        case .light: return "bulb"
        case .scold: return "teach"
        }
    }

    private func title(_ a: CareAction) -> String {
        switch a {
        case .meal: return t("meal", "Meal", "ごはん")
        case .snack: return t("snack", "Snack", "おやつ")
        case .clean: return t("wash", "Clean", "おそうじ")
        case .medicine: return t("medicine", "Medicine", "くすり")
        case .pat: return t("pet", "Pat", "なでる")
        case .light: return t("light", "Light", "でんき")
        case .scold: return t("teach", "Teach", "しつけ")
        }
    }

    private func fill(_ a: CareAction, _ p: Pet) -> Color {
        switch a {
        case .meal: return W.yellow
        case .snack: return W.pink
        case .clean: return W.mint
        case .medicine: return W.pink
        case .pat: return W.lavender
        case .light: return p.lightsOff ? W.night : .white
        case .scold: return .white
        }
    }

    private func bar(_ title: String, _ value: Double, _ fill: Color) -> some View {
        let lit = Int((value / 100 * 8).rounded(.up))
        return VStack(alignment: .leading, spacing: 2) {
            Text(title).font(W.font(10)).foregroundStyle(W.ink).lineLimit(1)
            HStack(spacing: 1.5) {
                ForEach(0..<8, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(i < lit ? fill : Color.white)
                        .overlay(RoundedRectangle(cornerRadius: 1.5).strokeBorder(W.ink, lineWidth: 1.3))
                        .frame(height: 7)
                }
            }
        }
    }

    /// The word in the app's language: English and Japanese inline, the rest from Resources/l10n.
    private func t(_ key: String, _ en: String, _ ja: String) -> String {
        switch entry.lang {
        case "en": return en
        case "ja": return ja
        default: return Words.lookup(key, entry.lang) ?? en
        }
    }

    private func name(_ p: Pet) -> String {
        p.stage == .egg || p.name.isEmpty ? t("st.egg", "Egg", "たまご") : p.name
    }

    private func status(_ p: Pet) -> String {
        if !p.alive { return t("w_gone", "Gone to the stars · open Kibi", "おほしさまになった · Kibiをひらいてね") }
        let words: [String: (String, String)] = [
            "ok": ("Ok", "げんき"), "hungry": ("Hungry", "おなかすいた"), "sad": ("Bored", "たいくつ"),
            "sleepy": ("Sleepy", "ねむい"), "asleep": ("Asleep", "おやすみ中"), "dirty": ("Dirty", "よごれてる"),
            "sick": ("Sick", "びょうき"), "lonely": ("Lonely", "さみしい"), "tantrum": ("Naughty", "わがまま"),
            "weak": ("Weak", "よわってる"), "egg_status": ("Warming", "あたためちゅう"),
        ]
        let key = Sim.status(p, now: entry.simNow)
        let w = words[key] ?? ("Ok", "げんき")
        return t(words[key] == nil ? "ok" : key, w.0, w.1)
    }

    private func statusColor(_ p: Pet) -> Color {
        if !p.alive { return W.pink }
        switch Sim.status(p, now: entry.simNow) {
        case "ok", "asleep", "egg_status": return W.mint
        case "sick", "weak", "hungry": return W.pink
        default: return W.yellow
        }
    }
}

#endif
