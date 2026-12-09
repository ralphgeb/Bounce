import SwiftUI
import WidgetKit

/// What the app leaves for the widget in the shared App Group: the pet and the game clock.
struct Snapshot: Codable {
    var pet: Pet
    var simNow: Date
    var real: Date
    var speed: Double
    var japanese: Bool
}

enum Shared {
    static let group = "group.com.ralphgeb.bounce"
    static let key = "tama.widget"

    static func load() -> Snapshot? {
        guard let raw = UserDefaults(suiteName: group)?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: raw)
    }
}

struct PetEntry: TimelineEntry {
    let date: Date
    let pet: Pet?
    let simNow: Date
    let japanese: Bool
}

/// Runs the pet forward from the app's last save, so the widget shows it getting hungry (and
/// asking for you) even while the app is closed.
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> PetEntry {
        var p = Pet(species: .cat, generation: 1, now: Date())
        p.stage = .teen
        p.name = "Tama"
        return PetEntry(date: Date(), pet: p, simNow: Date(), japanese: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (PetEntry) -> Void) {
        completion(entries().first ?? placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PetEntry>) -> Void) {
        let list = entries()
        completion(Timeline(entries: list.isEmpty ? [placeholder(in: context)] : list, policy: .after(Date().addingTimeInterval(3 * 3600))))
    }

    private func entries() -> [PetEntry] {
        guard let s = Shared.load() else { return [] }
        var p = s.pet
        var sim = s.simNow
        let now = Date()
        let speed = max(1, s.speed)
        // Catch up from the save to now, then one entry every 20 minutes for three hours.
        let behind = now.timeIntervalSince(s.real) * speed
        var steps = min(Int(behind / 60), 3 * 24 * 60)
        while steps > 0 {
            sim = sim.addingTimeInterval(60)
            _ = Sim.step(&p, now: sim, random: { 1 })
            steps -= 1
        }
        var out: [PetEntry] = []
        for i in 0..<10 {
            out.append(PetEntry(date: now.addingTimeInterval(Double(i) * 1200), pet: p, simNow: sim, japanese: s.japanese))
            let minutes = Int(1200 * speed / 60)
            for _ in 0..<min(minutes, 24 * 60) {
                sim = sim.addingTimeInterval(60)
                _ = Sim.step(&p, now: sim, random: { 1 })
            }
        }
        return out
    }
}

/// Pixel art drawn into an image (widgets draw images most reliably).
struct PixelImage: View {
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

struct TamaWidgetView: View {
    let entry: PetEntry
    @Environment(\.widgetFamily) private var family

    private let ink = Color(hex: 0x2B2440)
    private let sky = Color(hex: 0xCFE6FF)
    private let night = Color(hex: 0x413C78)
    private let mint = Color(hex: 0x9FE2C4)

    var body: some View {
        Group {
            if let p = entry.pet {
                if family == .systemSmall { small(p) } else { medium(p) }
            } else {
                VStack(spacing: 6) {
                    PixelImage(rows: Art.icon("egg"), colors: Art.iconColors()).frame(height: 46)
                    Text(entry.japanese ? "Tamaをひらいてね" : "Open Tama").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundStyle(ink)
                }
            }
        }
        .containerBackground(for: .widget) { background }
    }

    private var isNight: Bool {
        guard let p = entry.pet else { return false }
        return Sim.isNight(p.stage == .egg ? .child : p.stage, entry.simNow)
    }

    private var background: some View {
        ZStack(alignment: .bottom) {
            (isNight ? night : sky)
            Rectangle().fill(mint).frame(height: 14).overlay(Rectangle().fill(ink).frame(height: 2), alignment: .top)
        }
    }

    private func mood(_ p: Pet) -> Mood {
        if !p.alive || p.sick { return .sick }
        if p.asleep { return .sleep }
        if p.isHungry || p.isBored || p.isWeak || p.isDirty { return .sad }
        return .happy
    }

    private func sprite(_ p: Pet) -> some View {
        Group {
            if p.stage == .egg {
                PixelImage(rows: Art.icon("egg"), colors: Art.iconColors())
            } else if !p.alive {
                PixelImage(rows: Art.icon("ghost"), colors: Art.iconColors())
            } else {
                PixelImage(rows: trimmed(Art.pet(p.species, p.stage, mood(p))), colors: Art.colors(p.species))
            }
        }
    }

    /// Drops the empty rows above the head so the pet fills the widget.
    private func trimmed(_ rows: [String]) -> [String] {
        let first = rows.firstIndex { $0.contains { $0 != "." } } ?? 0
        return Array(rows[max(0, first - 1)...])
    }

    private func need(_ p: Pet) -> String? {
        if !p.alive { return "ghost" }
        if p.sick { return "skull" }
        if p.asleep && !p.lightsOff && isNight { return "bulb" }
        if p.isHungry { return "onigiri" }
        if p.poops > 0 { return "poop" }
        if p.isBored { return "heart_empty" }
        return nil
    }

    private func small(_ p: Pet) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(p.name.isEmpty ? (entry.japanese ? "たまご" : "Egg") : p.name)
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(isNight ? .white : ink)
                    .lineLimit(1)
                Spacer()
                if let n = need(p) {
                    PixelImage(rows: Art.icon(n), colors: Art.iconColors()).frame(height: 18)
                }
            }
            Spacer(minLength: 0)
            sprite(p).frame(height: 78)
                .padding(.bottom, 6)
        }
    }

    private func medium(_ p: Pet) -> some View {
        HStack(spacing: 14) {
            VStack {
                Spacer(minLength: 0)
                sprite(p).frame(height: 104).padding(.bottom, 6)
            }
            .frame(width: 120)
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(p.name.isEmpty ? (entry.japanese ? "たまご" : "Egg") : p.name)
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                    Spacer()
                    if let n = need(p) { PixelImage(rows: Art.icon(n), colors: Art.iconColors()).frame(height: 20) }
                }
                bar(entry.japanese ? "おなか" : "Hunger", p.hunger, Color(hex: 0xFFD45C))
                bar(entry.japanese ? "ごきげん" : "Happy", p.happy, Color(hex: 0xF7A8BD))
                bar(entry.japanese ? "けんこう" : "Health", p.health, Color(hex: 0xFFC49B))
                Spacer(minLength: 0)
            }
            .foregroundStyle(isNight ? .white : ink)
        }
    }

    private func bar(_ title: String, _ value: Double, _ fill: Color) -> some View {
        let lit = Int((value / 100 * 8).rounded(.up))
        return VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 11, weight: .heavy, design: .rounded))
            HStack(spacing: 2) {
                ForEach(0..<8, id: \.self) { i in
                    Rectangle()
                        .fill(i < lit ? fill : Color.white)
                        .overlay(Rectangle().strokeBorder(ink, lineWidth: 1.5))
                        .frame(height: 9)
                }
            }
        }
    }
}

@main
struct TamaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TamaWidget", provider: Provider()) { entry in
            TamaWidgetView(entry: entry)
        }
        .configurationDisplayName("Tama")
        .description("Your pet, and what it needs.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
