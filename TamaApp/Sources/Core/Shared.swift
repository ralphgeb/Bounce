import Foundation
import Security

/// What the app and the home-screen widget share: the pet and the game clock (the app writes it),
/// and the care buttons pressed on the widget while the app was closed (the widget writes them,
/// and the app plays them back at the moment they happened).
///
/// They're kept in a shared keychain group rather than an App Group: the keychain group comes
/// with the team's signing for free, so nothing has to be registered by hand.
struct WidgetSnapshot: Codable {
    var pet: Pet
    var simNow: Date
    var real: Date
    var speed: Double
    var japanese: Bool
    var coins: Int?
    var boxes: Int?
    /// The last button pressed on the widget, for a moment's reaction there.
    var reaction: String?
    var reactionAt: Date?
    /// Where the pet hopped to after the last press (cells from the middle).
    var spot: Int?
    /// The app's language ("es", "zh-Hans"…); older snapshots only have `japanese`.
    var lang: String? = nil
}

extension WidgetSnapshot {
    /// The copy the app leaves: its pet as run up to the game minute `stepped`, and the real moment
    /// that minute was. `lastReal` is when the app's clock last read `simNow`, so a copy written a
    /// while after the clock last moved can't set the widget back in time.
    static func clock(stepped: Date, simNow: Date, lastReal: Date, speed: Double) -> (sim: Date, real: Date) {
        (stepped, lastReal.addingTimeInterval(-max(0, simNow.timeIntervalSince(stepped)) / max(1, speed)))
    }

    /// The game moment a real moment falls on, on this copy's clock.
    func game(at now: Date) -> Date {
        simNow.addingTimeInterval(max(0, now.timeIntervalSince(real)) * max(1, speed))
    }

    /// The pet as it is at a real moment (run on with the app's own rules), and the game minute
    /// it has been run to.
    func pet(at now: Date) -> (pet: Pet, stepped: Date) {
        var p = pet
        var sim = simNow
        Sim.run(&p, stepped: &sim, to: game(at: now), limit: 14 * 24 * 60)
        return (p, sim)
    }

    /// A button pressed on the widget: the pet is run on to that moment and given the care there,
    /// exactly as the app will play it back. Whether it took it, and the game moment it went in at.
    mutating func press(_ a: CareAction, now: Date) -> (did: Bool, at: Date) {
        let exact = game(at: now)
        var p = pet
        var sim = simNow
        var did = false
        Sim.run(&p, stepped: &sim, to: exact, presses: [(exact, a)], limit: 14 * 24 * 60) { _ in did = true }
        pet = p
        // Still on the app's minutes: the pet is at `sim`, which was this long before now.
        simNow = sim
        real = now.addingTimeInterval(-max(0, exact.timeIntervalSince(sim)) / max(1, speed))
        return (did, exact)
    }
}

/// A button pressed on the widget, and which pet's widget it was (nil: the pet on screen).
struct WidgetAction: Codable {
    var action: CareAction
    var at: Date
    var pet: String?
    /// The game moment the widget gave it at (older presses don't have it): the app plays it back
    /// at exactly that moment, so both come out the same.
    var sim: Date? = nil
}

/// One of your pets, for choosing which one a widget shows.
struct PetRef: Codable, Equatable {
    var key: String
    var name: String
    var species: String
    var shared: Bool?
}

extension Pet {
    /// Tells your pets apart for the widgets (when it was laid, and what it is).
    var widgetKey: String { "\(Int(laid.timeIntervalSince1970))-\(species.rawValue)" }
}

/// The care the widget can give, the same as the buttons in the app.
enum CareAction: String, Codable, CaseIterable {
    case meal, snack, clean, medicine, pat, light, scold
}

/// What Teach did.
enum Lesson: Equatable {
    case calmed      // it was being naughty: calmed down, discipline +20
    case learned     // a lesson (sit, wait, say please): discipline +6
    case enough      // three lessons today already
    case asleep
}

extension Pet {
    static let lessonsPerDay = 3
    static let calmPoints = 20.0
    static let lessonPoints = 6.0
    static let spoilPoints = 5.0

    /// Teach: a naughty pet is calmed down (a lot of discipline); a good one gets a short lesson
    /// (a little discipline, three a day). Never makes it unhappy.
    mutating func teach(now: Date) -> Lesson {
        guard !asleep else { return .asleep }
        if tantrum {
            tantrum = false
            discipline = min(100, discipline + Self.calmPoints)
            lastTouched = now
            return .calmed
        }
        let c = Calendar.current.dateComponents([.year, .month, .day], from: now)
        let today = "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
        if lessonDay != today { lessonDay = today; lessons = 0 }
        guard (lessons ?? 0) < Self.lessonsPerDay else { return .enough }
        lessons = (lessons ?? 0) + 1
        discipline = min(100, discipline + Self.lessonPoints)
        energy = max(0, energy - 3)
        lastTouched = now
        return .learned
    }

    /// A treat during a tantrum stops it, but teaches it that tantrums work.
    mutating func spoil() {
        guard tantrum else { return }
        tantrum = false
        discipline = max(0, discipline - Self.spoilPoints)
    }

    /// Gives care, the way the app's buttons do. False if there was nothing to do (asleep,
    /// full, already clean, not sick).
    @discardableResult
    mutating func care(_ a: CareAction, now: Date) -> Bool {
        guard alive, stage != .egg else { return false }
        switch a {
        case .meal:
            guard !asleep, hunger < 95 else { return false }
            hunger = min(100, hunger + 25)
            weight += 1
        case .snack:
            guard !asleep else { return false }
            spoil()
            happy = min(100, happy + 20)
            hunger = min(100, hunger + 5)
            weight += 2
        case .clean:
            guard poops > 0 || hygiene <= 80 else { return false }
            poops = 0
            hygiene = 100
        case .medicine:
            guard sick else { return false }
            doses -= 1
            if doses <= 0 { sick = false; doses = 0 }
            health = min(100, health + 10)
        case .pat:
            guard !asleep else { return false }
            happy = min(100, happy + 6)
        case .light:
            lightsOff.toggle()
            if lightsOff && !asleep && energy < 60 {
                asleep = true
            } else if !lightsOff && asleep && !Sim.isNight(stage, now) && energy > 70 {
                asleep = false
            }
        case .scold:
            if teach(now: now) == .asleep { return false }
        }
        if a != .light { lastTouched = now }
        return true
    }
}

enum Shared {
    private static let snapshotKey = "tama.snapshot"
    private static let actionsKey = "tama.actions"

    /// The keychain group both the app and the widget are signed into (from Info.plist).
    private static var group: String? {
        guard let g = Bundle.main.object(forInfoDictionaryKey: "TamaKeychainGroup") as? String,
              !g.isEmpty, !g.hasPrefix("$"), !g.hasPrefix(".") else { return nil }
        return g
    }

    private static let petsKey = "tama.pets"

    /// The pet on screen (`pet` nil), or one pet by its key; a pet that's gone falls back to the
    /// one on screen.
    static func loadSnapshot(pet: String? = nil) -> WidgetSnapshot? {
        if let pet, let raw = read(snapshotKey + "." + pet), let s = try? JSONDecoder().decode(WidgetSnapshot.self, from: raw) {
            return s
        }
        guard let raw = read(snapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: raw)
    }

    /// Saves the pet on screen (`pet` nil), or one pet by its key.
    static func saveSnapshot(_ s: WidgetSnapshot, pet: String? = nil) {
        guard let raw = try? JSONEncoder().encode(s) else { return }
        write(pet.map { snapshotKey + "." + $0 } ?? snapshotKey, raw)
    }

    /// All your pets, for the widget's "which pet" choice.
    static func loadPets() -> [PetRef] {
        guard let raw = read(petsKey) else { return [] }
        return (try? JSONDecoder().decode([PetRef].self, from: raw)) ?? []
    }

    static func savePets(_ list: [PetRef]) {
        let old = loadPets()
        guard list != old, let raw = try? JSONEncoder().encode(list) else { return }
        write(petsKey, raw)
        // Pets that are gone: their copies go too.
        for p in old where !list.contains(where: { $0.key == p.key }) { delete(snapshotKey + "." + p.key) }
    }

    static func pendingActions() -> [WidgetAction] {
        guard let raw = read(actionsKey) else { return [] }
        return (try? JSONDecoder().decode([WidgetAction].self, from: raw)) ?? []
    }

    static func addAction(_ a: WidgetAction) {
        var list = pendingActions()
        list.append(a)
        if let raw = try? JSONEncoder().encode(Array(list.suffix(200))) { write(actionsKey, raw) }
    }

    /// The widget's presses so far, oldest first, and clears them.
    static func takeActions() -> [WidgetAction] {
        let list = pendingActions()
        if !list.isEmpty { delete(actionsKey) }
        return list.sorted { $0.at < $1.at }
    }

    /// Settings › Delete all my data: the widget's copy of the pet and its button presses.
    static func eraseAll() {
        for p in loadPets() { delete(snapshotKey + "." + p.key) }
        delete(petsKey)
        delete(snapshotKey)
        delete(actionsKey)
    }

    // MARK: Keychain

    private static func query(_ key: String, group: String?) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.ralphgeb.bounce.shared",
            kSecAttrAccount as String: key,
        ]
        if let group { q[kSecAttrAccessGroup as String] = group }
        return q
    }

    private static func read(_ key: String) -> Data? {
        for g in [group, nil] {
            var q = query(key, group: g)
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
            var out: AnyObject?
            if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data { return d }
            if g == nil { break }
        }
        return nil
    }

    private static func write(_ key: String, _ data: Data) {
        for g in [group, nil] {
            let q = query(key, group: g)
            let attrs: [String: Any] = [
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            ]
            var status = SecItemUpdate(q as CFDictionary, attrs as CFDictionary)
            if status == errSecItemNotFound {
                var add = q
                for (k, v) in attrs { add[k] = v }
                status = SecItemAdd(add as CFDictionary, nil)
            }
            if status == errSecSuccess || g == nil { return }
        }
    }

    private static func delete(_ key: String) {
        SecItemDelete(query(key, group: group) as CFDictionary)
        if group != nil { SecItemDelete(query(key, group: nil) as CFDictionary) }
    }
}

/// The other languages' words (Resources/l10n/<code>.lproj/Localizable.strings), read once each.
/// Shared by the app and the widget.
enum Words {
    nonisolated(unsafe) private static var cache: [String: [String: String]] = [:]
    private static let lock = NSLock()

    static func lookup(_ key: String, _ code: String) -> String? {
        lock.lock(); defer { lock.unlock() }
        if let t = cache[code] { return t[key] }
        var t: [String: String] = [:]
        if let url = Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: code),
           let d = NSDictionary(contentsOf: url) as? [String: String] {
            t = d
        }
        cache[code] = t
        return t[key]
    }
}
