import SwiftUI

/// The shop: every item costs coins, bought one at a time. Coins come from games, walks, growing
/// up, friends' visits and a daily bonus, or in packs from the App Store.
struct ShopSheet: View {
    @Bindable var game: Game
    var startTab: Item.Kind? = nil
    @Environment(\.dismiss) private var dismissSheet
    @Environment(\.paneClose) private var paneClose
    /// Closes the sheet, or the right-hand pane on a wide screen.
    private func dismiss() { if let paneClose { paneClose() } else { dismissSheet() } }
    @State private var tab = Game.shared.requestedShopTab ?? 0          // 0 food, 1 toys, 2 hats, 3 coins, 4 powers
    @State private var store = CoinStore.shared
    @State private var testPack: CoinStore.Pack?
    @State private var youth = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: L.t("shop_title")) { dismiss() }
                HStack(spacing: 8) {
                    Icon("coin", dot: 3)
                    PixelText("\(game.coins)", dot: 3)
                    Spacer()
                    Button { tab = 3 } label: {
                        Text(L.t("get_coins")).font(Theme.label(13)).padding(.horizontal, 12).padding(.vertical, 8)
                    }
                    .buttonStyle(ChunkyStyle(fill: Theme.yellow, radius: 10))
                }
                HStack(spacing: 8) {
                    tabButton(0, "food")
                    tabButton(1, "toys")
                    tabButton(2, "hats")
                    tabButton(4, "powers")
                    tabButton(3, "coins")
                }
                switch tab {
                case 0: grid(.food)
                case 1: grid(.toy)
                case 2: grid(.hat)
                case 4: grid(.power)
                default: coins
                }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
        .alert(L.t("youth_title"), isPresented: $youth) {
            if game.pet.canDrinkYouth {
                Button(L.t("youth_yes", Item.find("p_youth")?.price ?? 0)) {
                    game.drinkYouth()
                    if game.overlay != nil { dismiss() }
                }
            }
            Button(L.t("cancel"), role: .cancel) {}
        } message: {
            Text(L.t(game.pet.canDrinkYouth ? "youth_body" : "youth_no"))
        }
        .sheet(item: $testPack) { pack in
            TestCheckoutSheet(title: L.t(pack.nameKey), subtitle: L.t("pack_line", pack.coins), price: store.price(pack)) { bought in
                if bought { store.testCredit(pack) }
            }
        }
    }

    private func tabButton(_ i: Int, _ key: String) -> some View {
        Button {
            Sound.shared.play("tap", volume: 0.6)
            tab = i
        } label: {
            Text(L.t(key)).font(Theme.label(13)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity).padding(.vertical, 9)
        }
        .buttonStyle(ChunkyStyle(fill: tab == i ? Theme.yellow : Theme.white, radius: 10))
    }

    private func grid(_ kind: Item.Kind) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("shop_line_" + kind.rawValue)).font(Theme.body(13)).foregroundStyle(Theme.muted)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 12)], spacing: 12) {
                ForEach(Item.all.filter { $0.kind == kind }) { cell($0) }
            }
        }
    }

    private func cell(_ item: Item) -> some View {
        let owned = item.kind != .food && item.id != "p_mend" && game.owns(item.id)
        let wearing = game.pet.hat == item.id
        let afford = game.coins >= item.price
        return Button {
            if item.id == "p_youth" {
                youth = true
            } else if item.id == "p_mend" {
                game.mendMistake()
            } else if item.kind == .hat && owned {
                game.wear(wearing ? nil : item.id)
            } else if !owned {
                game.buy(item)
            }
        } label: {
            VStack(spacing: 5) {
                Icon(item.icon, dot: 4).frame(height: 40)
                Text(L.t("item." + item.id)).font(Theme.label(12)).lineLimit(1).minimumScaleFactor(0.7)
                Group {
                    if item.kind == .hat && owned {
                        Text(wearing ? L.t("take_off") : L.t("wear"))
                    } else if owned && item.kind == .power {
                        // A charm that's working: a bold tick on a teal card.
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .black))
                            Text(L.t("power_on"))
                        }
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Theme.white))
                        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 1.5))
                    } else if owned {
                        Text(L.t("have_it")).opacity(0.6)
                    } else {
                        HStack(spacing: 3) {
                            Icon("coin", dot: 1.5)
                            Text("\(item.price)")
                        }
                        .opacity(afford ? 1 : 0.45)
                    }
                }
                .font(Theme.label(12))
                if item.kind == .power {
                    Text(L.t("power." + item.id)).font(Theme.body(10)).foregroundStyle(owned ? Theme.ink.opacity(0.75) : Theme.muted).lineLimit(2).minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                }
                if item.kind == .food {
                    Text(effect(item)).font(Theme.body(10)).foregroundStyle(Theme.muted).lineLimit(2).minimumScaleFactor(0.85)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    if game.count(item.id) > 0 {
                        Text(L.t("owned", game.count(item.id))).font(Theme.label(10)).foregroundStyle(Theme.ink)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10).padding(.horizontal, 4)
        }
        .buttonStyle(ChunkyStyle(fill: wearing ? Theme.yellow : (owned && item.kind == .power ? Theme.mint : Theme.white)))
    }

    /// "+40 food · +8 fun"
    private func effect(_ i: Item) -> String {
        var parts: [String] = []
        if i.boxes > 0 { parts.append("+\(i.boxes) \(L.t("e_energy"))") }
        if i.hunger > 0 && i.boxes == 0 { parts.append("+\(Int(i.hunger)) \(L.t("e_food"))") }
        if i.happy > 0 { parts.append("+\(Int(i.happy)) \(L.t("e_fun"))") }
        if i.health > 0 { parts.append("+\(Int(i.health)) \(L.t("e_health"))") }
        return parts.prefix(2).joined(separator: " · ")
    }

    private var coins: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.t("coins_line")).font(Theme.body(13)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(CoinStore.packs) { pack in
                Button {
                    if store.needsTestCheckout(pack) {
                        testPack = pack
                    } else {
                        Task {
                            if await store.buy(pack) { Haptics.notify(.success) }
                        }
                    }
                } label: {
                    HStack(spacing: 14) {
                        coinPile(pack)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(L.t(pack.nameKey)).font(Theme.label(16))
                            Text(L.t("pack_line", pack.coins)).font(Theme.body(13)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Text(store.price(pack)).font(Theme.label(16))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .chunky(Theme.yellow, radius: 10, shadow: 2)
                    }
                    .padding(14)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 16))
                .disabled(store.busy)
            }
            if let m = store.message { Text(m).font(Theme.body(13)) }
            Text(L.t("earn_title")).font(Theme.label(16)).padding(.top, 6)
            VStack(alignment: .leading, spacing: 8) {
                earn("bolt", "earn_energy")
                earn("ball", "earn_games")
                earn("steps", "earn_walk")
                earn("star", "earn_grow")
                earn("friends", "earn_friends")
                earn("sparkle", "earn_daily")
                earn("bolt", "earn_charge")
            }
            .padding(14)
            .chunky(Theme.white, radius: 14, shadow: 3)
        }
    }

    private func coinPile(_ pack: CoinStore.Pack) -> some View {
        let n = pack.coins >= 1000 ? 5 : pack.coins >= 500 ? 3 : 1
        return ZStack {
            ForEach(0..<n, id: \.self) { i in
                Icon("coin", dot: 3).offset(x: CGFloat(i % 3) * 8 - 8, y: CGFloat(-i / 3) * 10 + (i % 2 == 0 ? 0 : -6))
            }
        }
        .frame(width: 52, height: 44)
    }

    private func earn(_ icon: String, _ key: String) -> some View {
        HStack(spacing: 10) {
            Icon(icon, dot: 2.5).frame(width: 28)
            Text(L.t(key)).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
        }
    }
}
