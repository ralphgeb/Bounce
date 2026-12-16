import SwiftUI

/// Past pets, and which animals you've met (the unicorn stays a secret until it hatches).
struct AlbumSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }

    @State private var page = AlbumSheet.startPage     // journal, pets, collection
    @State private var sub = AlbumSheet.startSub       // inside the journal: story, helpers
    @State private var askStars = false
    static var startPage = 0
    static var startSub = 0

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("album")) { dismiss() }
                HStack(spacing: 8) {
                    tab(0, "alb_journey")
                    tab(1, "alb_pets")
                    tab(2, "alb_collection")
                }
                switch page {
                case 1: petsPage
                case 2: collectionPage
                default:
                    subTabs
                    if sub == 1 { helpersPage } else { journeyPage; starsCard }
                }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .alert(L.t("to_stars_q", petName), isPresented: $askStars) {
            Button(game.starsButton, role: .destructive) { game.sendToStars(nil); dismiss() }
            Button(L.t("cancel"), role: .cancel) {}
        } message: { Text(game.starsBody) }
    }

    /// Story | Helpers, a smaller switch inside the Journal tab.
    private var subTabs: some View {
        HStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { i in
                let key = i == 0 ? "alb_story" : "alb_helpers"
                let icon = i == 0 ? "book" : "friends"
                Button {
                    Sound.shared.play("tap", volume: 0.5)
                    withAnimation(.snappy(duration: 0.2)) { sub = i }
                } label: {
                    HStack(spacing: 6) {
                        Icon(icon, dot: 2)
                        Text(L.t(key)).font(Theme.label(14)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(sub == i ? Theme.white : .clear))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.ink, lineWidth: sub == i ? 2 : 0))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.ink.opacity(0.25), lineWidth: 1.5))
    }

    /// The plain way to say goodbye and start again with a new egg.
    @ViewBuilder private var starsCard: some View {
        if game.canSendToStars(nil) {
            Button { askStars = true } label: {
                HStack(spacing: 12) {
                    Icon("moon", dot: 3).frame(width: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("to_stars")).font(Theme.label(15))
                        Text(L.t(game.petCount > 1 ? "to_stars_hint_more" : "to_stars_hint")).font(Theme.body(12)).foregroundStyle(Theme.white.opacity(0.75))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .heavy)).opacity(0.7)
                }
                .foregroundStyle(Theme.white)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(ChunkyStyle(fill: Theme.night, radius: 16))
            .padding(.top, 4)
        }
    }

    private func tab(_ p: Int, _ key: String) -> some View {
        Button {
            Sound.shared.play("tap", volume: 0.6)
            withAnimation(.snappy(duration: 0.2)) { page = p }
        } label: {
            Text(L.t(key)).font(Theme.label(13)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).padding(.vertical, 10)
        }
        .buttonStyle(ChunkyStyle(fill: page == p ? Theme.yellow : Theme.white, radius: 12))
    }

    private var petName: String { game.pet.stage == .egg || game.pet.name.isEmpty ? L.t("st.egg") : game.pet.name }

    // MARK: Journey

    /// A pixel icon for each kind of moment.
    static func icon(_ key: String) -> String {
        switch key {
        case "j.hatched": return "egg_crack"
        case "j.named": return "tag"
        case "j.evolved": return "star"
        case "j.sick": return "thermo"
        case "j.cured": return "pill"
        case "j.visit": return "party"
        case "j.visited": return "house"
        case "j.walk": return "steps"
        case "j.joined": return "friends"
        case "j.youth": return "p_youth"
        case "j.calmed": return "calm"
        case "j.sage": return "hat_sage"
        default: return "sparkle"
        }
    }

    @ViewBuilder private var journeyPage: some View {
        Text(L.t("journey", petName)).font(Theme.label(17))
        let j = game.data.journey ?? []
        if j.isEmpty {
            Text(L.t("journey_empty")).font(Theme.body(14)).foregroundStyle(Theme.muted)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(j.reversed().enumerated()), id: \.element.id) { i, m in
                    HStack(alignment: .top, spacing: 12) {
                        // A thread down the side, one bead per moment.
                        VStack(spacing: 0) {
                            Icon(Self.icon(m.key), dot: 2)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(Theme.paper))
                                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                            if i < j.count - 1 {
                                Rectangle().fill(Theme.ink.opacity(0.2)).frame(width: 2).frame(minHeight: 14)
                            }
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            PixelText(L.t("j.day", m.day), dot: 1.5, color: Theme.muted)
                            Text(game.line(m)).font(Theme.body(14)).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(14)
            .chunky(Theme.white, radius: 16, shadow: 3)
        }
    }

    // MARK: Helpers

    static let deedIcon: [String: String] = ["fed": "onigiri", "snack": "cake", "cleaned": "sponge", "medicine": "pill",
                                             "calmed": "calm", "taught": "teach", "played": "ball", "light": "moon"]

    @ViewBuilder private var helpersPage: some View {
        Text(L.t("helpers_title", petName)).font(Theme.label(17))
        let list = game.helpers
        if list.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Icon("friends", dot: 4)
                Text(L.t(game.data.share == nil ? "helpers_none" : "helpers_soon", petName))
                    .font(Theme.body(14)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .chunky(Theme.white, radius: 16, shadow: 3)
        } else {
            let top = list.first?.deeds.values.reduce(0, +) ?? 1
            ForEach(Array(list.enumerated()), id: \.offset) { i, h in
                let total = h.deeds.values.reduce(0, +)
                let me = h.name == "@me"
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        if me, let a = Avatar.mine { AvatarView(avatar: a, size: 34) }
                        else if let a = Avatar(code: memberAvatar(h.name)) { AvatarView(avatar: a, size: 34) }
                        else {
                            Image(systemName: "person.fill").font(.system(size: 14, weight: .bold))
                                .frame(width: 34, height: 34).background(Circle().fill(Theme.mint))
                                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 2))
                        }
                        Text(me ? L.t("you") : h.name).font(Theme.label(16)).lineLimit(1)
                        if i == 0 && list.count > 1 { Icon("hat_crown", dot: 2) }
                        Spacer()
                        Text(total == 1 ? L.t("helpers_once") : L.t("helpers_times", total)).font(Theme.label(13)).foregroundStyle(Theme.muted)
                    }
                    GeometryReader { g in
                        Capsule().fill(Theme.paper)
                            .overlay(alignment: .leading) {
                                Capsule().fill(me ? Theme.yellow : Theme.mint)
                                    .frame(width: max(10, g.size.width * CGFloat(total) / CGFloat(max(1, top))))
                            }
                            .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
                    }
                    .frame(height: 10)
                    // What they did, most first.
                    let deeds = h.deeds.sorted { $0.value > $1.value }
                    FlowRow(spacing: 6) {
                        ForEach(deeds, id: \.key) { d in
                            HStack(spacing: 5) {
                                Icon(Self.deedIcon[d.key] ?? "sparkle", dot: 1.5)
                                Text("\(L.t("did." + d.key)) ×\(d.value)").font(Theme.body(12))
                            }
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Capsule().fill(Theme.paper))
                        }
                    }
                }
                .padding(12)
                .chunky(Theme.white, radius: 16, shadow: 3)
            }
        }
    }

    private func memberAvatar(_ name: String) -> String? {
        CoParent.shared.members.first { $0.name == name }?.avatar
    }

    // MARK: Past pets

    @ViewBuilder private var petsPage: some View {
        HStack {
            Text(L.t("album_pets")).font(Theme.label(17))
            Spacer()
            if game.bestDays > 0 { Chip(text: L.t("best", lived(game.bestDays)), fill: Theme.yellow, icon: "star") }
        }
        if game.data.album.isEmpty {
            Text(L.t("album_empty")).font(Theme.body(14)).foregroundStyle(Theme.muted)
        } else {
            ForEach(Array(game.data.album.reversed())) { m in
                HStack(spacing: 14) {
                    PetSprite(species: m.species, stage: m.stage, mood: m.cause == .age || m.cause == .away || m.cause == .stars ? .happy : .sleep,
                              hat: m.sage == true ? "hat_sage" : nil, pixel: 3.5, form: m.form)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(m.name).font(Theme.label(17))
                            if m.sage == true { Chip(text: L.t("sage"), fill: Theme.yellow, icon: "star") }
                        }
                        Text("\(L.species(m.species)) · \(L.stage(m.stage)) · \(L.t("gen", m.generation))").font(Theme.body(12))
                        Text(L.t("died_line", lived(m.days), m.generation)).font(Theme.body(12)).foregroundStyle(Theme.muted)
                        Text(L.t("cause." + m.cause.rawValue)).font(Theme.body(12)).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .chunky(m.sage == true ? Color(hex: 0xFFEBC2) : Theme.white, radius: 14, shadow: 3)
            }
        }
    }

    // MARK: Collection

    @ViewBuilder private var collectionPage: some View {
        HStack {
            Text(L.t("collection")).font(Theme.label(17))
            Spacer()
            let total = Species.allCases.reduce(0) { $0 + game.reached($1) }
            Chip(text: "\(total)/\(Species.allCases.count * 5)", fill: Theme.yellow, icon: "star")
        }
        VStack(spacing: 10) {
            ForEach(Species.allCases) { sp in collectionRow(sp) }
        }
    }

    private static let stages: [Stage] = [.baby, .child, .teen, .adult, .senior]

    /// One animal: how far you've raised it, out of five stages, with each stage's picture
    /// (a shadow until you get there).
    private func collectionRow(_ sp: Species) -> some View {
        let n = game.reached(sp)
        let known = n > 0
        let secret = sp == .unicorn && !known
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(known ? L.species(sp) : (secret ? L.t("secret") : "???")).font(Theme.label(14))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text("\(n)/5").font(Theme.label(12)).foregroundStyle(n == 5 ? Theme.ink : Theme.muted)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(Capsule().fill(n == 5 ? Theme.yellow : Theme.paper))
                    .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.25), lineWidth: 1))
            }
            .frame(width: 74, alignment: .leading)
            HStack(spacing: 2) {
                ForEach(Array(Self.stages.enumerated()), id: \.offset) { i, st in
                    stageArt(sp, st, unlocked: i < n, hidden: secret)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 8).padding(.horizontal, 12)
        .chunky(sp == .unicorn && known ? Theme.lavender : (n == 5 ? Color(hex: 0xFFEBC2) : Theme.white), radius: 14, shadow: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(known ? "\(L.species(sp)) \(n)/5" : "???")
    }

    private func stageArt(_ sp: Species, _ st: Stage, unlocked: Bool, hidden: Bool) -> some View {
        let rows = Art.pet(sp, st, .happy)
        let colors: [Character: Color]
        if unlocked {
            colors = Art.colors(sp)
        } else {
            var c: [Character: Color] = [:]
            for row in rows { for ch in row where ch != "." { c[ch] = Theme.ink.opacity(hidden ? 0.06 : 0.14) } }
            colors = c
        }
        return PixelArt(rows: rows, colors: colors, pixel: 2)
            .frame(width: 32, height: 32)
    }
}

/// Chips that wrap onto more lines.
struct FlowRow: SwiftUI.Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > w { y += line + spacing; x = 0; line = 0 }
            x += s.width + spacing; line = max(line, s.height); widest = max(widest, x - spacing)
        }
        return CGSize(width: min(w, widest), height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { y += line + spacing; x = bounds.minX; line = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; line = max(line, s.height)
        }
    }
}

/// "3 days", "5 hours".
@MainActor
func lived(_ days: Double) -> String {
    if days >= 2 { return L.t("days", Int(days)) }
    if days >= 1 { return L.t("day1") }
    return L.t("hours", max(1, Int(days * 24)))
}
