import Foundation

/// Why a pet called for you. An unanswered call for 15 minutes is a care mistake.
enum Need: String, Codable, CaseIterable {
    case hungry, bored, dirty, sick, sleepyLight, tantrum
}

/// How a pet's life ended.
enum Cause: String, Codable {
    case hunger, sick, sad, dirty, age
    /// Not a death: you let the pet go to a new home to make room.
    case away
    /// You sent it to the stars to start a new pet.
    case stars
}

/// One pet, and everything about how it's doing. Stats run 0…100; 100 is best.
struct Pet: Codable, Equatable {
    var species: Species
    var stage: Stage = .egg
    var name: String = ""
    var generation: Int = 1

    /// Game time it was laid, hatched and reached its current stage.
    var laid: Date
    var hatched: Date?
    var stageStart: Date

    var hunger: Double = 80        // full
    var happy: Double = 80
    var energy: Double = 100
    var hygiene: Double = 100
    var health: Double = 100
    var discipline: Double = 0
    var weight: Int = 5            // grams

    var poops: Int = 0
    var poopTimer: Double = 0      // minutes since the last poop
    var sick: Bool = false
    var doses: Int = 0             // medicine still needed
    var asleep: Bool = false
    var lightsOff: Bool = false
    var tantrum: Bool = false
    var lastTouched: Date          // the last time you did anything for it

    var careMistakes: Int = 0
    var calls: [String: Date] = [:]     // need → when it started calling
    var counted: [String] = []          // calls already counted as a mistake

    var alive: Bool = true
    var died: Date?
    var cause: Cause?
    var hat: String?
    /// The grown-up look, decided by care when it becomes an adult: 1 star (great care), 2 scruffy (neglected).
    var form: Int?
    /// A Wise Elder: reached the end of its life without a single care mistake (super rare).
    var sage: Bool?
    /// The time zone of whoever owns it (set on the owner's device): its nights are the owner's
    /// nights, on every device that looks after it. Nil: this device's own time zone.
    var zone: String?

    /// Lessons given today (Teach when it's behaving: three a day), and which game day that is.
    var lessons: Int?
    var lessonDay: String?

    /// Powers its owner has bought (Item.charms): each halves one need.
    var powers: [String]?

    func has(_ power: String) -> Bool { powers?.contains(power) ?? false }

    /// Days given back by the fountain of youth (once per pet): its age for growing old is its real
    /// age minus these, so a pet that drinks it as a senior lives a whole second life.
    var youth: Double?

    /// The age that counts towards old age.
    func lifeDays(_ now: Date) -> Double { max(0, ageDays(now) - (youth ?? 0)) }

    /// The fountain works once, on a teen, adult or senior.
    var canDrinkYouth: Bool { alive && youth == nil && (stage == .teen || stage == .adult || stage == .senior) }

    /// How long this one will live if all goes well (days), set when it hatches.
    var lifespan: Double = 18

    init(species: Species, generation: Int, now: Date) {
        self.species = species
        self.generation = generation
        laid = now
        stageStart = now
        lastTouched = now
    }

    // MARK: Reading the pet

    /// Six hours with nobody around makes it lonely.
    /// Every moment in its life moved by `d` (the game clock put back on the real time: the pet
    /// keeps its age, stage and needs, only the clock changes).
    mutating func shift(by d: TimeInterval) {
        laid += d
        hatched = hatched.map { $0 + d }
        stageStart += d
        lastTouched += d
        calls = calls.mapValues { $0 + d }
        died = died.map { $0 + d }
    }

    func isLonely(_ now: Date) -> Bool {
        stage != .egg && !asleep && now.timeIntervalSince(lastTouched) > 6 * 3600
    }

    var isWeak: Bool { health < 35 }
    var isTired: Bool { energy < 25 && !asleep }
    var isDirty: Bool { poops > 0 || hygiene < 35 }
    var isHungry: Bool { hunger < 25 }
    var isBored: Bool { happy < 25 }

    /// Age in days from hatching.
    func ageDays(_ now: Date) -> Double {
        guard let h = hatched else { return 0 }
        return max(0, (died ?? now).timeIntervalSince(h) / 86400)
    }

    /// Ideal weight for its size; far from it makes it ill more often.
    var idealWeight: Int {
        switch stage {
        case .egg, .baby: return 5
        case .child: return 10
        case .teen: return 20
        case .adult: return 30
        case .senior: return 28
        }
    }
}

/// A pet that has gone to the stars, kept in the album.
struct Memory: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var species: Species
    var stage: Stage
    var generation: Int
    var days: Double
    var cause: Cause
    var careMistakes: Int
    var died: Date
    var form: Int?
    var sage: Bool?
}

/// A friend's pet that came to play.
struct Friend: Codable, Identifiable, Equatable {
    var id: String          // their pet's name + species
    var name: String
    var species: Species
    var stage: Stage
    var hat: String?
    var visits: Int
    var lastVisit: Date
    /// Their play-date mailbox, so a visit reaches their phone too.
    var box: String?
}
