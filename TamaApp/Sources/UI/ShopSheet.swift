import SwiftUI

/// The shop: every item costs coins, bought one at a time. Coins come from games, walks, growing
/// up, friends' visits and a daily bonus, or in packs from the App Store.
struct ShopSheet: View {
    @Bindable var game: Game
    var startTab: Item.Kind? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var tab = Game.shared.requestedShopTab ?? 0          // 0 food, 1 toys, 2 hats, 3 coins
    @State private var store = CoinStore.shared
    @State private var testPack: CoinStore.Pack?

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
                    tabButton(3, "coins")
                }
                switch tab {
                case 0: grid(.food)
                case 1: grid(.toy)
                case 2: grid(.hat)
                default: coins
                }
            }
            .padding(20)
        }
        .foregroundStyle(Theme.ink)
        .presentationDetents([.large])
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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 12)], spacing: 12) {
                ForEach(Item.all.filter { $0.kind == kind }) { cell($0) }
            }
        }
    }

    private func cell(_ item: Item) -> some View {
        let owned = item.kind != .food && game.owns(item.id)
        let wearing = game.pet.hat == item.id
        let afford = game.coins >= item.price
        return Button {
            if item.kind == .hat && owned {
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
                if item.kind == .food {
                    Text(effect(item)).font(Theme.body(10)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.7)
                    if game.count(item.id) > 0 {
                        Text(L.t("owned", game.count(item.id))).font(Theme.label(10)).foregroundStyle(Theme.ink)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10).padding(.horizontal, 4)
        }
        .buttonStyle(ChunkyStyle(fill: wearing ? Theme.yellow : Theme.white))
    }

    /// "+40 food · +8 fun"
    private func effect(_ i: Item) -> String {
        var parts: [String] = []
        if i.hunger > 0 { parts.append("+\(Int(i.hunger)) \(L.t("e_food"))") }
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
                earn("ball", "earn_games")
                earn("foot", "earn_walk")
                earn("star", "earn_grow")
                earn("friends", "earn_friends")
                earn("sparkle", "earn_daily")
            }
            .padding(14)
            .chunky(Theme.white, radius: 14, shadow: 3)
            PlusCard().padding(.top, 6)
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

/// Tama Plus: what it gives, the price, buy and restore.
struct PlusCard: View {
    @State private var plus = Plus.shared
    @State private var testBuy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L.t("plus")).font(Theme.label(22))
                Spacer()
                Icon("hat_crown", dot: 3)
            }
            Text(plus.active ? L.t("plus_have") : L.t("plus_line")).font(Theme.body(14))
            VStack(alignment: .leading, spacing: 8) {
                perk("coin", "plus_1")
                perk("star", "plus_2")
                perk("sparkle", "plus_3")
                perk("heart", "plus_4")
            }
            if !plus.active {
                Button {
                    if plus.product == nil && Distribution.isTestFlight {
                        testBuy = true
                    } else {
                        Task {
                            if await plus.buy() { welcome() }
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
            if let m = plus.message { Text(m).font(Theme.body(13)) }
        }
        .padding(18)
        .foregroundStyle(Theme.ink)
        .chunky(Theme.lavender, radius: 20)
        .sheet(isPresented: $testBuy) {
            TestCheckoutSheet(title: "Tama Plus", subtitle: L.t("plus_kind"), price: plus.price) { bought in
                if bought {
                    plus.testUnlock()
                    welcome()
                }
            }
        }
    }

    private func welcome() {
        Game.shared.addCoins(500)
        Sound.shared.play("evolve")
        Haptics.notify(.success)
    }

    private func perk(_ icon: String, _ key: String) -> some View {
        HStack(spacing: 10) {
            Icon(icon, dot: 2.5).frame(width: 26)
            Text(L.t(key)).font(Theme.body(14))
        }
    }
}
