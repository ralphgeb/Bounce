import GameKit
import SwiftUI

/// Game Center: rankings for the longest-lived pet, each arcade game's best score, and how many
/// Wise Elders you've raised. Signs in quietly at launch (Game Center's own banner, no sign-in of
/// ours); if you're not signed in, nothing is sent and Settings › Rankings opens Game Center.
@MainActor
final class GameCenter {
    static let shared = GameCenter()

    static let oldest = "kibi.oldest"          // days, one decimal (reported ×10)
    static let sages = "kibi.sages"            // Wise Elders raised
    static func game(_ id: String) -> String { "kibi.game." + id }

    private(set) var ready = false
    private var started = false

    func start() {
        // Screenshot runs never sign in.
        guard UserDefaults.standard.string(forKey: "demo") == nil, Prefs.shared.onboarded, !started else { return }
        started = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, _ in
            MainActor.assumeIsolated {
                if let vc { Self.top()?.present(vc, animated: true) }
                self?.ready = GKLocalPlayer.local.isAuthenticated
                if self?.ready == true { self?.catchUp() }
            }
        }
    }

    /// Bests from before Game Center was on (or from while signed out).
    private func catchUp() {
        let g = Game.shared
        if g.bestDays > 0 { submit(Int(g.bestDays * 10), Self.oldest) }
        for (id, best) in g.data.arcade ?? [:] where best > 0 { submit(best, Self.game(id)) }
        let wise = g.data.album.filter { $0.sage == true }.count
        if wise > 0 { submit(wise, Self.sages) }
    }

    func reportLife(days: Double) { submit(Int(days * 10), Self.oldest) }
    func reportGame(_ id: String, score: Int) { submit(score, Self.game(id)) }
    func reportSage() {
        let wise = Game.shared.data.album.filter { $0.sage == true }.count + 1
        submit(wise, Self.sages)
    }

    private func submit(_ score: Int, _ board: String) {
        guard ready, score > 0 else { return }
        Task { try? await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board]) }
    }

    /// Settings › Rankings: Game Center's leaderboards (or its sign-in, if you're not signed in).
    func show() {
        Stats.shared.tap("game_center")
        if !GKLocalPlayer.local.isAuthenticated {
            if let url = URL(string: "gamecenter:") { UIApplication.shared.open(url) }
            return
        }
        let vc = GKGameCenterViewController(state: .leaderboards)
        vc.gameCenterDelegate = Closer.shared
        Self.top()?.present(vc, animated: true)
    }

    private final class Closer: NSObject, GKGameCenterControllerDelegate {
        static let shared = Closer()
        func gameCenterViewControllerDidFinish(_ vc: GKGameCenterViewController) { vc.dismiss(animated: true) }
    }

    private static func top() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var vc = scene?.keyWindow?.rootViewController
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }
}
