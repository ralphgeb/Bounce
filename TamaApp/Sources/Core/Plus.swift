import StoreKit
import SwiftUI

/// Tama Plus: one payment through the App Store (StoreKit 2), never a subscription. It unlocks
/// every toy and hat in the shop, doubles the coins from games and walks, and makes the secret
/// unicorn four times as likely. The whole game is playable without it. In TestFlight the
/// purchase happens in Apple's sandbox, so nothing is charged.
@MainActor
@Observable
final class Plus {
    static let shared = Plus()
    /// The App Store product (it was created for Bricks' unlock, and renamed for Tama).
    static let productID = "com.ralphgeb.bounce.unlock"
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    private let defaults = UserDefaults.standard

    private(set) var product: Product?
    private(set) var owned: Bool { didSet { defaults.set(owned, forKey: "plus.owned") } }
    /// TestFlight › act as a new customer: as if not bought, until bought or restored again.
    private(set) var reset: Bool { didSet { defaults.set(reset, forKey: "plus.reset") } }
    private(set) var busy = false
    var message: String?

    @ObservationIgnored private var updates: Task<Void, Never>?

    var active: Bool { owned && !reset }

    var price: String {
        if let product { return product.displayPrice }
        if Locale.current.currency?.identifier == "GBP" { return "£1.99" }
        if Locale.current.currency?.identifier == "JPY" { return "¥300" }
        return "$1.99"
    }

    private init() {
        owned = defaults.bool(forKey: "plus.owned")
        reset = defaults.bool(forKey: "plus.reset")
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refresh()
            }
        }
        Task { await refresh() }
    }

    func refresh() async {
        if product == nil { product = try? await Product.products(for: [Self.productID]).first }
        var has = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == Self.productID, t.revocationDate == nil { has = true }
        }
        owned = has
    }

    /// Apple's payment sheet. True once bought.
    func buy() async -> Bool {
        message = nil
        if product == nil { await refresh() }
        guard let product else {
            message = Prefs.shared.isJapanese ? "App Storeにつながりません。しばらくしてからもういちど。" : "The App Store isn't answering right now. Please try again in a moment."
            return false
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let t) = verification {
                    await t.finish()
                    owned = true
                    reset = false
                    return true
                }
            case .pending:
                message = Prefs.shared.isJapanese ? "しょうにんまちです。" : "Your purchase is waiting for approval."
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
        if owned {
            reset = false
        } else {
            message = Prefs.shared.isJapanese ? "これまでの購入はみつかりませんでした。" : "No earlier purchase was found for this Apple account."
        }
    }

    /// The test checkout's purchase (TestFlight and development builds, while the App Store has no product).
    func testUnlock() {
        owned = true
        reset = false
    }

    /// TestFlight: act as a new customer on this iPhone (the sandbox purchase stays).
    func resetPurchase() {
        reset = true
        message = nil
    }
}
