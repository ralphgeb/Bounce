import SwiftUI

/// The shop: treats, toys and hats for coins, and Tama Plus.
struct ShopSheet: View {
    @Bindable var game: Game
    @Environment(\.dismiss) private var dismiss
    @State private var plus = Plus.shared

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(title: L.t("shop_title")) { dismiss() }
                HStack(spacing: 8) {
                    Icon("coin", dot: 3)
                    PixelText("\(game.coins)", dot: 3)
                    Spacer()
                }
                section(.food, L.t("food"))
                section(.toy, L.t("toys"))
                section(.hat, L.t("hats"))
                PlusCard()
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
    }

    private func section(_ kind: Item.Kind, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(Theme.label(17))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
                ForEach(Item.all.filter { $0.kind == kind }) { item in
                    cell(item)
                }
            }
        }
    }

    private func cell(_ item: Item) -> some View {
        let owned = item.kind != .food && game.owns(item.id)
        let wearing = game.pet.hat == item.id
        return Button {
            if item.kind == .hat && owned {
                game.wear(wearing ? nil : item.id)
            } else if !owned {
                game.buy(item)
            }
        } label: {
            VStack(spacing: 6) {
                Icon(item.icon, dot: 4).frame(height: 38)
                Text(L.t("item." + item.id)).font(Theme.label(12)).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if item.kind == .hat && owned {
                        Text(wearing ? L.t("take_off") : L.t("wear"))
                    } else if owned {
                        Text(L.t("owned", 1)).opacity(0.6)
                    } else if item.plusOnly {
                        Text(L.t("plus_only"))
                    } else {
                        HStack(spacing: 3) {
                            Icon("coin", dot: 1.5)
                            Text("\(item.price)")
                        }
                    }
                }
                .font(Theme.label(12))
                if item.kind == .food && game.count(item.id) > 0 {
                    Text(L.t("owned", game.count(item.id))).font(Theme.label(10)).foregroundStyle(Theme.muted)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        }
        .buttonStyle(ChunkyStyle(fill: wearing ? Theme.yellow : (item.plusOnly && !owned ? Theme.lilac.opacity(0.35) : Theme.white)))
        .disabled(item.plusOnly && !owned)
    }
}

/// Tama Plus: what it gives, the price, buy and restore.
struct PlusCard: View {
    @State private var plus = Plus.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L.t("plus")).font(Theme.label(22))
                Spacer()
                Icon("hat_crown", dot: 3)
            }
            if plus.active {
                Text(L.t("plus_have")).font(Theme.label(15))
            } else {
                Text(L.t("plus_line")).font(Theme.body(14))
            }
            VStack(alignment: .leading, spacing: 8) {
                perk("hat_party", "plus_1")
                perk("coin", "plus_2")
                perk("sparkle", "plus_3")
                perk("heart", "plus_4")
            }
            if !plus.active {
                Button {
                    Task {
                        if await plus.buy() {
                            Sound.shared.play("evolve")
                            Haptics.notify(.success)
                        }
                    }
                } label: {
                    Text(L.t("plus_buy", plus.price)).font(Theme.label(17)).frame(maxWidth: .infinity).padding(.vertical, 15)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.yellow))
                .disabled(plus.busy)
                HStack {
                    Button(L.t("restore")) { Task { await plus.restore() } }
                    Spacer()
                    Link(L.t("terms"), destination: Plus.termsURL)
                }
                .font(Theme.label(13))
                .foregroundStyle(Theme.ink.opacity(0.75))
            }
            if let m = plus.message {
                Text(m).font(Theme.body(13))
            }
        }
        .padding(18)
        .foregroundStyle(Theme.ink)
        .chunky(Theme.lilac.opacity(0.35), radius: 20)
    }

    private func perk(_ icon: String, _ key: String) -> some View {
        HStack(spacing: 10) {
            Icon(icon, dot: 2.5).frame(width: 26)
            Text(L.t(key)).font(Theme.body(14))
        }
    }
}
