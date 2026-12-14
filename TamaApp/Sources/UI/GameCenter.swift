import GameKit
import SwiftUI

/// Game Center: rankings for the longest-lived pet, each arcade game's best score, and how many
/// Wise Elders you've raised. Signs in quietly at launch (Game Center's own banner, no sign-in of
/// ours); if you're not signed in, nothing is sent and Settings › Rankings opens Game Center.
@MainActor
@Observable
final class GameCenter {
    static let shared = GameCenter()

    static let oldest = "kibi.oldest"          // days, one decimal (reported ×10)
    static let sages = "kibi.sages"            // Wise Elders raised
    static func game(_ id: String) -> String { "kibi.game." + id }

    private(set) var ready = false
    @ObservationIgnored private var started = false
    /// What happened last (Settings › Test shows it): signed in or why not, and the last scores sent.
    private(set) var status = "not started"
    private(set) var lastSent = ""
    private(set) var ranks: [String] = []

    func start() {
        // Screenshot runs never sign in.
        guard UserDefaults.standard.string(forKey: "demo") == nil, Prefs.shared.onboarded, !started else { return }
        started = true
        status = "signing in…"
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let vc { Self.top()?.present(vc, animated: true) }
                self.ready = GKLocalPlayer.local.isAuthenticated
                if self.ready {
                    self.status = "signed in as \(GKLocalPlayer.local.displayName)"
                    self.catchUp()
                } else if let error {
                    self.status = "not signed in: \(error.localizedDescription)"
                } else if vc != nil {
                    self.status = "waiting for Game Center sign-in"
                } else {
                    self.status = "not signed in"
                }
            }
        }
    }

    /// Each time the app comes back: send the bests again (Game Center keeps only the best one).
    func opened() {
        if ready { catchUp() } else { start() }
    }

    /// Bests from before Game Center was on (or from while signed out).
    func catchUp() {
        let g = Game.shared
        // The oldest of your pets, those still with you included.
        let living = g.pages.filter { $0.pet.stage != .egg }.map { $0.pet.ageDays(g.simNow) }
        let oldest = max(g.bestDays, living.max() ?? 0)
        if oldest > 0 { submit(Int(oldest * 10), Self.oldest) }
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
        Task {
            do {
                try await GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board])
                lastSent = "\(board) \(score): sent"
            } catch {
                lastSent = "\(board) \(score): \(error.localizedDescription)"
            }
        }
    }

    /// Your place on each leaderboard you're on (Settings › Test).
    func loadRanks() async {
        guard ready else { ranks = ["not signed in"]; return }
        do {
            let boards = try await GKLeaderboard.loadLeaderboards(IDs: nil)
            var out: [String] = []
            for b in boards.sorted(by: { ($0.baseLeaderboardID) < ($1.baseLeaderboardID) }) {
                let (me, _, total) = try await b.loadEntries(for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 1))
                out.append("\(b.title ?? b.baseLeaderboardID): " + (me.map { "#\($0.rank) of \(total), \($0.formattedScore)" } ?? "no score yet"))
            }
            ranks = out.isEmpty ? ["no leaderboards found"] : out
        } catch {
            ranks = ["couldn't load: \(error.localizedDescription)"]
        }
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
