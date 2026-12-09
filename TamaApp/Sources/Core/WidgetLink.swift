import Foundation
import WidgetKit

/// Leaves the pet for the home-screen widget (in the shared App Group) and asks it to redraw.
@MainActor
enum WidgetLink {
    struct Snapshot: Codable {
        var pet: Pet
        var simNow: Date
        var real: Date
        var speed: Double
        var japanese: Bool
    }

    static func write(pet: Pet, simNow: Date, speed: Double, reload: Bool) {
        guard let d = UserDefaults(suiteName: "group.com.ralphgeb.bounce") else { return }
        let s = Snapshot(pet: pet, simNow: simNow, real: Date(), speed: speed, japanese: Prefs.shared.isJapanese)
        if let raw = try? JSONEncoder().encode(s) { d.set(raw, forKey: "tama.widget") }
        if reload { WidgetCenter.shared.reloadAllTimelines() }
    }
}
