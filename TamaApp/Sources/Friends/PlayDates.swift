import Foundation

/// Play dates reach both phones. Your pet's card (the QR code) carries a mailbox code: a random
/// word this app made, nothing about you. When a friend scans it, their Kibi shows the play date
/// and leaves their pet's card in your mailbox on the small Kibi server (the same one as the
/// usage numbers); your Kibi picks it up while it's open, and your pets meet on your phone too.
/// Cards are deleted when they're picked up, or after two weeks.
@MainActor
final class PlayDates {
    static let shared = PlayDates()

    private let d = UserDefaults.standard
    private var poll: Task<Void, Never>?

    /// This phone's mailbox code (10 letters and digits), made once.
    var box: String {
        if let b = d.string(forKey: "playdate.box"), b.count >= 8 { return b }
        let chars = Array("abcdefghijkmnpqrstuvwxyz23456789")
        let b = String((0..<10).map { _ in chars.randomElement()! })
        d.set(b, forKey: "playdate.box")
        return b
    }

    /// A new mailbox (after "Delete all my data").
    func reset() { d.removeObject(forKey: "playdate.box") }

    static var available: Bool { Stats.base != nil }

    /// Leaves our pet's card in a friend's mailbox, after scanning their code.
    func send(to friendBox: String, pet: Pet) {
        guard let base = Stats.base, friendBox != box, pet.stage != .egg, pet.alive, !pet.name.isEmpty else { return }
        var card: [String: Any] = ["name": pet.name, "species": pet.species.rawValue, "stage": pet.stage.rawValue, "box": box]
        if let h = pet.hat { card["hat"] = h }
        let body: [String: Any] = ["to": friendBox, "card": card]
        Task {
            // A couple of tries: the scan often happens with a weak signal.
            for wait in [0.0, 3, 10] {
                try? await Task.sleep(for: .seconds(wait))
                if await post(base + "/tama/playdate", body) != nil { return }
            }
        }
    }

    /// Picks up cards left for us. Each one is a friend who came over.
    func check() async {
        guard let base = Stats.base else { return }
        guard let r = await post(base + "/tama/playdate/inbox", ["box": box]),
              let cards = r["cards"] as? [[String: Any]], !cards.isEmpty else { return }
        for c in cards {
            guard let name = c["name"] as? String, let sp = (c["species"] as? String).flatMap(Species.init(rawValue:)) else { continue }
            let stage = (c["stage"] as? String).flatMap(Stage.init(rawValue:)) ?? .child
            Game.shared.friendCame(name: name, species: sp, stage: stage, hat: c["hat"] as? String, box: c["box"] as? String)
        }
    }

    /// Looks for visitors every 20 seconds while the app is open.
    func start() {
        guard Self.available else { return }
        poll?.cancel()
        poll = Task { @MainActor in
            while !Task.isCancelled {
                await check()
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }

    func stop() { poll?.cancel() }

    private func post(_ url: String, _ body: [String: Any]) async -> [String: Any]? {
        guard let u = URL(string: url), let raw = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        var req = URLRequest(url: u, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.httpBody = raw
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        if !Stats.appKey.isEmpty { req.setValue(Stats.appKey, forHTTPHeaderField: "x-tama-app") }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
}
