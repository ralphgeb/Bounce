import Foundation
import WidgetKit

/// Leaves the pet for the home-screen widget and asks it to redraw.
@MainActor
enum WidgetLink {
    private static var lastReload = Date.distantPast

    static func write(pet: Pet, simNow: Date, speed: Double, reload: Bool) {
        let g = Game.shared
        var s = WidgetSnapshot(pet: pet, simNow: simNow, real: Date(), speed: speed, japanese: Prefs.shared.isJapanese,
                         coins: g.coins, boxes: g.boxes)
        // Keep the widget's own little reaction showing if it's very recent.
        if let old = Shared.loadSnapshot() {
            s.spot = old.spot
            if let at = old.reactionAt, Date().timeIntervalSince(at) < 60 {
                s.reaction = old.reaction
                s.reactionAt = at
            }
        }
        Shared.saveSnapshot(s)
        if reload || Date().timeIntervalSince(lastReload) > 15 * 60 {
            lastReload = Date()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
