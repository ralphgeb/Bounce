import SwiftUI

/// Past pets, and which animals you've met (the unicorn stays a secret until it hatches).
struct AlbumSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(title: L.t("album")) { dismiss() }
                if let j = game.data.journey, !j.isEmpty {
                    Text(L.t("journey", game.pet.name)).font(Theme.label(17))
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(Array(j.reversed())) { m in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                PixelText(L.t("j.day", m.day), dot: 1.5)
                                    .frame(width: 70, alignment: .leading)
                                Text(game.line(m)).font(Theme.body(14))
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(14)
                    .chunky(Theme.white, radius: 14, shadow: 3)
                }
                HStack {
                    Text(L.t("collection")).font(Theme.label(17))
                    Spacer()
                    let total = Species.allCases.reduce(0) { $0 + game.reached($1) }
                    Chip(text: "\(total)/\(Species.allCases.count * 5)", fill: Theme.yellow, icon: "star")
                }
                Text(L.t("collection_line")).font(Theme.body(12)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 10) {
                    ForEach(Species.allCases) { sp in collectionRow(sp) }
                }
                HStack {
                    Text(L.t("album")).font(Theme.label(17))
                    Spacer()
                    if game.bestDays > 0 { Chip(text: L.t("best", lived(game.bestDays)), fill: Theme.yellow, icon: "star") }
                }
                if game.data.album.isEmpty {
                    Text(L.t("album_empty")).font(Theme.body(14)).foregroundStyle(Theme.muted)
                } else {
                    ForEach(Array(game.data.album.reversed())) { m in
                        HStack(spacing: 14) {
                            PetSprite(species: m.species, stage: m.stage, mood: m.cause == .age || m.cause == .away ? .happy : .sleep, pixel: 3.5, form: m.form)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(m.name).font(Theme.label(17))
                                Text("\(L.species(m.species)) · \(L.stage(m.stage)) · \(L.t("gen", m.generation))").font(Theme.body(12))
                                Text(L.t("died_line", lived(m.days), m.generation)).font(Theme.body(12)).foregroundStyle(Theme.muted)
                                Text(L.t("cause." + m.cause.rawValue)).font(Theme.body(12)).foregroundStyle(Theme.muted)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .chunky(Theme.white, radius: 14, shadow: 3)
                    }
                }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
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

/// "3 days", "5 hours".
@MainActor
func lived(_ days: Double) -> String {
    if days >= 2 { return L.t("days", Int(days)) }
    if days >= 1 { return L.t("day1") }
    return L.t("hours", max(1, Int(days * 24)))
}
