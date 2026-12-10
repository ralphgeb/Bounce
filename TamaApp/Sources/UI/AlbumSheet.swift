import SwiftUI

/// Past pets, and which animals you've met (the unicorn stays a secret until it hatches).
struct AlbumSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss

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
                Text(L.t("collection")).font(Theme.label(17))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(Species.allCases) { sp in
                        let seen = game.data.seen.contains(sp.rawValue)
                        VStack(spacing: 6) {
                            if seen {
                                PetSprite(species: sp, stage: .adult, mood: .happy, pixel: 4)
                            } else {
                                Text("?").font(Theme.label(40)).frame(width: 64, height: 64)
                            }
                            Text(seen ? L.species(sp) : (sp == .unicorn ? L.t("secret") : "???")).font(Theme.label(12))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .chunky(seen ? (sp == .unicorn ? Theme.lavender : Theme.white) : Theme.paper, radius: 14, shadow: 3)
                    }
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
                            PetSprite(species: m.species, stage: m.stage, mood: m.cause == .age ? .happy : .sleep, pixel: 3.5, form: m.form)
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
}

/// "3 days", "5 hours".
@MainActor
func lived(_ days: Double) -> String {
    if days >= 2 { return L.t("days", Int(days)) }
    if days >= 1 { return L.t("day1") }
    return L.t("hours", max(1, Int(days * 24)))
}
