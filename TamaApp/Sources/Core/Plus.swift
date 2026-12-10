import StoreKit
import SwiftUI

/// Tama Plus: a monthly subscription through the App Store (StoreKit 2). Without it each arcade game
/// can be played once a day; with it, as often as you like (each game still costs its fee and an
/// energy box). Everything else in the game is the same for everyone. Until the subscription is
/// live in App Store Connect, TestFlight and development builds use the test checkout, which
/// grants a 30-day test month.
@MainActor
@Observable
final class Plus {
    static let shared = Plus()
    static let productID = "com.ralphgeb.bounce.plus.monthly"
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyURL = URL(string: "https://github.com/ralphgeb/Bounce/blob/main/docs/PRIVACY.md")!

    private let defaults = UserDefaults.standard

    private(set) var product: Product?
    private(set) var subscribed = false
    /// The test checkout's month (TestFlight only).
    private(set) var testUntil: Date? {
        didSet { defaults.set(testUntil, forKey: "plus.testUntil") }
    }
    private(set) var busy = false
    var message: String?
    /// Screenshots of the Plus offer.
    @ObservationIgnored var demoOff = false

    @ObservationIgnored private var updates: Task<Void, Never>?

    var active: Bool {
        if demoOff { return false }
        return subscribed || (testUntil.map { $0 > Date() } ?? false)
    }

    var price: String {
        if let product { return product.displayPrice }
        switch Locale.current.currency?.identifier {
        case "GBP": return "£0.99"
        case "JPY": return "¥150"
        case "EUR": return "€0.99"
        default: return "$0.99"
        }
    }

    var needsTestCheckout: Bool { product == nil && Distribution.isTestFlight }

    private init() {
        testUntil = defaults.object(forKey: "plus.testUntil") as? Date
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                if case .verified(let t) = result, t.productID == Self.productID { await t.finish() }
                await self?.refresh()
            }
        }
        Task { await refresh() }
    }

    func refresh() async {
        if product == nil { product = try? await Product.products(for: [Self.productID]).first }
        var has = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.productID, t.revocationDate == nil,
               (t.expirationDate ?? .distantFuture) > Date() {
                has = true
            }
        }
        subscribed = has
    }

    /// Apple's subscription sheet. True once subscribed.
    func buy() async -> Bool {
        message = nil
        if product == nil { await refresh() }
        guard let product else {
            message = L.t("store_down")
            return false
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let v):
                if case .verified(let t) = v {
                    await t.finish()
                    await refresh()
                    return true
                }
            case .pending:
                message = L.t("store_pending")
            default:
                break
            }
        } catch {
            message = error.localizedDescription
        }
        return false
    }

    func restore() async {
        message = nil
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        if !subscribed { message = L.t("plus_none") }
    }

    /// The test checkout's month.
    func testSubscribe() { testUntil = Date().addingTimeInterval(30 * 86400) }

    /// TestFlight: end the test month (an App Store sandbox subscription is ended in Settings).
    func testCancel() { testUntil = nil }
}

/// The Tama Plus offer: what it does, the price per month, and the subscription's small print.
struct PlusCard: View {
    @State private var plus = Plus.shared
    @State private var testing = false
    @State private var manage = false
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Icon("hat_crown", dot: 3)
                    .frame(width: 52, height: 52)
                    .chunky(Theme.yellow, radius: 14, shadow: 3)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tama Plus").font(Theme.label(20))
                    Text(L.t(plus.active ? "plus_on" : "plus_line")).font(Theme.body(13)).foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !compact {
                VStack(alignment: .leading, spacing: 8) {
                    perk("ball", "plus_p1")
                    perk("bolt", "plus_p2")
                    perk("heart", "plus_p3")
                }
            }
            if plus.active {
                Button { manage = true } label: {
                    Text(L.t("plus_manage")).font(Theme.label(15)).frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.white, radius: 12))
            } else {
                Button {
                    if plus.needsTestCheckout { testing = true } else {
                        Task { if await plus.buy() { Haptics.notify(.success); Sound.shared.play("win") } }
                    }
                } label: {
                    VStack(spacing: 2) {
                        Text(L.t("plus_buy", plus.price)).font(Theme.label(17))
                        Text(L.t("plus_renew")).font(Theme.body(11)).opacity(0.75)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 11)
                }
                .buttonStyle(ChunkyStyle(fill: Theme.yellow, radius: 12))
                .disabled(plus.busy)
            }
            if let m = plus.message { Text(m).font(Theme.body(12)) }
            Text(L.t("plus_small", plus.price)).font(Theme.body(10)).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 14) {
                Button(L.t("plus_restore")) { Task { await plus.restore() } }
                Link(L.t("terms"), destination: Plus.termsURL)
                Link(L.t("privacy"), destination: Plus.privacyURL)
            }
            .font(Theme.label(11))
            .tint(Theme.ink)
        }
        .padding(16)
        .chunky(Theme.white, radius: 18)
        .manageSubscriptionsSheet(isPresented: $manage)
        .sheet(isPresented: $testing) {
            TestCheckoutSheet(title: "Tama Plus", subtitle: L.t("plus_month"), price: plus.price) { ok in
                if ok { plus.testSubscribe(); Sound.shared.play("win") }
            }
        }
    }

    private func perk(_ icon: String, _ key: String) -> some View {
        HStack(spacing: 10) {
            Icon(icon, dot: 2.2).frame(width: 26)
            Text(L.t(key)).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
        }
    }
}
