import Foundation
import WidgetKit

/// Leaves the pet for the home-screen widget and asks it to redraw.
@MainActor
enum WidgetLink {
    private static var lastReload = Date.distantPast

    /// Everything comes in as arguments: this runs while the game is still starting up, so it
    /// mustn't reach for Game.shared.
    static func write(pet: Pet, simNow: Date, speed: Double, coins: Int, boxes: Int, reload: Bool) {
        var s = WidgetSnapshot(pet: pet, simNow: simNow, real: Date(), speed: speed, japanese: Prefs.shared.isJapanese,
                         coins: coins, boxes: boxes)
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
