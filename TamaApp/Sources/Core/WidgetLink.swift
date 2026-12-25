import Foundation
import WidgetKit

/// Leaves the pet for the home-screen widget and asks it to redraw.
@MainActor
enum WidgetLink {
    private static var lastReload = Date.distantPast
    private static var lastOthers = Date.distantPast

    /// Everything comes in as arguments: this runs while the game is still starting up, so it
    /// mustn't reach for Game.shared.
    /// `others`: the pets in your other tabs (each can have a widget of its own); nil leaves them be.
    /// `stepped`: the game minute the app has run each pet to. The widget carries on from exactly
    /// there, minute for minute on the app's own clock, so it shows what the app will show.
    static func write(pet: Pet, stepped: Date, simNow: Date, lastReal: Date, speed: Double, coins: Int, boxes: Int, reload: Bool,
                      others: [(pet: Pet, stepped: Date, shared: Bool)]? = nil, shared: Bool = false) {
        // The pet as it is at `at` on the game clock, and the real moment that game minute was.
        // `lastReal` is when the game clock last read `simNow`: a copy written a while later (before
        // the clock has caught up) still puts the pet at the right moment, never back in time.
        func clock(_ at: Date) -> (sim: Date, real: Date) {
            WidgetSnapshot.clock(stepped: at, simNow: simNow, lastReal: lastReal, speed: speed)
        }
        // Presses on the widget the game hasn't taken in yet: the widget's copy of that pet is newer
        // than ours (the lights it just turned off, the meal it just gave), so leave it be until the
        // game has caught up, or the widget would jump back.
        let waiting = Set(Shared.pendingActions().map { $0.pet ?? "" })
        let busy = { (key: String) in waiting.contains(key) || (waiting.contains("") && key == pet.widgetKey) }
        let here = clock(stepped)
        var s = WidgetSnapshot(pet: pet, simNow: here.sim, real: here.real, speed: speed, japanese: Prefs.shared.isJapanese,
                         coins: coins, boxes: boxes)
        s.lang = Prefs.shared.code
        // Keep the widget's own little reaction showing if it's very recent.
        if let old = Shared.loadSnapshot() {
            s.spot = old.spot
            if let at = old.reactionAt, Date().timeIntervalSince(at) < 60 {
                s.reaction = old.reaction
                s.reactionAt = at
            }
        }
        if !busy(pet.widgetKey) {
            Shared.saveSnapshot(s)
            Shared.saveSnapshot(s, pet: pet.widgetKey)
        }
        if let others, reload || Date().timeIntervalSince(lastOthers) > 5 * 60 {
            lastOthers = Date()
            for o in others where !busy(o.pet.widgetKey) {
                let there = clock(o.stepped)
                var t = WidgetSnapshot(pet: o.pet, simNow: there.sim, real: there.real, speed: speed, japanese: Prefs.shared.isJapanese,
                                       coins: coins, boxes: boxes)
                t.lang = Prefs.shared.code
                if let old = Shared.loadSnapshot(pet: o.pet.widgetKey), old.pet.widgetKey == o.pet.widgetKey {
                    t.spot = old.spot
                }
                Shared.saveSnapshot(t, pet: o.pet.widgetKey)
            }
            let all = [(pet: pet, shared: shared)] + others.map { (pet: $0.pet, shared: $0.shared) }
            Shared.savePets(all.map { PetRef(key: $0.pet.widgetKey, name: $0.pet.name.isEmpty ? L.species($0.pet.species) : $0.pet.name,
                                             species: $0.pet.species.rawValue, shared: $0.shared) })
        }
        if reload || Date().timeIntervalSince(lastReload) > 15 * 60 {
            lastReload = Date()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
