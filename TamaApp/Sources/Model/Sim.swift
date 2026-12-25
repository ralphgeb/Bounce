import Foundation

/// Something that happened while time passed.
enum SimEvent: Equatable {
    case hatched, evolved(Stage), died, sage, pooped, gotSick, fellAsleep, wokeUp, tantrum, call(Need), mistake
}

/// The rules of life, one game minute at a time. Pure: no clocks, no saving, no sounds.
enum Sim {
    // MARK: Timeline (all of these are game time)

    /// How long each stage lasts before it grows into the next.
    static func duration(_ stage: Stage) -> TimeInterval {
        switch stage {
        case .egg: return 2 * 60
        case .baby: return 3 * 3600
        case .child: return 2 * 86400
        case .teen: return 2 * 86400
        case .adult: return 6 * 86400
        case .senior: return .infinity
        }
    }

    /// Days it lives: 4 at the very least, up to 20 with no care mistakes (each one takes 1.2 days
    /// off), and up to 4 more for good manners. Neglect can end it before it's ever a senior.
    static let shortestLife = 4.0
    static let longestLife = 24.0
    /// The extra days a Wise Elder gets.
    static let sageDays = 5.0
    static func lifespan(mistakes: Int, discipline: Double = 0) -> Double {
        shortestLife + max(0, 16 - Double(mistakes) * 1.2) + min(4, max(0, discipline) / 25)
    }

    static func bedtime(_ s: Stage) -> Int {
        switch s {
        case .egg, .baby, .child: return 20
        case .teen, .senior: return 21
        case .adult: return 22
        }
    }

    static func wakeTime(_ s: Stage) -> Int { s == .senior ? 7 : 8 }

    /// Hunger at which a sleeping pet wakes up to be fed (the same level it calls "hungry" at).
    static let hungryWake: Double = 15

    /// Per hour, awake: hunger, happiness.
    static func decay(_ s: Stage) -> (hunger: Double, happy: Double) {
        switch s {
        case .egg: return (0, 0)
        case .baby: return (40, 30)
        case .child: return (14, 12)
        case .teen: return (11, 10)
        case .adult: return (9, 8)
        case .senior: return (10, 9)
        }
    }

    /// Minutes between poops.
    static func poopEvery(_ s: Stage) -> Double {
        switch s {
        case .egg: return .infinity
        case .baby: return 25
        case .child: return 120
        case .teen: return 170
        case .adult: return 200
        case .senior: return 180
        }
    }

    /// The clock a pet lives by: its owner's time zone (so a shared pet sleeps on the night of
    /// whoever shared it, whatever the time where the friend is), or this device's.
    static func calendar(_ zone: String?) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone.flatMap { TimeZone(identifier: $0) } ?? .current
        return c
    }

    static func isNight(_ s: Stage, _ date: Date, zone: String? = nil) -> Bool {
        let h = calendar(zone).component(.hour, from: date)
        return h >= bedtime(s) || h < wakeTime(s)
    }

    // MARK: One minute

    /// The dice for one pet in one game minute: the same numbers in the app and in the widget, so
    /// both see the same colds and tantrums at the same moments and agree on when a pet dies.
    /// (Swift's own hashes change every launch, so this mixes the numbers by hand.)
    static func dice(_ p: Pet, _ now: Date) -> () -> Double {
        var x = UInt64(bitPattern: Int64(p.laid.timeIntervalSince1970.rounded()))
        for c in p.species.rawValue.utf8 { x = (x ^ UInt64(c)) &* 0x100000001B3 }
        x ^= UInt64(bitPattern: Int64((now.timeIntervalSince1970 / 60).rounded(.down))) &* 0x9E3779B97F4A7C15
        return {
            // SplitMix64.
            x = x &+ 0x9E3779B97F4A7C15
            var z = x
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            z ^= z >> 31
            return Double(z >> 11) / Double(UInt64(1) << 53)
        }
    }

    /// The one way time passes, in the app and in the widget alike: the pet is run on a game minute
    /// at a time from `stepped` up to `target`, and care given at a moment in `presses` (game time,
    /// oldest first) goes in just before the minute it falls in, as the app's own buttons would.
    /// `cared` hears each press the pet took. Both sides call this with the same pet, the same
    /// minutes and the same presses, so they come out the same: alive, ill or gone.
    @discardableResult
    static func run(_ p: inout Pet, stepped: inout Date, to target: Date,
                    presses: [(at: Date, action: CareAction)] = [], limit: Int = 30 * 24 * 60,
                    cared: (CareAction) -> Void = { _ in }) -> [SimEvent] {
        var queue = presses[...]
        var ev: [SimEvent] = []
        if stepped > target { stepped = target }
        var n = 0
        while stepped.addingTimeInterval(60) <= target && n < limit {
            let t = stepped.addingTimeInterval(60)
            while let first = queue.first, first.at <= t {
                if p.care(first.action, now: first.at) { cared(first.action) }
                queue.removeFirst()
            }
            stepped = t
            ev += step(&p, now: t)
            n += 1
        }
        if n >= limit { stepped = target }
        for f in queue where p.care(f.action, now: min(f.at, target)) { cared(f.action) }
        return ev
    }

    /// Moves the pet on by one game minute ending at `now`. `random` is 0..<1 (tests pass fixed
    /// values); left out, it's the pet's own dice for that minute (see `dice`).
    static func step(_ p: inout Pet, now: Date, random given: (() -> Double)? = nil) -> [SimEvent] {
        guard p.alive else { return [] }
        let random = given ?? dice(p, now)
        var ev: [SimEvent] = []
        let h = 1.0 / 60.0   // an hour's share

        // Egg: hatch when it's time.
        if p.stage == .egg {
            if now.timeIntervalSince(p.stageStart) >= duration(.egg) {
                p.stage = .baby
                p.hatched = now
                p.stageStart = now
                p.lastTouched = now
                p.hunger = 60; p.happy = 60; p.energy = 100
                ev.append(.hatched)
            }
            return ev
        }

        // Growing up.
        if let next = p.stage.next, now.timeIntervalSince(p.stageStart) >= duration(p.stage) {
            p.stage = next
            p.stageStart = now
            if next == .senior { p.lifespan = lifespan(mistakes: p.careMistakes, discipline: p.discipline) }
            p.weight = max(p.weight, p.idealWeight - 4)
            if next == .adult {
                // The star look needs good care and good manners (discipline 50 or more).
                p.form = p.careMistakes <= 2 && p.discipline >= 50 ? 1 : p.careMistakes >= 8 ? 2 : 0
            }
            ev.append(.evolved(next))
        }

        // Sleep: at night by the clock, or a nap when worn out. Wakes in the morning, or when rested.
        let night = isNight(p.stage, now, zone: p.zone)
        let cal = calendar(p.zone).dateComponents([.hour, .minute], from: now)
        let morning = cal.hour == wakeTime(p.stage) && cal.minute == 0
        // Too hungry to sleep: at 15 or less it wakes up (even in the night) and calls to be fed,
        // and it only drops off again once it has eaten. A pet that went to bed hungry can't
        // starve in its sleep while you can't reach it.
        let peckish = p.stage != .egg && p.hunger <= hungryWake
        if p.asleep && peckish {
            p.asleep = false             // the lights stay as they were: fed, it drops off again in the dark
            ev.append(.wokeUp)
        } else if !p.asleep && (night || p.energy <= 0) && !peckish {
            p.asleep = true
            p.tantrum = false
            ev.append(.fellAsleep)
        } else if p.asleep && !night && (morning || p.energy >= 100) {
            p.asleep = false
            p.lightsOff = false
            // Nights don't count towards loneliness: it gets lonely after four hours awake alone.
            p.lastTouched = max(p.lastTouched, now.addingTimeInterval(-2 * 3600))
            ev.append(.wokeUp)
        }

        // Needs go down.
        let d = decay(p.stage)
        let lonely = p.isLonely(now)
        // Asleep, or up in the night only because it's hungry: drowsy, everything runs slowly.
        let drowsy = p.asleep || (night && p.stage != .egg && p.hunger <= hungryWake)
        let slow = drowsy ? 0.15 : 1
        p.hunger = max(0, p.hunger - d.hunger * h * slow * (p.has("p_belly") ? 0.5 : 1))
        p.happy = max(0, p.happy - d.happy * h * slow * (lonely ? 2 : 1) * (p.has("p_sun") ? 0.5 : 1))
        if p.asleep {
            p.energy = min(100, p.energy + (p.lightsOff ? 16 : 8) * h)
        } else {
            p.energy = max(0, p.energy - (p.stage == .baby ? 12 : 5) * h)
        }
        let tidy = p.has("p_soap")
        if !p.asleep { p.hygiene = max(0, p.hygiene - 4 * h * (tidy ? 0.5 : 1)) }

        // Poop.
        if !p.asleep {
            p.poopTimer += 1
            if p.poopTimer >= poopEvery(p.stage) * (tidy ? 2 : 1) {
                p.poopTimer = 0
                if p.poops < 4 { p.poops += 1 }
                p.hygiene = max(0, p.hygiene - 15)
                ev.append(.pooped)
            }
        }

        // Catching a cold.
        if !p.sick {
            var risk = 0.004                                   // per hour
            risk += Double(p.poops) * 0.05
            if p.hygiene < 20 { risk += 0.06 }
            if p.weight > p.idealWeight + 15 { risk += 0.05 }
            if p.hunger <= 0 { risk += 0.04 }
            if p.has("p_shield") { risk *= 0.5 }
            if random() < risk * h {
                p.sick = true
                p.doses = random() < 0.5 ? 1 : 2
                p.health = max(1, p.health - 10)       // a cold shows on the health bar straight away
                ev.append(.gotSick)
            }
        }

        // Health: hurt by neglect, slowly mends when all is well.
        var hurt = 0.0
        if p.sick { hurt += 6 }
        // Starving: about seven hours from full health by day. At night it's gentler, so a whole
        // night with nobody up to feed it (twelve hours at most) leaves it weak but alive.
        if p.hunger <= 0 { hurt += drowsy && night ? 5 : 14 }
        if p.happy <= 0 { hurt += drowsy && night ? 2 : 4 }
        if p.poops >= 3 { hurt += 3 }
        if p.hygiene <= 0 { hurt += 2 }
        if hurt > 0 {
            p.health = max(0, p.health - hurt * h)
        } else {
            p.health = min(100, p.health + 3 * h)
        }

        // Tantrums: a call for attention it doesn't need. Teach calms it; the more discipline, the fewer.
        if !p.asleep && !p.tantrum && p.stage != .baby && p.hunger > 30 && p.happy > 30 {
            let chance = 0.12 * (1 - p.discipline / 110)       // per hour
            if random() < chance * h {
                p.tantrum = true
                ev.append(.tantrum)
            }
        }

        // Calls, and care mistakes for the ones left unanswered for 15 minutes.
        for need in Need.allCases {
            let key = need.rawValue
            if isCalling(p, need, now: now) {
                if let since = p.calls[key] {
                    if now.timeIntervalSince(since) >= 15 * 60 && !p.counted.contains(key) {
                        p.counted.append(key)
                        if need == .tantrum {
                            p.discipline = max(0, p.discipline - 5)
                            p.tantrum = false
                        } else {
                            p.careMistakes += 1
                            ev.append(.mistake)
                        }
                    }
                } else {
                    p.calls[key] = now
                    ev.append(.call(need))
                }
            } else {
                p.calls[key] = nil
                p.counted.removeAll { $0 == key }
            }
        }

        // The end.
        if p.health <= 0 {
            p.alive = false
            p.died = now
            p.cause = p.hunger <= 0 ? .hunger : p.sick ? .sick : p.happy <= 0 ? .sad : .dirty
            ev.append(.died)
        } else if p.stage == .senior && p.sage != true && p.careMistakes == 0
                    && p.lifeDays(now) >= lifespan(mistakes: p.careMistakes, discipline: p.discipline) {
            // Not one care mistake in a whole life: it becomes a Wise Elder and stays a while longer.
            p.sage = true
            ev.append(.sage)
        } else if p.lifeDays(now) >= lifespan(mistakes: p.careMistakes, discipline: p.discipline) + (p.sage == true ? sageDays : 0) {
            // Its time: old age for a senior; too many care mistakes wear out a younger one.
            // (A potion that takes back a mistake buys it time.)
            p.alive = false
            p.died = now
            p.cause = p.stage == .senior ? .age : .dirty
            ev.append(.died)
        }
        return ev
    }

    /// Forgets the calls that were answered (care clears them now, not at the next game minute).
    static func settle(_ p: inout Pet, now: Date) {
        for need in Need.allCases where p.calls[need.rawValue] != nil && !isCalling(p, need, now: now) {
            p.calls[need.rawValue] = nil
            p.counted.removeAll { $0 == need.rawValue }
        }
    }

    static func isCalling(_ p: Pet, _ need: Need, now: Date) -> Bool {
        switch need {
        case .hungry: return p.hunger <= hungryWake && !p.asleep   // no mistake for a call it can't make
        case .bored: return p.happy <= 15 && !p.asleep
        case .dirty: return p.poops >= 2
        case .sick: return p.sick
        case .sleepyLight: return p.asleep && !p.lightsOff && isNight(p.stage, now, zone: p.zone)
        case .tantrum: return p.tantrum
        }
    }

    /// The main thing it needs right now, for the status chip.
    static func status(_ p: Pet, now: Date) -> String {
        guard p.alive else { return "weak" }
        if p.stage == .egg { return "egg_status" }
        if p.sick { return "sick" }
        if p.asleep { return "asleep" }
        if p.isHungry { return "hungry" }
        if p.isDirty { return "dirty" }
        if p.tantrum { return "tantrum" }
        if p.isWeak { return "weak" }
        if p.isLonely(now) { return "lonely" }
        if p.isTired { return "sleepy" }
        if p.isBored { return "sad" }
        return "ok"
    }
}
