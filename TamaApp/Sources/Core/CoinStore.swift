import LocalAuthentication
import StoreKit
import SwiftUI

/// Coin packs: consumable purchases through the App Store (StoreKit 2), bought as often as you like.
/// Until the packs are live in App Store Connect, TestFlight and development builds use a test
/// checkout that follows Apple's sheet (Face ID, nothing charged), as in Jeroboam.
@MainActor
@Observable
final class CoinStore {
    static let shared = CoinStore()

    struct Pack: Identifiable, Equatable {
        let id: String          // App Store product id
        let coins: Int
        let fallbackPrice: String
        let icon: String
        let nameKey: String
    }

    static let packs: [Pack] = [
        Pack(id: "com.ralphgeb.bounce.coins.100", coins: 100, fallbackPrice: "£0.99", icon: "coin", nameKey: "pack_small"),
        Pack(id: "com.ralphgeb.bounce.coins.550", coins: 550, fallbackPrice: "£3.99", icon: "coin", nameKey: "pack_medium"),
        Pack(id: "com.ralphgeb.bounce.coins.1200", coins: 1200, fallbackPrice: "£7.99", icon: "coin", nameKey: "pack_large"),
    ]

    private(set) var products: [String: Product] = [:]
    private(set) var busy = false
    var message: String?
    @ObservationIgnored private var updates: Task<Void, Never>?
    private let creditedKey = "coins.credited"

    private init() {
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                if case .verified(let t) = result { await self?.credit(t) }
            }
        }
        Task { await load() }
    }

    func load() async {
        guard products.isEmpty else { return }
        let ps = (try? await Product.products(for: Self.packs.map(\.id))) ?? []
        for p in ps { products[p.id] = p }
    }

    func price(_ pack: Pack) -> String { products[pack.id]?.displayPrice ?? pack.fallbackPrice }

    /// The test checkout stands in only when the App Store has no product to sell (and never in App Store copies).
    func needsTestCheckout(_ pack: Pack) -> Bool { products[pack.id] == nil && Distribution.isTestFlight }

    /// Apple's payment sheet. True once the coins are in.
    func buy(_ pack: Pack) async -> Bool {
        message = nil
        await load()
        guard let product = products[pack.id] else {
            message = L.t("store_down")
            return false
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let v):
                if case .verified(let t) = v {
                    await credit(t)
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

    /// Adds a pack's coins once per transaction, then tells the App Store it's delivered.
    private func credit(_ t: StoreKit.Transaction) async {
        var done = UserDefaults.standard.stringArray(forKey: creditedKey) ?? []
        let id = String(t.id)
        if !done.contains(id), let pack = Self.packs.first(where: { $0.id == t.productID }), t.revocationDate == nil {
            Game.shared.addCoins(pack.coins)
            Stats.shared.tap("paid:coins_\(pack.coins)")
            done.append(id)
            UserDefaults.standard.set(Array(done.suffix(200)), forKey: creditedKey)
            Sound.shared.play("coin")
        }
        await t.finish()
    }

    /// The test checkout's purchase.
    func testCredit(_ pack: Pack) {
        Game.shared.addCoins(pack.coins)
        Sound.shared.play("coin")
    }

    // MARK: Confirming it's you (test checkout)

    static func confirmOwner(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }

    static var biometry: (String, String) {
        let c = LAContext()
        var e: NSError?
        guard c.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &e) else { return ("lock.fill", "Confirming") }
        switch c.biometryType {
        case .faceID: return ("faceid", "Face ID")
        case .touchID: return ("touchid", "Touch ID")
        default: return ("lock.fill", "Confirming")
        }
    }
}

/// Apple's purchase sheet, step by step (App Store, the item, Buy, Face ID, Done). It says Test
/// where Apple's says Sandbox; nothing is charged. TestFlight and development builds only.
struct TestCheckoutSheet: View {
    let title: String
    let subtitle: String
    let price: String
    var onFinish: (Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var stage = Stage.ready
    @State private var finished = false
    @State private var allSet = false
    enum Stage { case ready, authenticating, purchasing, done }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("App Store").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button("Cancel") { finish(false) }.font(.system(size: 17)).disabled(stage != .ready)
            }
            .padding(.horizontal, 20).frame(height: 56)
            Divider()
            HStack(alignment: .top, spacing: 14) {
                Image("IconPreview").resizable().interpolation(.none).frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14.5, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 17, weight: .semibold))
                    Text("Kibi").font(.system(size: 15)).foregroundStyle(.secondary)
                    Text(subtitle).font(.system(size: 15)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20).padding(.vertical, 16)
            Divider().padding(.leading, 20)
            HStack {
                Text("Price").foregroundStyle(.secondary)
                Spacer()
                Text(price).fontWeight(.semibold)
            }
            .font(.system(size: 15))
            .padding(.horizontal, 20).padding(.vertical, 14)
            Divider().padding(.leading, 20)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) { Text("Account:").foregroundStyle(.secondary); Text("Test account") }.font(.system(size: 15))
                Text("[Environment: Test]").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.vertical, 14)
            Spacer(minLength: 8)
            button.padding(.horizontal, 20).padding(.bottom, 12)
        }
        .foregroundStyle(Color.primary)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .presentationDetents([.height(420)])
        .presentationCornerRadius(38)
        .interactiveDismissDisabled(stage != .ready)
        .animation(.smooth(duration: 0.25), value: stage)
        .alert("You\u{2019}re all set.", isPresented: $allSet) {
            Button("OK") { finish(true) }
        } message: { Text("Your purchase was successful.\n[Environment: Test]") }
        .onDisappear { if !finished { finished = true; onFinish(false) } }
    }

    @ViewBuilder private var button: some View {
        let bio = CoinStore.biometry
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(stage == .done ? Color(uiColor: .secondarySystemFill) : Color.blue)
            switch stage {
            case .ready:
                Text("Buy").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            case .authenticating:
                HStack(spacing: 8) {
                    Image(systemName: bio.0).font(.system(size: 18))
                    Text(bio.1).font(.system(size: 17, weight: .semibold))
                }
                .foregroundStyle(.white)
            case .purchasing:
                ProgressView().tint(.white)
            case .done:
                HStack(spacing: 6) {
                    Image(systemName: "checkmark").font(.system(size: 15, weight: .bold))
                    Text("Done").font(.system(size: 17, weight: .semibold))
                }
                .foregroundStyle(Color.blue)
            }
        }
        .frame(height: 50)
        .contentShape(Rectangle())
        .onTapGesture { if stage == .ready { buy() } }
    }

    private func buy() {
        stage = .authenticating
        Task {
            guard await CoinStore.confirmOwner(reason: "Buy \(title) for \(price)") else { stage = .ready; return }
            stage = .purchasing
            try? await Task.sleep(for: .milliseconds(1100))
            stage = .done
            try? await Task.sleep(for: .milliseconds(600))
            allSet = true
        }
    }

    private func finish(_ bought: Bool) {
        guard !finished else { return }
        finished = true
        onFinish(bought)
        dismiss()
    }
}
