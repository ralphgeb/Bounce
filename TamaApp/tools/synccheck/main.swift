// The widget and the app must show the same pet: alive, ill or gone, at the same moment.
//
// Built with the app's own rule files (Pet, Sim, Shared, Sprite) and run in the build check:
//   swiftc Sources/Model/Pet.swift Sources/Model/Sim.swift Sources/Core/Shared.swift \
//          Sources/Art/Sprite.swift Sources/Art/Sprites.swift tools/synccheck/main.swift -o synccheck
//
// Thousands of made-up lives: the app is opened and closed, looked after or left alone; while it's
// closed the widget is glanced at and its buttons pressed at odd moments (often too late). Each
// time the app opens it plays the presses back the way Game.tick does. The app's pet and the
// widget's pet at that same moment must be the very same, and every press the widget's pet took
// must be one the app's pet takes too. Exits 1 on the first difference.

import Foundation

struct Dice {
    var x: UInt64
    mutating func next() -> Double {
        x = x &+ 0x9E3779B97F4A7C15
        var z = x
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        return Double(z >> 11) / Double(UInt64(1) << 53)
    }
    mutating func int(_ n: Int) -> Int { min(n - 1, Int(next() * Double(n))) }
    mutating func range(_ a: Double, _ b: Double) -> Double { a + (b - a) * next() }
}

/// The app, as Game.tick runs it.
struct App {
    var pet: Pet
    var stepped: Date
    var simNow: Date
    var lastReal: Date

    /// One tick at a real moment, with the widget's presses; how many of them the pet took.
    mutating func tick(_ real: Date, _ presses: [WidgetAction] = []) -> Int {
        func when(_ p: WidgetAction) -> Date {
            p.sim ?? simNow.addingTimeInterval(max(0, min(p.at, real).timeIntervalSince(lastReal)))
        }
        let pending = presses.map { (at: when($0), action: $0.action) }.sorted { $0.at < $1.at }
        let target = simNow.addingTimeInterval(max(0, real.timeIntervalSince(lastReal)))
        lastReal = real
        simNow = target
        var took = 0
        Sim.run(&pet, stepped: &stepped, to: target, presses: pending) { _ in took += 1 }
        return took
    }

    /// What WidgetLink.write leaves for the widget, written at `writtenAt` (maybe a while after the
    /// clock last moved).
    func snapshot(writtenAt: Date, old: Bool) -> WidgetSnapshot {
        let c = old
            ? (sim: stepped, real: writtenAt.addingTimeInterval(-max(0, simNow.timeIntervalSince(stepped))))
            : WidgetSnapshot.clock(stepped: stepped, simNow: simNow, lastReal: lastReal, speed: 1)
        return WidgetSnapshot(pet: pet, simNow: c.sim, real: c.real, speed: 1, japanese: false)
    }
}

func json(_ p: Pet) -> String {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys]
    return String(decoding: try! e.encode(p), as: UTF8.self)
}

let actions = CareAction.allCases
var lives = 0, deaths = 0, presses = 0, opens = 0, widgetDeathsSeen = 0
var oldWouldDiffer = 0

func life(_ seed: UInt64, staleWrites: Bool, old: Bool) -> String? {
    var d = Dice(x: seed &* 0x2545F4914F6CDD1D)
    let t0 = Date(timeIntervalSince1970: 1_790_000_000 + d.range(0, 86400 * 30))
    var pet = Pet(species: Species.allCases[d.int(Species.allCases.count)], generation: 1, now: t0)
    if d.next() < 0.3 { pet.powers = ["p_belly", "p_sun", "p_soap", "p_shield"].filter { _ in d.next() < 0.5 } }
    pet.zone = ["Europe/London", "Asia/Tokyo", "America/New_York", "Australia/Sydney"][d.int(4)]
    var app = App(pet: pet, stepped: t0, simNow: t0, lastReal: t0)
    var now = t0
    // How much this owner cares: from never to all the time.
    let care = d.next()
    for _ in 0..<40 {
        // The app is open a little while: a tick every second or so, some care.
        let open = d.range(5, 900)
        var t = 0.0
        while t < open {
            t += d.range(0.5, 3)
            now = now.addingTimeInterval(d.range(0.5, 3))
            _ = app.tick(now)
            if d.next() < care * 0.05 { _ = app.pet.care(actions[d.int(actions.count)], now: app.simNow) }
        }
        // Into the background: the last tick, then the copy for the widget.
        now = now.addingTimeInterval(d.range(0, 0.5))
        _ = app.tick(now)
        let writtenAt = staleWrites ? now.addingTimeInterval(d.range(0, 1800)) : now
        var snap = app.snapshot(writtenAt: writtenAt, old: old)
        // Closed for a while: the widget is looked at and pressed.
        let away = d.range(60, 86400 * (d.next() < 0.2 ? 3 : 0.7))
        let end = now.addingTimeInterval(away)
        var made: [WidgetAction] = []
        var w = max(now, writtenAt)
        while true {
            w = w.addingTimeInterval(d.range(30, 4 * 3600 * (1.2 - care)))
            if w >= end { break }
            if !snap.pet(at: w).pet.alive { widgetDeathsSeen += 1 }
            if d.next() < 0.7 {
                let a = actions[d.int(actions.count)]
                let r = snap.press(a, now: w)
                if r.did { made.append(WidgetAction(action: a, at: w, pet: snap.pet.widgetKey, sim: r.at)); presses += 1 }
            }
        }
        // Opened again: the presses are played back. The widget, at that same moment:
        now = end
        let shown = snap.pet(at: now)
        let took = app.tick(now, made)
        opens += 1
        if took != made.count {
            return "seed \(seed): the widget's pet took \(made.count) presses, the app's \(took)"
        }
        if json(app.pet) != json(shown.pet) || app.stepped != shown.stepped {
            return "seed \(seed): the widget showed \(shown.pet.alive ? "alive" : "gone") (health \(Int(shown.pet.health))), the app \(app.pet.alive ? "alive" : "gone") (health \(Int(app.pet.health)))"
        }
        if !app.pet.alive { deaths += 1; break }
    }
    lives += 1
    return nil
}

var failed = false
for seed in UInt64(1)...3000 {
    for stale in [false, true] {
        if let e = life(seed, staleWrites: stale, old: false) {
            print("✗ " + e + (stale ? " (copy written late)" : ""))
            failed = true
            break
        }
    }
    if failed { break }
    // How the widget used to be told the time: a copy written late set it back.
    let save = (lives, deaths, presses, opens, widgetDeathsSeen)
    if life(seed, staleWrites: true, old: true) != nil { oldWouldDiffer += 1 }
    (lives, deaths, presses, opens, widgetDeathsSeen) = save
}
if failed { exit(1) }
print("✓ widget and app agree: \(lives) lives, \(opens) times opened, \(presses) widget presses, \(deaths) deaths, \(widgetDeathsSeen) widget glances at a pet already gone")
print("  (the old way of dating the widget's copy differed in \(oldWouldDiffer) of 3000 lives)")
