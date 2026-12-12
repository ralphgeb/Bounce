import SwiftUI

/// Everything that's saved.
struct SaveData: Codable {
    var pet: Pet
    var coins: Int = 50
    var food: [String: Int] = [:]          // shop food → how many
    var owned: [String] = []               // toys and hats bought
    var album: [Memory] = []
    var friends: [Friend] = []
    var seen: [String] = []                // species ever hatched
    var simNow: Date
    var stepped: Date                      // the game time the rules have been run up to
    var lastReal: Date
    var speed: Double = 1
    var nextSpecies: String?               // TestFlight: the next egg's animal
    var stepsDay: String = ""
    var stepsToday: Int = 0
    var stepsBonus: Int = 0                // TestFlight: pretend steps
    var stepsPaid: Int = 0                 // steps already turned into coins today
    var stepTreats: Int = 0                // 2,000-step treats given today
    var bigWalk = false                    // the 10,000-step boost, today
    var dailyDay: String = ""
    var gamesWon: Int = 0
    var eggsLaid: Int = 1
    /// This pet's story so far (optional so older saves still load).
    var journey: [Moment]?
    /// Arcade: best score per game, and how far you've got in the level games.
    var arcade: [String: Int]?
    var levels: [String: Int]?
    /// The arcade games played today (each once a day without Tama Plus), and which day that is.
    var played: [String]?
    var playedDay: String?
    /// Looking after a pet together (iCloud), and your own pet waiting aside meanwhile.
    var share: PetShare?
    var waiting: Pet?
    /// Energy boxes for the arcade (one per game), the days in a row you've opened the app, and
    /// the day the phone last charged the pet.
    var boxes: Int?
    var streak: Int?
    var chargeDay: String?
    /// The furthest stage each animal has reached (1 baby … 5 senior).
    var reached: [String: Int]?
    /// Steps already turned into coins today, in 5,000-step lots.
    var stepLots: Int?
}

/// One line of a pet's story: "Day 3 · Grew into a teen".
struct Moment: Codable, Identifiable, Equatable {
    var id = UUID()
    var day: Int
    var key: String
    var arg: String = ""
}

/// A short reaction on screen: a face, a little icon above the pet and a word.
struct Reaction: Equatable {
    var mood: Mood
    var icon: String?
    var text: String
    var until: Date
}

enum Overlay: Equatable, Identifiable {
    case hatch
    case evolve(from: Stage, to: Stage)
    case death(Memory)
    case visit(Friend)
    case tutorial

    var id: String {
        switch self {
        case .hatch: return "hatch"
        case .evolve(_, let to): return "evolve" + to.rawValue
        case .death(let m): return "death" + m.id.uuidString
        case .visit(let f): return "visit" + f.id
        case .tutorial: return "tutorial"
        }
    }
}

/// The game: the pet, the clock, coins and the shop, friends and the album. Saves itself.
@MainActor
@Observable
final class Game {
    static let shared = Game()
    private static let key = "tama.save.v1"

    private(set) var data: SaveData
    var overlay: Overlay?
    var reaction: Reaction?
    var toast: String?
    /// A sheet to open (for screenshots).
    var requestedSheet: Sheet?
    /// A game to open straight away in the arcade (demo scenes).
    var requestedArcade: ArcadeGame?
    /// The shop tab to open on (screenshots).
    @ObservationIgnored var requestedShopTab: Int?
    @ObservationIgnored var requestedTutorialPage: Int?
    /// Screenshots: start games straight away, already paid for.
    @ObservationIgnored var demoAutoPay = false
    /// Screenshots: draw the widget in every size.
    var showWidgets = false
    @ObservationIgnored var widgetPetOnly = false
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private var lastPat = Date.distantPast
    @ObservationIgnored private var lastWidgetCheck = Date.distantPast

    /// Looks for widget presses on the next tick (when the app comes back).
    func checkWidget() { lastWidgetCheck = .distantPast }

    var pet: Pet { data.pet }
    var coins: Int { data.coins }
    var simNow: Date { data.simNow }
    var speed: Double { data.speed }

    private init() {
        let now = Date()
        if let raw = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(SaveData.self, from: raw) {
            data = saved
        } else {
            data = SaveData(pet: Pet(species: Self.randomSpecies(lucky: false), generation: 1, now: now), simNow: now, stepped: now, lastReal: now)
        }
        backfillReached()
        tick()
        restoreOverlay()
    }

    // MARK: Time

    /// Runs the game clock up to now (it runs faster in TestFlight when the speed is turned up).
    func tick() {
        let real = Date()
        // Buttons pressed on the widget while the app was closed, placed on the game clock.
        var presses: [WidgetAction] = []
        if real.timeIntervalSince(lastWidgetCheck) > 20 {
            lastWidgetCheck = real
            presses = Shared.takeActions()
        }
        var pending: [(at: Date, action: CareAction)] = presses.map { p in
            (data.simNow.addingTimeInterval(max(0, min(p.at, real).timeIntervalSince(data.lastReal)) * data.speed), p.action)
        }
        let dt = max(0, real.timeIntervalSince(data.lastReal))
        data.lastReal = real
        let target = data.simNow.addingTimeInterval(dt * data.speed)
        data.simNow = target
        // Catch up a minute at a time; a month at most (it's long over by then anyway).
        let limit = 30 * 24 * 60
        var n = 0
        var events: [SimEvent] = []
        syncPowers()
        while data.stepped.addingTimeInterval(60) <= target && n < limit {
            let t = data.stepped.addingTimeInterval(60)
            while let first = pending.first, first.at <= t {
                data.pet.care(first.action, now: first.at)
                pending.removeFirst()
            }
            data.stepped = t
            events += Sim.step(&data.pet, now: t)
            n += 1
        }
        if n >= limit { data.stepped = target }
        for p in pending { data.pet.care(p.action, now: min(p.at, target)) }
        if !presses.isEmpty {
            for p in presses { Stats.shared.tap("widget:" + p.action.rawValue) }
            CoParent.shared.changed()
            save()
        }
        if !events.isEmpty { handle(events, quiet: n > 3) }
        dailyBonus()
        if n > 0 { save() }
    }

    /// `quiet` when catching up on time spent away: only the last thing that happened makes a sound.
    private func handle(_ events: [SimEvent], quiet: Bool = false) {
        if quiet {
            Sound.shared.muted = true
            defer { Sound.shared.muted = false }
            handleAll(events)
            if events.contains(.died) { Sound.shared.play("sad") }
            return
        }
        handleAll(events)
    }

    private func handleAll(_ events: [SimEvent]) {
        for e in events {
            switch e {
            case .hatched:
                reach(pet.species, .baby)
                log("j.hatched", pet.species.rawValue)
                if !data.seen.contains(pet.species.rawValue) { data.seen.append(pet.species.rawValue) }
                Sound.shared.play("hatch")
                overlay = .hatch
            case .evolved(let to):
                let from: Stage = {
                    switch to {
                    case .child: return .baby
                    case .teen: return .child
                    case .adult: return .teen
                    case .senior: return .adult
                    default: return .egg
                    }
                }()
                data.coins += 25
                reach(pet.species, to)
                log("j.evolved", to.rawValue)
                if overlay == nil { overlay = .evolve(from: from, to: to) }
                Sound.shared.play("evolve")
            case .died:
                Sound.shared.play("sad")
                remember()
            case .pooped:
                Sound.shared.play("poop", volume: 0.7)
            case .call:
                Sound.shared.play("call", volume: 0.8, gap: 2)
                if !Sound.shared.muted { Haptics.notify(.warning) }
            case .gotSick:
                log("j.sick")
            case .fellAsleep, .wokeUp, .tantrum, .mistake:
                break
            }
        }
    }

    private func restoreOverlay() {
        if !pet.alive {
            remember()
        } else if pet.stage != .egg && pet.name.isEmpty {
            overlay = .hatch
        } else if !Prefs.shared.tutorialSeen {
            overlay = .tutorial
        }
    }

    /// Puts the pet that died in the album (once) and shows the goodbye.
    private func remember() {
        let p = pet
        let m = Memory(name: p.name.isEmpty ? "?" : p.name, species: p.species, stage: p.stage, generation: p.generation,
                       days: p.ageDays(data.simNow), cause: p.cause ?? .sick, careMistakes: p.careMistakes, died: p.died ?? data.simNow, form: p.form)
        if let last = data.album.last, last.generation == m.generation, last.name == m.name {
            overlay = .death(last)
        } else {
            data.album.append(m)
            overlay = .death(m)
            save()
        }
    }

    func log(_ key: String, _ arg: String = "") {
        var j = data.journey ?? []
        j.append(Moment(day: Int(pet.ageDays(data.simNow)) + 1, key: key, arg: arg))
        data.journey = Array(j.suffix(60))
    }

    /// The story, with words filled in.
    func line(_ m: Moment) -> String {
        switch m.key {
        case "j.hatched": return L.t("j.hatched", Species(rawValue: m.arg).map(L.species) ?? "")
        case "j.evolved": return L.t("j.evolved", Stage(rawValue: m.arg).map(L.stage) ?? "")
        case "j.visit": return L.t("j.visit", m.arg)
        default: return L.t(m.key, m.arg)
        }
    }

    /// Once a day: coins for coming back (more for each day in a row, up to a week), and one
    /// energy box back.
    private func dailyBonus() {
        let now = Date()
        let today = Self.day(now)
        guard data.dailyDay != today else { return }
        let yesterday = Self.day(Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now)
        let streak = data.dailyDay == yesterday ? (data.streak ?? 0) + 1 : 1
        data.dailyDay = today
        data.streak = streak
        let coins = Self.streakCoins(streak)
        data.coins += coins
        addBoxes(1)
        if data.eggsLaid > 1 || streak > 1 || pet.stage != .egg {
            say(L.t("streak_toast", streak, coins))
        }
    }

    static func streakCoins(_ day: Int) -> Int { min(15, 5 + (max(1, day) - 1) * 2) }
    var streak: Int { data.streak ?? 1 }

    // MARK: Energy boxes

    static let maxBoxes = 5
    var boxes: Int { data.boxes ?? Self.maxBoxes }

    func addBoxes(_ n: Int) {
        data.boxes = max(0, min(Self.maxBoxes, boxes + n))
    }

    /// Plugging the phone in gives the pet a charge too: one energy box, once a day.
    func phoneCharging() {
        let today = Self.day(Date())
        guard data.chargeDay != today, pet.alive, pet.stage != .egg else { return }
        data.chargeDay = today
        guard boxes < Self.maxBoxes else { return }
        addBoxes(1)
        react(.happy, "bolt", "charged", seconds: 2.4)
        Sound.shared.play("life_up", volume: 0.7)
        save()
    }

    // MARK: Collection

    /// Notes how far an animal has grown (1 baby … 5 senior).
    private func reach(_ sp: Species, _ st: Stage) {
        guard let i = Self.stageLevel(st) else { return }
        var r = data.reached ?? [:]
        if i > (r[sp.rawValue] ?? 0) {
            r[sp.rawValue] = i
            data.reached = r
        }
    }

    static func stageLevel(_ st: Stage) -> Int? {
        switch st {
        case .egg: return nil
        case .baby: return 1
        case .child: return 2
        case .teen: return 3
        case .adult: return 4
        case .senior: return 5
        }
    }

    func reached(_ sp: Species) -> Int { data.reached?[sp.rawValue] ?? 0 }

    /// Saves from before the collection counted stages: work it out from the album and the pet.
    private func backfillReached() {
        guard data.reached == nil else { return }
        for m in data.album { reach(m.species, m.stage) }
        if pet.stage != .egg { reach(pet.species, pet.stage) }
        for s in data.seen { if let sp = Species(rawValue: s), reached(sp) == 0 { reach(sp, .baby) } }
        if data.reached == nil { data.reached = [:] }
    }

    static func day(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    /// Replaces everything (screenshots, start over).
    func replace(_ d: SaveData) {
        data = d
        save()
    }

    func save() {
        if let raw = try? JSONEncoder().encode(data) {
            UserDefaults.standard.set(raw, forKey: Self.key)
            CloudSave.shared.saved(raw)
        }
        WidgetLink.write(pet: data.pet, simNow: data.simNow, speed: data.speed, reload: false)
    }

    /// The game from iCloud (your other device was the last to play): it takes over here, and the
    /// clock runs on from when that device saved it.
    func adoptCloud(_ s: SaveData) {
        var s = s
        s.speed = data.speed                    // TestFlight's clock speed stays per device
        data = s
        overlay = nil
        tick()
        if let raw = try? JSONEncoder().encode(data) { UserDefaults.standard.set(raw, forKey: Self.key) }
        WidgetLink.write(pet: data.pet, simNow: data.simNow, speed: data.speed, reload: true)
        restoreOverlay()
    }

    // MARK: Eggs

    static func randomSpecies(lucky: Bool) -> Species {
        let odds = lucky ? 50 : 1000
        if Int.random(in: 0..<odds) == 0 { return .unicorn }
        return Species.common.randomElement() ?? .cat
    }

    static var unicornOdds: Int { 1000 }

    /// After a goodbye: a new egg, one generation on.
    func newEgg() {
        Stats.shared.tap("new_egg")
        let gen = pet.generation + 1
        // The lucky clover is used up by the next egg: a unicorn is 20 times as likely.
        let lucky = owns("clover")
        if lucky { data.owned.removeAll { $0 == "clover" } }
        var sp = Self.randomSpecies(lucky: lucky)
        if let forced = data.nextSpecies.flatMap(Species.init(rawValue:)) { sp = forced }
        data.pet = Pet(species: sp, generation: gen, now: data.simNow)
        syncPowers()
        data.eggsLaid += 1
        data.journey = []
        overlay = nil
        save()
        CoParent.shared.changed()
    }

    func name(_ n: String) {
        let clean = String(n.trimmingCharacters(in: .whitespacesAndNewlines).prefix(10))
        data.pet.name = clean.isEmpty ? L.species(pet.species) : clean
        overlay = nil
        if !Prefs.shared.tutorialSeen { overlay = .tutorial }
        log("j.named", data.pet.name)
        // Ask for notifications now that there's someone to call you (only the first time it matters).
        if Prefs.shared.notifications && UserDefaults.standard.string(forKey: "demo") == nil {
            Task { _ = await Notify.ask() }
        }
        save()
    }

    /// Tapping the egg warms it: it hatches a little sooner.
    func warmEgg() {
        guard pet.stage == .egg else { return }
        data.pet.stageStart = data.pet.stageStart.addingTimeInterval(-3)
        Haptics.tap(.soft)
        Sound.shared.play("tap", volume: 0.5)
        let now = data.simNow
        if now.timeIntervalSince(pet.stageStart) >= Sim.duration(.egg) {
            handle(Sim.step(&data.pet, now: now))
            save()
        }
    }

    // MARK: Care

    private func react(_ mood: Mood, _ icon: String?, _ key: String, seconds: Double = 1.8) {
        reaction = Reaction(mood: mood, icon: icon, text: L.t(key), until: Date().addingTimeInterval(seconds))
    }

    private func touched() {
        data.pet.lastTouched = data.simNow
        CoParent.shared.changed()
    }

    private var canAct: Bool { pet.alive && pet.stage != .egg }

    /// Sleeping pets can't do much: most buttons just say "shh".
    private func awake() -> Bool {
        if pet.asleep {
            react(.sleep, "z", "sleeping_now")
            Sound.shared.play("nope", volume: 0.6)
            return false
        }
        return true
    }

    func feedMeal() {
        Stats.shared.tap("meal")
        guard canAct, awake() else { return }
        if pet.hunger >= 95 {
            react(.sad, nil, "full")
            Sound.shared.play("nope")
            return
        }
        data.pet.hunger = min(100, pet.hunger + 25)
        data.pet.weight += 1
        touched()
        react(.eat, "onigiri", "yum")
        Sound.shared.play("eat")
        Haptics.tap(.light)
        save()
    }

    func feedSnack() {
        Stats.shared.tap("snack")
        guard canAct, awake() else { return }
        data.pet.happy = min(100, pet.happy + 20)
        data.pet.hunger = min(100, pet.hunger + 5)
        data.pet.weight += 2
        if pet.weight > pet.idealWeight + 15 && !pet.sick && Double.random(in: 0..<1) < 0.25 {
            data.pet.sick = true
            data.pet.doses = 1
            data.pet.health = max(1, pet.health - 10)
        }
        touched()
        react(.eat, "cake", "yum")
        Sound.shared.play("eat")
        Haptics.tap(.light)
        save()
    }

    func feed(_ item: Item) {
        Stats.shared.tap("food:" + item.id)
        guard canAct, awake(), (data.food[item.id] ?? 0) > 0 else { return }
        data.food[item.id, default: 0] -= 1
        data.pet.hunger = min(100, pet.hunger + item.hunger)
        data.pet.happy = min(100, pet.happy + item.happy)
        data.pet.health = min(100, pet.health + item.health)
        data.pet.weight += item.grams
        if item.boxes > 0 { addBoxes(item.boxes) }
        touched()
        react(.eat, item.icon, "yum")
        Sound.shared.play("eat")
        Haptics.tap(.light)
        save()
    }

    func clean() {
        Stats.shared.tap("clean")
        guard canAct else { return }
        if pet.poops == 0 && pet.hygiene > 80 {
            react(.idle, nil, "no_need", seconds: 1.2)
            return
        }
        data.pet.poops = 0
        data.pet.hygiene = 100
        touched()
        react(.happy, "sparkle", "sparkly")
        Sound.shared.play("clean")
        Haptics.tap(.medium)
        save()
    }

    func medicine() {
        Stats.shared.tap("medicine")
        guard canAct else { return }
        guard pet.sick else {
            react(.sad, "pill", "not_sick")
            Sound.shared.play("nope")
            return
        }
        data.pet.doses -= 1
        if pet.doses <= 0 {
            data.pet.sick = false
            data.pet.doses = 0
            log("j.cured")
        }
        data.pet.health = min(100, pet.health + 10)
        touched()
        react(pet.sick ? .sick : .happy, "pill", "better")
        Sound.shared.play("medicine")
        Haptics.tap(.light)
        save()
    }

    func toggleLight() {
        Stats.shared.tap(pet.lightsOff ? "light_on" : "light_off")
        guard canAct else { return }
        data.pet.lightsOff.toggle()
        if pet.lightsOff && !pet.asleep && pet.energy < 60 {
            data.pet.asleep = true      // a nap
        } else if !pet.lightsOff && pet.asleep && !Sim.isNight(pet.stage, data.simNow) && pet.energy > 70 {
            data.pet.asleep = false
        }
        CoParent.shared.changed()
        Sound.shared.play("light", volume: 0.7)
        Haptics.tap(.rigid)
        say(L.t(pet.lightsOff ? "lights_off" : "lights_on"))
        save()
    }

    func scold() {
        Stats.shared.tap("scold")
        guard canAct, awake() else { return }
        if pet.tantrum {
            data.pet.tantrum = false
            data.pet.discipline = min(100, pet.discipline + 25)
            CoParent.shared.changed()
            react(.idle, nil, "good_tama")
            Sound.shared.play("scold")
        } else {
            data.pet.happy = max(0, pet.happy - 15)
            CoParent.shared.changed()
            react(.sad, nil, "why")
            Sound.shared.play("nope")
        }
        Haptics.tap(.heavy)
        save()
    }

    /// A stroke on the head: company, a little happiness.
    func pat() {
        Stats.shared.tap("pat")
        guard canAct else { return }
        if pet.asleep { return }
        // A stroke cheers it up a little, once every half a minute or so (no endless tapping).
        if Date().timeIntervalSince(lastPat) > 30 { data.pet.happy = min(100, pet.happy + 4) }
        lastPat = Date()
        touched()
        react(.happy, "heart", "pet_happy", seconds: 1.2)
        Sound.shared.play("pat", volume: 0.7, gap: 0.3)
        Haptics.tap(.soft)
        save()
    }

    /// Plays with a toy instead of the guessing game.
    func playToy(_ id: String) {
        Stats.shared.tap("toy:" + id)
        guard canAct, awake(), let toy = Item.find(id) else { return }
        guard pet.energy >= 10 else { react(.sad, nil, "too_tired"); return }
        data.pet.happy = min(100, pet.happy + toy.fun)
        data.pet.energy = max(0, pet.energy - toy.tiring)
        if toy.tiring >= 10 { data.pet.weight = max(pet.idealWeight - 5, pet.weight - 1) }
        touched()
        react(.happy, id == "musicbox" ? "note" : id, "pet_happy")
        Sound.shared.play(id == "musicbox" ? "music" : "win")
        save()
    }

    var canPlay: Bool { canAct && !pet.asleep }

    /// The guessing game's result: 3 or more of 5 wins.
    func finishGame(score: Int) {
        guard canAct else { return }
        let won = score >= 3
        data.pet.happy = min(100, pet.happy + (won ? 35 : 15))
        data.pet.energy = max(0, pet.energy - 10)
        data.pet.weight = max(pet.idealWeight - 5, pet.weight - 1)
        if won { data.gamesWon += 1 }
        touched()
        save()
    }

    // MARK: Arcade

    enum Entry { case ok, asleep, playedToday, noEnergy, noCoins }

    /// Whether a game was already played today (each game once a day, unless you have Tama Plus).
    func playedToday(_ g: ArcadeGame) -> Bool {
        data.playedDay == Self.day(Date()) && (data.played ?? []).contains(g.rawValue)
    }

    /// Whether a game can start: the pet awake, today's go (or Tama Plus), an energy box, and the fee.
    func entry(_ g: ArcadeGame) -> Entry {
        if !canPlay { return .asleep }
        if playedToday(g) && !Plus.shared.active { return .playedToday }
        if boxes < 1 { return .noEnergy }
        if coins < g.fee { return .noCoins }
        return .ok
    }

    /// Pays to play: the fee (half the prize) and one energy box.
    @discardableResult
    func enterArcade(_ g: ArcadeGame) -> Bool {
        Stats.shared.tap("game:" + g.rawValue)
        guard entry(g) == .ok else { return false }
        data.coins -= g.fee
        addBoxes(-1)
        let today = Self.day(Date())
        if data.playedDay != today { data.playedDay = today; data.played = [] }
        if !(data.played ?? []).contains(g.rawValue) { data.played = (data.played ?? []) + [g.rawValue] }
        Sound.shared.play("coin", volume: 0.6)
        save()
        return true
    }

    /// Buys vitamins or electrolytes and gives them straight away (from the arcade, when out of energy).
    /// The fountain of youth: bought and drunk at once. The pet becomes a child again (as if it had
    /// just grown out of being a baby), keeps its name, care record and hat, and starts a new life.
    func drinkYouth() {
        Stats.shared.tap("youth")
        guard pet.canDrinkYouth, let item = Item.find("p_youth"), data.coins >= item.price else {
            if !pet.canDrinkYouth { say(L.t("youth_no")) } else { say(L.t("not_enough")); Sound.shared.play("nope") }
            return
        }
        data.coins -= item.price
        let now = data.simNow
        let was = pet.stage
        data.pet.youth = max(0, pet.ageDays(now) - Sim.duration(.baby) / 86400)
        data.pet.stage = .child
        data.pet.stageStart = now
        data.pet.form = nil
        data.pet.lifespan = 18
        data.pet.weight = data.pet.idealWeight
        data.pet.health = 100
        data.pet.happy = min(100, pet.happy + 30)
        data.pet.energy = 100
        log("j.youth")
        Sound.shared.play("evolve")
        Haptics.notify(.success)
        overlay = .evolve(from: was, to: .child)
        touched()
        save()
        CoParent.shared.changed()
    }

    func buyAndUse(_ id: String) {
        Stats.shared.tap("buy_use:" + id)
        guard let item = Item.find(id), buy(item) else { return }
        data.food[id, default: 0] -= 1
        addBoxes(item.boxes)
        data.pet.health = min(100, pet.health + item.health)
        data.pet.hunger = min(100, pet.hunger + item.hunger)
        Sound.shared.play("life_up", volume: 0.7)
        save()
    }

    /// A finished arcade game: a happier, slightly lighter pet; the prize for a win, plus any coins
    /// picked up along the way; and the best score kept.
    @discardableResult
    func finishArcade(_ id: String, won: Bool, score: Int, picked: Int = 0) -> (coins: Int, best: Bool) {
        Stats.shared.tap((won ? "won:" : "lost:") + id)
        guard canAct else { return (0, false) }
        data.pet.happy = min(100, pet.happy + (won ? 30 : 12))
        data.pet.weight = max(pet.idealWeight - 5, pet.weight - 1)
        var coins = picked
        if won {
            coins += ArcadeGame(rawValue: id)?.prize ?? 0
            data.gamesWon += 1
        }
        data.coins += coins
        var bests = data.arcade ?? [:]
        let isBest = score > 0 && score > (bests[id] ?? 0)
        if isBest {
            bests[id] = score
            data.arcade = bests
        }
        touched()
        save()
        return (coins, isBest)
    }

    func arcadeBest(_ id: String) -> Int { data.arcade?[id] ?? 0 }

    // MARK: Shop

    func count(_ id: String) -> Int { data.food[id] ?? 0 }
    func owns(_ id: String) -> Bool { data.owned.contains(id) }

    @discardableResult
    func buy(_ item: Item) -> Bool {
        Stats.shared.tap("buy:" + item.id)
        guard data.coins >= item.price else {
            say(L.t("not_enough"))
            Sound.shared.play("nope")
            return false
        }
        data.coins -= item.price
        if item.kind == .food {
            data.food[item.id, default: 0] += 1
        } else if !data.owned.contains(item.id) {
            data.owned.append(item.id)
        }
        if item.kind == .power { syncPowers(); CoParent.shared.changed() }
        Sound.shared.play("coin")
        Haptics.tap(.light)
        save()
        return true
    }

    func wear(_ hat: String?) {
        Stats.shared.tap("wear:" + (hat ?? "none"))
        data.pet.hat = hat
        Sound.shared.play("tap")
        save()
    }

    /// The longest life so far, in days.
    var bestDays: Double { data.album.map(\.days).max() ?? 0 }

    var toys: [String] { Item.all.filter { $0.kind == .toy && owns($0.id) }.map(\.id) }

    /// The pet carries the powers you own, so the widget's clock knows them too.
    func syncPowers() {
        let mine = Item.charms.filter { owns($0) }
        let now: [String]? = mine.isEmpty ? nil : mine
        if data.pet.powers != now { data.pet.powers = now }
    }
    var foods: [Item] { Item.all.filter { $0.kind == .food && count($0.id) > 0 } }

    // MARK: Walks

    var stepsToday: Int { data.stepsToday + data.stepsBonus }

    /// Turns today's steps into treats: 10 coins for every 5,000 (40 a day at most), a happy,
    /// lighter pet every 2,000, and a health boost at 10,000. Walking together counts as company.
    func updateSteps() async {
        let today = Self.day(Date())
        if data.stepsDay != today {
            data.stepsDay = today
            data.stepsToday = 0
            data.stepsBonus = 0
            data.stepsPaid = 0
            data.stepLots = 0
            data.stepTreats = 0
            data.bigWalk = false
        }
        if let s = await Steps.today() { data.stepsToday = s }
        applySteps()
    }

    private func applySteps() {
        let steps = stepsToday
        let lots = min(steps, Self.stepCap) / Self.stepLot
        let newLots = lots - (data.stepLots ?? 0)
        if newLots > 0 {
            data.coins += newLots * Self.lotCoins
            data.stepLots = lots
            say(L.t("steps_paid", newLots * Self.lotCoins))
            Sound.shared.play("coin", volume: 0.7)
        }
        guard canAct else { save(); return }
        let treats = steps / 2000
        if treats > data.stepTreats {
            let n = treats - data.stepTreats
            data.stepTreats = treats
            data.pet.happy = min(100, pet.happy + Double(15 * n))
            data.pet.weight = max(pet.idealWeight - 5, pet.weight - n)
            touched()
            react(.happy, "steps", "walk")
            Sound.shared.play("win", volume: 0.7)
        }
        if steps >= 10_000 && !data.bigWalk {
            data.bigWalk = true
            data.pet.health = min(100, pet.health + 25)
        log("j.walk")
            data.pet.energy = min(100, pet.energy + 20)
        }
        save()
    }

    var nextStepTreat: Int { (stepsToday / 2000 + 1) * 2000 }

    static let stepLot = 5000
    static let lotCoins = 10
    static let stepCap = 20_000
    var nextStepCoins: Int { (stepsToday / Self.stepLot + 1) * Self.stepLot }

    // MARK: Friends

    /// A short, readable card for this pet: kibi://Uni/unicorn/child (and the hat, if it wears one).
    /// That's all a friend's Kibi needs to show it visiting; nothing about you.
    var inviteCode: String {
        let name = pet.name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "Kibi"
        var parts = [name, pet.species.rawValue, pet.stage.rawValue]
        if let h = pet.hat { parts.append(h.replacingOccurrences(of: "hat_", with: "")) }
        return parts.joined(separator: "/")
    }

    var inviteURL: URL { URL(string: "kibi://\(inviteCode)") ?? URL(string: "kibi://")! }

    /// Reads a friend's card: kibi://Name/animal/stage[/hat], anywhere in a message, or an older
    /// tama://visit?d= code. Nil if it can't be read.
    static func readCard(_ text: String) -> (name: String, species: Species, stage: Stage?, hat: String?)? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let r = t.range(of: "kibi://", options: .caseInsensitive) {
            var rest = String(t[r.upperBound...])
            if let end = rest.firstIndex(where: { $0.isWhitespace || $0 == "\"" || $0 == "'" }) { rest = String(rest[..<end]) }
            let bits = rest.split(separator: "/").map { String($0).removingPercentEncoding ?? String($0) }
            guard bits.count >= 2, !bits[0].isEmpty, let sp = Species(rawValue: bits[1].lowercased()) else { return nil }
            let stage = bits.count > 2 ? Stage(rawValue: bits[2].lowercased()) : nil
            let hat = bits.count > 3 && !bits[3].isEmpty ? "hat_" + bits[3].lowercased() : nil
            return (bits[0], sp, stage, hat)
        }
        var code = t
        if let r = code.range(of: "?d=") { code = String(code[r.upperBound...]) }
        if let space = code.firstIndex(where: { $0.isWhitespace }) { code = String(code[..<space]) }
        var b64 = code.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        guard let raw = Data(base64Encoded: b64),
              let card = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              let name = card["n"] as? String, !name.isEmpty,
              let sp = (card["s"] as? String).flatMap(Species.init(rawValue:)) else { return nil }
        let hat = (card["h"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return (name, sp, (card["t"] as? String).flatMap(Stage.init(rawValue:)), hat)
    }

    /// Opens a friend's card. False if it can't be read.
    @discardableResult
    func visit(from text: String) -> Bool {
        Stats.shared.tap("play_date")
        guard let card = Self.readCard(text) else { return false }
        let name = String(card.name.prefix(24))
        let sp = card.species
        let stage = card.stage ?? .child
        let hat: String? = card.hat.flatMap { h in Item.all.contains(where: { $0.id == h }) ? h : nil }
        let id = name + "·" + sp.rawValue
        var f = data.friends.first(where: { $0.id == id }) ?? Friend(id: id, name: name, species: sp, stage: stage, hat: hat, visits: 0, lastVisit: .distantPast)
        let firstToday = Self.day(f.lastVisit) != Self.day(Date())
        f.visits += 1
        f.lastVisit = Date()
        f.stage = stage
        f.hat = hat
        data.friends.removeAll { $0.id == id }
        data.friends.insert(f, at: 0)
        if canAct {
            data.pet.happy = min(100, pet.happy + 40)
            touched()
        }
        if firstToday { data.coins += 5 }
        log("j.visit", name)
        overlay = .visit(f)
        Sound.shared.play("win")
        save()
        return true
    }

    // MARK: Looking after one pet together

    func setShare(_ s: PetShare?) {
        data.share = s
        save()
    }

    /// Joins a friend's pet: yours waits aside (its clock stops) until you leave.
    func joinShared(_ p: Pet, simNow: Date, stepped: Date, real: Date, share: PetShare) {
        if data.share == nil { data.waiting = data.pet }
        data.share = share
        adoptShared(p, simNow: simNow, stepped: stepped, real: real)
        log("j.joined", p.name)
    }

    /// The other phone's pet, with the clock run on from when they saved it.
    func adoptShared(_ p: Pet, simNow: Date, stepped: Date, real: Date) {
        data.pet = p
        data.simNow = simNow
        data.stepped = min(stepped, simNow)
        data.lastReal = min(real, Date())
        tick()
        save()
    }

    /// Stops sharing. If you'd joined someone, your own pet comes back, just as you left it.
    func leaveShared() {
        let wasMine = data.share?.mine ?? true
        data.share = nil
        if !wasMine, let own = data.waiting {
            data.pet = own
            data.stepped = data.simNow
            data.pet.lastTouched = data.simNow
        }
        data.waiting = nil
        save()
    }

    // MARK: Messages

    func say(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            if !Task.isCancelled { self.toast = nil }
        }
    }

    func finishTutorial() {
        Stats.shared.tap("tutorial_done")
        Prefs.shared.tutorialSeen = true
        overlay = nil
    }

    // MARK: TestFlight tools

    func setSpeed(_ s: Double) {
        tick()
        data.speed = s
        save()
    }

    func setNextSpecies(_ s: Species?) {
        data.nextSpecies = s?.rawValue
        if pet.stage == .egg, let s { data.pet.species = s }
        save()
    }

    var nextSpecies: Species? { data.nextSpecies.flatMap(Species.init(rawValue:)) }

    func growNow() {
        guard pet.alive else { return }
        if pet.stage == .egg {
            data.pet.stageStart = data.simNow.addingTimeInterval(-Sim.duration(.egg))
        } else if pet.stage == .senior {
            data.pet.lifespan = pet.lifeDays(data.simNow)
        } else {
            data.pet.stageStart = data.simNow.addingTimeInterval(-Sim.duration(pet.stage))
        }
        let now = data.simNow
        let events = Sim.step(&data.pet, now: now)
        handle(events)
        save()
    }

    func debug(_ what: String) {
        guard pet.alive, pet.stage != .egg else { return }
        switch what {
        case "hungry": data.pet.hunger = 10
        case "dirty": data.pet.poops = min(4, pet.poops + 2); data.pet.hygiene = 30
        case "sick": data.pet.sick = true; data.pet.doses = 2
        case "tantrum": data.pet.tantrum = true; data.pet.asleep = false
        case "sleepy": data.pet.energy = 5
        case "lonely": data.pet.lastTouched = data.simNow.addingTimeInterval(-7 * 3600)
        case "bored": data.pet.happy = 10
        default: break
        }
        save()
    }

    func addCoins(_ n: Int) { data.coins += n; save() }

    func addSteps(_ n: Int) {
        data.stepsBonus += n
        applySteps()
    }

    func kill() {
        guard pet.alive else { return }
        data.pet.alive = false
        data.pet.died = data.simNow
        data.pet.cause = pet.stage == .senior ? .age : .sick
        remember()
    }

    /// Settings › Delete all my data: everything this app keeps about you goes, here and online
    /// (the shared pet is stopped, the stats worker deletes this phone's rows, the widget's copy is
    /// wiped), and the app starts again like a fresh install. Purchases stay with Apple.
    func eraseAll() async -> Bool {
        if data.share != nil { await CoParent.shared.leave() }
        CloudSave.shared.erase()
        let online = await Stats.shared.forget()
        Shared.eraseAll()
        Notify.clear()
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        Prefs.shared.resetAll()
        let now = Date()
        data = SaveData(pet: Pet(species: Self.randomSpecies(lucky: false), generation: 1, now: now), simNow: now, stepped: now, lastReal: now)
        save()
        WidgetLink.write(pet: data.pet, simNow: data.simNow, speed: data.speed, reload: true)
        overlay = .tutorial
        Stats.shared.began()
        return online
    }

    /// Wipes everything, like a first launch.
    func startOver() {
        let now = Date()
        var fresh = SaveData(pet: Pet(species: Self.randomSpecies(lucky: false), generation: 1, now: now), simNow: now, stepped: now, lastReal: now)
        fresh.speed = data.speed
        fresh.nextSpecies = data.nextSpecies
        if let s = fresh.nextSpecies.flatMap(Species.init(rawValue:)) { fresh.pet.species = s }
        data = fresh
        Prefs.shared.tutorialSeen = false
        overlay = .tutorial
        save()
    }
}
