import Foundation
import SwiftUI

/// Your pet on all your devices: the whole game is kept in your iCloud (Apple's key-value storage,
/// tied to your Apple Account, no sign-in), so the iPhone and the iPad show the same pet. Whatever
/// you do on one shows up on the other within moments; the newest change wins.
///
/// The first time a device links up, if it already has a different pet from the one in iCloud,
/// you choose which one to keep.
@MainActor
@Observable
final class CloudSave {
    static let shared = CloudSave()

    /// A pet in iCloud that's different from the one on this device, waiting for a choice.
    struct Choice {
        let cloud: SaveData
        let at: Double
    }
    var choice: Choice?

    @ObservationIgnored private let kv = NSUbiquitousKeyValueStore.default
    @ObservationIgnored private let d = UserDefaults.standard
    @ObservationIgnored private var started = false
    @ObservationIgnored private var applying = false
    @ObservationIgnored private var lastPushed: Data?
    @ObservationIgnored private var pushTask: Task<Void, Never>?

    private static let saveKey = "save.v1", atKey = "save.at", byKey = "save.by"

    /// In the build (project.yml).
    static var available: Bool { Bundle.main.object(forInfoDictionaryKey: "TamaCloudSave") as? Bool == true }
    /// Always on: one pet on all your devices (there's no switch for it any more).
    var on: Bool { true }

    /// This device has joined the pet in iCloud (or put its own there).
    private var linked: Bool {
        get { d.bool(forKey: "cloud.linked") }
        set { d.set(newValue, forKey: "cloud.linked") }
    }
    /// The newest change from iCloud this device has taken (or made).
    private var seenAt: Double {
        get { d.double(forKey: "cloud.seenAt") }
        set { d.set(newValue, forKey: "cloud.seenAt") }
    }
    private var device: String {
        if let id = d.string(forKey: "cloud.device") { return id }
        let id = UUID().uuidString
        d.set(id, forKey: "cloud.device")
        return id
    }

    private var active: Bool { Self.available && on && started }

    func start() {
        // Screenshot runs set up their own made-up games: those never touch iCloud.
        guard Self.available, !started, UserDefaults.standard.string(forKey: "demo") == nil else { return }
        started = true
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: kv, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pull() }
        }
        kv.synchronize()
        pull()
        // iCloud doesn't always say when the other device saved: while the app is open, ask now
        // and then as well, so a hat put on over there shows up here without doing anything.
        Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(15))
                guard let self else { return }
                if UIApplication.shared.applicationState == .active { self.refresh() }
            }
        }
    }

    /// Back in the app: ask iCloud for anything new.
    func refresh() {
        guard active else { return }
        kv.synchronize()
        pull()
    }

    // MARK: From iCloud

    func pull() {
        guard active, choice == nil else { return }
        guard let raw = kv.data(forKey: Self.saveKey),
              let cloud = try? JSONDecoder().decode(SaveData.self, from: raw) else {
            // Nothing in iCloud yet: this device's pet goes up.
            if !linked { linked = true; push(now: true) }
            return
        }
        let at = kv.double(forKey: Self.atKey)
        let game = Game.shared
        if !linked {
            if Self.samePet(cloud, game.data) || Self.isFresh(game.data) {
                linked = true
                seenAt = at
                adopt(cloud)
            } else {
                choice = Choice(cloud: cloud, at: at)
            }
            return
        }
        guard kv.string(forKey: Self.byKey) != device, at > seenAt else { return }
        seenAt = at
        adopt(cloud)
    }

    /// The choice the first time: keep the pet in iCloud (true), or this device's (false), which
    /// then replaces the one in iCloud on every device.
    func choose(cloud: Bool) {
        guard let c = choice else { return }
        choice = nil
        linked = true
        if cloud {
            seenAt = c.at
            adopt(c.cloud)
        } else {
            push(now: true)
        }
    }

    private func adopt(_ s: SaveData) {
        applying = true
        Game.shared.adoptCloud(s)
        applying = false
        lastPushed = try? JSONEncoder().encode(s)
    }

    // MARK: To iCloud

    /// After every save. Changes are gathered for a couple of seconds (so a burst of taps is one
    /// send and iCloud isn't asked for more than it likes), except when the app goes to the background.
    func saved(_ raw: Data, now: Bool = false) {
        guard active, linked, !applying, choice == nil, raw != lastPushed else { return }
        if now { push(now: true); return }
        guard pushTask == nil else { return }
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            self?.pushTask = nil
            self?.push(now: true)
        }
    }

    private func push(now: Bool) {
        pushTask?.cancel()
        pushTask = nil
        guard active, linked, let raw = try? JSONEncoder().encode(Game.shared.data) else { return }
        guard raw.count < 900_000 else { return }   // iCloud keeps up to 1 MB per app
        guard raw != lastPushed else { return }
        let at = Date().timeIntervalSince1970
        kv.set(raw, forKey: Self.saveKey)
        kv.set(at, forKey: Self.atKey)
        kv.set(device, forKey: Self.byKey)
        seenAt = at
        lastPushed = raw
        if now { kv.synchronize() }
    }

    /// Settings › Delete all my data: the pet in iCloud goes too.
    func erase() {
        for k in [Self.saveKey, Self.atKey, Self.byKey] { kv.removeObject(forKey: k) }
        kv.synchronize()
        for k in ["cloud.linked", "cloud.seenAt", "cloud.device"] { d.removeObject(forKey: k) }
        lastPushed = nil
        choice = nil
    }

    // MARK: Telling pets apart

    /// The same pet (one device was just behind the other).
    static func samePet(_ a: SaveData, _ b: SaveData) -> Bool {
        a.pet.generation == b.pet.generation && a.pet.species == b.pet.species &&
            abs(a.pet.laid.timeIntervalSince(b.pet.laid)) < 5
    }

    /// A device that's only just started (an egg, nothing collected): nothing to lose.
    static func isFresh(_ s: SaveData) -> Bool {
        s.pet.generation == 1 && s.album.isEmpty && s.pet.stage == .egg && s.eggsLaid <= 1 && s.gamesWon == 0
    }
}
