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
    var waiting: Pet?            // (older saves: your pet while you looked after a friend's; now a tab)
    /// Your other pets (tabs): shared pets you joined next to your own. The current one is `pet`.
    var others: [PetSlot]?
    /// Energy boxes for the arcade (one per game), the days in a row you've opened the app, and
    /// the day the phone last charged the pet.
    var boxes: Int?
    var streak: Int?
    var chargeDay: String?
    /// The furthest stage each animal has reached (1 baby … 5 senior).
    var reached: [String: Int]?
    /// Steps already turned into coins today, in 5,000-step lots.
    var stepLots: Int?
    /// Who looked after each pet and how (pet key → person → deed → times), for the album.
    var helped: [String: [String: [String: Int]]]?
}

/// A pet that isn't on screen: its clock is where it was left (it catches up when you switch back),
/// its iCloud share if it's looked after together, and its story.
struct PetSlot: Codable, Identifiable, Equatable {
    var id = UUID()
    var pet: Pet
    var stepped: Date
    var share: PetShare?
    var journey: [Moment]?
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
    /// A play date: `came` when the friend scanned your code (they came over), not you theirs.
    case visit(Friend, came: Bool = false)
    case tutorial
    /// What friends did for a shared pet while you were away.
    case away(AwayReport)
    /// The pet became a Wise Elder (or a TestFlight preview of it).
    case sage

    var id: String {
        switch self {
        case .hatch: return "hatch"
        case .evolve(_, let to): return "evolve" + to.rawValue
        case .death(let m): return "death" + m.id.uuidString
        case .visit(let f, _): return "visit" + f.id
        case .tutorial: return "tutorial"
        case .away(let r): return "away" + r.id.uuidString
        case .sage: return "sage"
        }
    }
}

/// Who did what for a shared pet while you were away.
struct AwayLine: Equatable, Identifiable {
    var name: String
    var deeds: [String: Int]          // what → how many times
    var id: String { name }
}

struct AwayReport: Equatable {
    var id = UUID()
    var pet: String
    var since: Date
    var lines: [AwayLine]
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
        migrateWaiting()
        // Catching up on the time away saves, updates the widget and may tell iCloud, and all of
        // those reach for Game.shared, which doesn't exist until this init returns. Doing it here
        // crashed Kibi whenever it was opened after iOS had closed it (a few idle minutes): run it
        // straight after instead.
        DispatchQueue.main.async { Game.shared.boot() }
    }

    @ObservationIgnored private var booted = false

    /// The first catch-up after launch (see init).
    func boot() {
        guard !booted else { return }
        booted = true
        tick()
        restoreOverlay()
    }

    // MARK: Time

    /// Runs the game clock up to now (it runs faster in TestFlight when the speed is turned up).
    func tick() {
        let real = Date()
        // Buttons pressed on the widget while the app was closed, placed on the game clock.
        var presses: [WidgetAction] = []
        if real.timeIntervalSince(lastWidgetCheck) > 3 {
            lastWidgetCheck = real
            presses = Shared.takeActions()
        }
        // Each press goes to the pet whose widget it was (the one on screen, or one in a tab).
        let here = data.pet.widgetKey
        // At the game moment the widget gave it (the widget ran the pet there with these same rules);
        // older presses carry only the real time, placed on the game clock from there.
        func when(_ p: WidgetAction) -> Date {
            p.sim ?? data.simNow.addingTimeInterval(max(0, min(p.at, real).timeIntervalSince(data.lastReal)) * data.speed)
        }
        let keys = Set(others.map { $0.pet.widgetKey })
        func away(_ p: WidgetAction) -> Bool { p.pet.map { $0 != here && keys.contains($0) } ?? false }
        let elsewhere = presses.filter(away)
        let pending: [(at: Date, action: CareAction)] = presses.filter { !away($0) }.map { (when($0), $0.action) }
        let pendingOthers: [(at: Date, action: CareAction, pet: String)] = elsewhere.map { (when($0), $0.action, $0.pet ?? "") }
        let dt = max(0, real.timeIntervalSince(data.lastReal))
        data.lastReal = real
        var target = data.simNow.addingTimeInterval(dt * data.speed)
        // At normal speed the pet lives on your clock, in your time zone: night is your night.
        // A clock that drifted (TestFlight's fast speed turned back down, a save from another
        // device) is put back on the real time.
        if data.speed == 1 && abs(target.timeIntervalSince(real)) > 120 && UserDefaults.standard.string(forKey: "demo") == nil {
            // Ahead: everything that happened on the fast clock moves back with it, so the pets
            // keep their ages and stages. Behind: the missing time is simply caught up below.
            let ahead = target.timeIntervalSince(real)
            if ahead > 0 {
                data.pet.shift(by: -ahead)
                data.stepped = data.stepped.addingTimeInterval(-ahead)
                if var o = data.others {
                    for i in o.indices { o[i].pet.shift(by: -ahead); o[i].stepped = o[i].stepped.addingTimeInterval(-ahead) }
                    data.others = o
                }
            }
            target = real
        }
        data.simNow = target
        // A clock that ran ahead (a synced or shared save) would stop the rules: bring it back.
        if data.stepped > target { data.stepped = target }
        // Catch up a minute at a time; a month at most (it's long over by then anyway).
        let limit = 30 * 24 * 60
        syncPowers()
        // Pets that are yours live on your clock; a friend's pet keeps the zone its owner gave it.
        let zoneHere = TimeZone.current.identifier
        if (data.share?.mine ?? true) && data.pet.zone != zoneHere { data.pet.zone = zoneHere }
        if var o = data.others {
            var moved = false
            for i in o.indices where (o[i].share?.mine ?? true) && o[i].pet.zone != zoneHere { o[i].pet.zone = zoneHere; moved = true }
            if moved { data.others = o }
        }
        // The same run of minutes the widget makes (Sim.run), so both come out the same.
        let from = data.stepped
        var took = 0
        var onScreen = data.pet, stepped = data.stepped
        var deeds: [CareAction] = []
        let events = Sim.run(&onScreen, stepped: &stepped, to: target, presses: pending.sorted { $0.at < $1.at }, limit: limit) {
            took += 1
            deeds.append($0)
        }
        data.pet = onScreen
        data.stepped = stepped
        for a in deeds { widgetDeed(a) }
        let n = Int(max(0, data.stepped.timeIntervalSince(from)) / 60)
        // Every press here was one the widget's pet took. One the app's pet can't take means the two
        // had drifted apart: counted, and spelled out in TestFlight so it can be reported.
        if took < pending.count {
            Stats.shared.tap("widget_mismatch")
            if Distribution.isTestFlight {
                let f = DateFormatter()
                f.dateFormat = "HH:mm"
                let gone = data.pet.died.map { " · died " + f.string(from: $0) } ?? ""
                say("Widget ≠ app: \(pending.count - took) widget press(es) not taken\(gone)")
            }
        }
        // Your pets in the other tabs live on too (quietly: you hear from the one on screen). Their
        // widget presses go in at the minute they happened, as for the pet on screen: a meal given
        // on the widget while you were away keeps it alive here too.
        if var list = data.others,
           !pendingOthers.isEmpty || list.contains(where: { $0.stepped.addingTimeInterval(60) <= target || $0.stepped > target }) {
            for i in list.indices {
                if list[i].stepped > target { list[i].stepped = target }
                let mine = pendingOthers.filter { $0.pet == list[i].pet.widgetKey }.map { (at: $0.at, action: $0.action) }.sorted { $0.at < $1.at }
                var p = list[i].pet, at = list[i].stepped
                Sim.run(&p, stepped: &at, to: target, presses: mine, limit: limit)
                list[i].pet = p
                list[i].stepped = at
            }
            data.others = list
        }
        if !presses.isEmpty {
            for p in presses { Stats.shared.tap("widget:" + p.action.rawValue) }
            CoParent.shared.changed()
            save()
            // The widget now matches the game again: redraw it from here.
            WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: data.share != nil)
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
            case .sage:
                log("j.sage")
                Stats.shared.tap("sage")
                GameCenter.shared.reportSage()
                Sound.shared.play("evolve")
                overlay = .sage
            case .wokeUp where pet.hunger <= Sim.hungryWake && Sim.isNight(pet.stage, data.simNow, zone: pet.zone):
                say(L.t("woke_hungry", pet.name.isEmpty ? L.t("st.egg") : pet.name))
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
        } else if !Prefs.shared.tutorialSeen && Prefs.shared.onboarded {
            overlay = .tutorial
        }
    }

    /// Puts the pet that died in the album (once) and shows the goodbye.
    private func remember() {
        let p = pet
        let m = Memory(name: p.name.isEmpty ? "?" : p.name, species: p.species, stage: p.stage, generation: p.generation,
                       days: p.ageDays(data.simNow), cause: p.cause ?? .sick, careMistakes: p.careMistakes, died: p.died ?? data.simNow, form: p.form,
                       sage: p.sage)
        GameCenter.shared.reportLife(days: m.days)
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
            // The iCloud copy never carries the step count (it comes from Health, which Apple
            // doesn't allow in iCloud, and the permission says steps stay on this iPhone).
            var cloud = data
            cloud.stepsToday = 0
            cloud.stepsBonus = 0
            if let c = try? JSONEncoder().encode(cloud) { CloudSave.shared.saved(c) }
        }
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: false, others: widgetOthers, shared: data.share != nil)
    }

    /// The game from iCloud (your other device was the last to play): it takes over here, and the
    /// clock runs on from when that device saved it.
    func adoptCloud(_ s: SaveData) {
        var s = s
        s.speed = data.speed                    // TestFlight's clock speed stays per device
        s.stepsToday = data.stepsToday          // steps are this phone's own (never in iCloud)
        s.stepsBonus = data.stepsBonus
        data = s
        overlay = nil
        tick()
        if let raw = try? JSONEncoder().encode(data) { UserDefaults.standard.set(raw, forKey: Self.key) }
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: data.share != nil)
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
        // The tour at first launch already showed the ropes: no second tutorial when it hatches.
        if !Prefs.shared.tutorialSeen && Prefs.shared.onboarded { overlay = .tutorial }
        log("j.named", data.pet.name)
        // Ask for notifications now that there's someone to call you (only the first time it matters).
        if Prefs.shared.notifications && UserDefaults.standard.string(forKey: "demo") == nil {
            Task { _ = await Notify.ask() }
        }
        CoParent.shared.changed()   // on the friends' and your other devices at once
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
            CoParent.shared.changed()   // on the friends' and your other devices at once
            save()
        }
    }

    // MARK: Care

    private func react(_ mood: Mood, _ icon: String?, _ key: String, seconds: Double = 1.8) {
        reaction = Reaction(mood: mood, icon: icon, text: L.t(key), until: Date().addingTimeInterval(seconds))
    }

    private func touched() {
        data.pet.lastTouched = data.simNow
        Sim.settle(&data.pet, now: data.simNow)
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
        CoParent.shared.note("fed")
        Sound.shared.play("eat")
        Haptics.tap(.light)
        CoParent.shared.changed()   // on the friends' and your other devices at once
        save()
    }

    func feedSnack() {
        Stats.shared.tap("snack")
        guard canAct, awake() else { return }
        if pet.tantrum {
            data.pet.spoil()
            say(L.t("spoiled_toast", Int(Pet.spoilPoints)))
        }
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
        CoParent.shared.note("snack")
        Sound.shared.play("eat")
        Haptics.tap(.light)
        CoParent.shared.changed()   // on the friends' and your other devices at once
        save()
    }

    func feed(_ item: Item) {
        Stats.shared.tap("food:" + item.id)
        guard canAct, awake(), (data.food[item.id] ?? 0) > 0 else { return }
        data.food[item.id, default: 0] -= 1
        if pet.tantrum && item.hunger < 15 {
            // A sweet treat during a tantrum: spoiling.
            data.pet.spoil()
            say(L.t("spoiled_toast", Int(Pet.spoilPoints)))
        }
        data.pet.hunger = min(100, pet.hunger + item.hunger)
        data.pet.happy = min(100, pet.happy + item.happy)
        data.pet.health = min(100, pet.health + item.health)
        data.pet.weight += item.grams
        if item.boxes > 0 { addBoxes(item.boxes) }
        touched()
        react(.eat, item.icon, "yum")
        CoParent.shared.note("fed")
        Sound.shared.play("eat")
        Haptics.tap(.light)
        CoParent.shared.changed()   // on the friends' and your other devices at once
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
        CoParent.shared.note("cleaned")
        Sound.shared.play("clean")
        Haptics.tap(.medium)
        CoParent.shared.changed()   // on the friends' and your other devices at once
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
        CoParent.shared.note("medicine")
        Sound.shared.play("medicine")
        Haptics.tap(.light)
        CoParent.shared.changed()   // on the friends' and your other devices at once
        save()
    }

    func toggleLight() {
        Stats.shared.tap(pet.lightsOff ? "light_on" : "light_off")
        guard canAct else { return }
        data.pet.lightsOff.toggle()
        if pet.lightsOff && !pet.asleep && pet.energy < 60 && pet.hunger > Sim.hungryWake {
            data.pet.asleep = true      // a nap
        } else if !pet.lightsOff && pet.asleep && !Sim.isNight(pet.stage, data.simNow, zone: pet.zone) && pet.energy > 70 {
            data.pet.asleep = false
        }
        Sim.settle(&data.pet, now: data.simNow)
        CoParent.shared.changed()
        Sound.shared.play("light", volume: 0.7)
        Haptics.tap(.rigid)
        say(L.t(pet.lightsOff ? "lights_off" : "lights_on"))
        if pet.lightsOff { CoParent.shared.note("light") }
        save()
    }

    /// Teach (the old Scold button, gentler): calms a naughty pet, or gives a short lesson.
    func scold() {
        Stats.shared.tap("teach")
        guard canAct, awake() else { return }
        switch data.pet.teach(now: simNow) {
        case .calmed:
            react(.happy, "star", "teach_calm", seconds: 2.4)
            say(L.t("teach_calm_toast", Int(Pet.calmPoints)))
            Sound.shared.play("scold")
            log("j.calmed")
            CoParent.shared.note("calmed")
        case .learned:
            let lessons = [("teach_sit"), ("teach_wait"), ("teach_please"), ("teach_share")]
            react(.happy, "teach", lessons.randomElement() ?? "teach_sit", seconds: 2)
            say(L.t("teach_learn_toast", Int(Pet.lessonPoints), Pet.lessonsPerDay - (pet.lessons ?? 0)))
            Sound.shared.play("select")
            CoParent.shared.note("taught")
        case .enough:
            react(.idle, "teach", "teach_enough", seconds: 1.4)    // not "z": it isn't sleepy, just done for the day
            say(L.t("teach_enough_toast"))
            Sound.shared.play("nope", volume: 0.6)
        case .asleep:
            return
        }
        CoParent.shared.changed()
        Haptics.tap(.medium)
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
        CoParent.shared.changed()   // on the friends' and your other devices at once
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
        CoParent.shared.note("played")
        Sound.shared.play(id == "musicbox" ? "music" : "win")
        CoParent.shared.changed()   // on the friends' and your other devices at once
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
        CoParent.shared.changed()   // on the friends' and your other devices at once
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

    /// The mending potion: bought and drunk at once, it takes back one care mistake (so the pet
    /// lives longer: each mistake costs it more than a day).
    func mendMistake() {
        Stats.shared.tap("mend")
        guard let item = Item.find("p_mend") else { return }
        guard canAct, pet.careMistakes > 0 else {
            say(L.t("mend_none"))
            Sound.shared.play("nope")
            return
        }
        guard data.coins >= item.price else { say(L.t("not_enough")); Sound.shared.play("nope"); return }
        data.coins -= item.price
        data.pet.careMistakes -= 1
        touched()
        react(.happy, "p_mend", "mend_yum", seconds: 2)
        say(L.t("mend_toast", pet.careMistakes))
        Sound.shared.play("medicine")
        Haptics.notify(.success)
        CoParent.shared.changed()   // on the friends' and your other devices at once
        save()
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
        CoParent.shared.note("played")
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
        if score > 0 { GameCenter.shared.reportGame(id, score: score) }
        touched()
        CoParent.shared.changed()   // on the friends' and your other devices at once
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
        CoParent.shared.changed()   // on the friends' and your other devices at once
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
        if let s = await Steps.today() { data.stepsToday = max(data.stepsToday, s) }   // never counts down within a day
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

    /// A short, readable card for this pet: kibi://Uni/unicorn/child (and the hat, if it wears one),
    /// with ?b= and this phone's play-date mailbox. That's all a friend's Kibi needs to show it
    /// visiting and to tell this phone; nothing about you.
    var inviteCode: String {
        let name = pet.name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "Kibi"
        var parts = [name, pet.species.rawValue, pet.stage.rawValue]
        if let h = pet.hat { parts.append(h.replacingOccurrences(of: "hat_", with: "")) }
        var code = parts.joined(separator: "/")
        if PlayDates.available { code += "?b=" + PlayDates.shared.box }
        return code
    }

    var inviteURL: URL { URL(string: "kibi://\(inviteCode)") ?? URL(string: "kibi://")! }

    struct Card { var name: String; var species: Species; var stage: Stage?; var hat: String?; var box: String? }

    /// Reads a friend's card: kibi://Name/animal/stage[/hat][?b=mailbox], anywhere in a message, or
    /// an older tama://visit?d= code. Nil if it can't be read.
    static func readCard(_ text: String) -> Card? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let r = t.range(of: "kibi://", options: .caseInsensitive) {
            var rest = String(t[r.upperBound...])
            if let end = rest.firstIndex(where: { $0.isWhitespace || $0 == "\"" || $0 == "'" }) { rest = String(rest[..<end]) }
            var box: String?
            if let q = rest.firstIndex(of: "?") {
                let query = rest[rest.index(after: q)...]
                for pair in query.split(separator: "&") where pair.hasPrefix("b=") {
                    let b = String(pair.dropFirst(2)).lowercased()
                    if (8...16).contains(b.count), b.allSatisfy({ $0.isLetter || $0.isNumber }), b.allSatisfy(\.isASCII) { box = b }
                }
                rest = String(rest[..<q])
            }
            let bits = rest.split(separator: "/").map { String($0).removingPercentEncoding ?? String($0) }
            guard bits.count >= 2, !bits[0].isEmpty, let sp = Species(rawValue: bits[1].lowercased()) else { return nil }
            let stage = bits.count > 2 ? Stage(rawValue: bits[2].lowercased()) : nil
            let hat = bits.count > 3 && !bits[3].isEmpty ? "hat_" + bits[3].lowercased() : nil
            return Card(name: bits[0], species: sp, stage: stage, hat: hat, box: box)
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
        return Card(name: name, species: sp, stage: (card["t"] as? String).flatMap(Stage.init(rawValue:)), hat: hat, box: nil)
    }

    /// Play dates waiting to be shown (several friends can come while one card is up).
    @ObservationIgnored private var visitQueue: [Overlay] = []

    /// Opens a friend's card (you scanned their code): your pet goes over to play, and their phone
    /// is told so it shows the play date too. False if it can't be read.
    @discardableResult
    func visit(from text: String) -> Bool {
        Stats.shared.tap("play_date")
        guard let card = Self.readCard(text) else { return false }
        if let b = card.box, b == PlayDates.shared.box { say(L.t("own_code")); return true }
        meet(name: card.name, species: card.species, stage: card.stage ?? .child, hat: card.hat, box: card.box, came: false)
        if let b = card.box { PlayDates.shared.send(to: b, pet: pet) }
        return true
    }

    /// A friend scanned your code: their pet came over to play.
    func friendCame(name: String, species: Species, stage: Stage, hat: String?, box: String?) {
        Stats.shared.tap("play_date_came")
        meet(name: name, species: species, stage: stage, hat: hat, box: box, came: true)
    }

    private func meet(name rawName: String, species sp: Species, stage: Stage, hat rawHat: String?, box: String?, came: Bool) {
        let name = String(rawName.prefix(24))
        let hat: String? = rawHat.flatMap { h in Item.all.contains(where: { $0.id == h }) ? h : nil }
        let id = name + "·" + sp.rawValue
        var f = data.friends.first(where: { $0.id == id }) ?? Friend(id: id, name: name, species: sp, stage: stage, hat: hat, visits: 0, lastVisit: .distantPast)
        let firstToday = Self.day(f.lastVisit) != Self.day(Date())
        f.visits += 1
        f.lastVisit = Date()
        f.stage = stage
        f.hat = hat
        if let box { f.box = box }
        data.friends.removeAll { $0.id == id }
        data.friends.insert(f, at: 0)
        if canAct {
            data.pet.happy = min(100, pet.happy + 40)
            touched()
        }
        if firstToday { data.coins += 5 }
        log(came ? "j.visit" : "j.visited", name)
        show(.visit(f, came: came))
        save()
    }

    /// Shows a play date now, or after the card that's up.
    private func show(_ o: Overlay) {
        if overlay == nil {
            overlay = o
            Sound.shared.play("win")
        } else {
            visitQueue.append(o)
        }
    }

    /// OK on a play date: the next one, if more friends came.
    func closeVisit() {
        if visitQueue.isEmpty {
            overlay = nil
        } else {
            overlay = visitQueue.removeFirst()
            Sound.shared.play("win")
        }
    }

    // MARK: Looking after one pet together, and more than one pet

    /// The most pets one phone looks after (yours and friends' together). More than one is a
    /// Kibi Plus perk; pets you already have stay if Plus ends.
    static let maxPets = 4

    /// Whether another pet can get a tab now (Kibi Plus, and a free place).
    var canAddPet: Bool { Plus.shared.active && petCount < Self.maxPets }

    var others: [PetSlot] { data.others ?? [] }
    var petCount: Int { 1 + others.count }
    private var widgetOthers: [(pet: Pet, stepped: Date, shared: Bool)] { others.map { ($0.pet, $0.stepped, $0.share != nil) } }

    /// One of your pets, in the steady order the tabs and swiping use.
    struct Page: Identifiable { var id: String; var slot: UUID?; var pet: Pet; var share: PetShare? }

    /// Your pets, yours first and then friends' (oldest first); `slot` is nil for the one on screen.
    var pages: [Page] {
        var all = [Page(id: "now", slot: nil, pet: data.pet, share: data.share)]
        all += others.map { Page(id: $0.id.uuidString, slot: $0.id, pet: $0.pet, share: $0.share) }
        return all.sorted { a, b in
            let ma = (a.share?.mine ?? true) ? 0 : 1, mb = (b.share?.mine ?? true) ? 0 : 1
            return ma != mb ? ma < mb : a.pet.laid < b.pet.laid
        }
    }

    /// Swiping on the pet: the next (1) or previous (-1) pet. False at the end of the row.
    @discardableResult
    func swipePet(_ step: Int) -> Bool {
        let list = pages
        guard let i = list.firstIndex(where: { $0.slot == nil }) else { return false }
        let j = i + step
        guard list.indices.contains(j), let id = list[j].slot else { return false }
        Stats.shared.tap("swipe_pet")
        switchPet(to: id)
        return true
    }

    func setShare(_ s: PetShare?) {
        data.share = s
        save()
    }

    /// Joins a friend's pet. `replace`: it takes the place of the pet on screen (which says goodbye);
    /// otherwise it gets its own tab next to your pets.
    func joinShared(_ p: Pet, simNow: Date, stepped: Date, real: Date, share: PetShare, replace: Bool) {
        if !replace { putAside() }
        data.share = share
        data.journey = []
        adoptShared(p, simNow: simNow, stepped: stepped, real: real)
        log("j.joined", p.name)
    }

    /// The other phone's pet, with the clock run on from when they saved it.
    func adoptShared(_ p: Pet, simNow: Date, stepped: Date, real: Date) {
        guard data.speed == 1 else {
            // TestFlight's fast clock: run on from theirs, as before.
            data.pet = p
            data.simNow = simNow
            data.stepped = min(stepped, simNow)
            data.lastReal = min(real, Date())
            tick()
            save()
            return
        }
        // Their game clock, run on to now, can differ from ours (a phone that once ran fast): the
        // pet comes over onto our clock, keeping its age and needs. Our clock never jumps for it.
        tick()
        let theirs = simNow.addingTimeInterval(max(0, Date().timeIntervalSince(min(real, Date()))))
        let off = data.simNow.timeIntervalSince(theirs)
        var p = p
        p.shift(by: off)
        data.pet = p
        data.stepped = min(stepped.addingTimeInterval(off), data.simNow)
        tick()
        save()
    }

    /// Moves the pet on screen into a tab (the next one is about to take its place).
    private func putAside() {
        var list = others
        list.append(PetSlot(pet: data.pet, stepped: data.stepped, share: data.share, journey: data.journey))
        data.others = list
    }

    /// Shows another of your pets. The one on screen keeps its place; the one you switch to catches
    /// up on the time it was away (it got hungry, slept, grew…).
    func switchPet(to id: UUID) {
        guard let i = others.firstIndex(where: { $0.id == id }) else { return }
        CoParent.shared.flush()
        var list = others
        let next = list.remove(at: i)
        list.insert(PetSlot(pet: data.pet, stepped: data.stepped, share: data.share, journey: data.journey), at: i)
        data.others = list
        data.pet = next.pet
        data.stepped = min(next.stepped, data.simNow)
        data.share = next.share
        data.journey = next.journey
        overlay = nil
        reaction = nil
        tick()
        syncPowers()
        save()
        restoreOverlay()
        CoParent.shared.switched()
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: data.share != nil)
        Stats.shared.tap("switch_pet")
    }

    /// Stops sharing. The owner keeps the pet. Whoever joined loses that tab and goes back to
    /// another pet (or, if it was their only one, a new egg).
    func leaveShared() {
        let wasMine = data.share?.mine ?? true
        data.share = nil
        if !wasMine {
            if let own = data.waiting {
                // An older save: the pet that waited aside comes back.
                data.pet = own
                data.stepped = data.simNow
                data.pet.lastTouched = data.simNow
                data.journey = []
            } else if !others.isEmpty {
                var list = others
                let next = list.removeFirst()
                data.others = list
                data.pet = next.pet
                data.stepped = min(next.stepped, data.simNow)
                data.share = next.share
                data.journey = next.journey
                tick()
                CoParent.shared.switched()
            } else {
                data.pet = Pet(species: Self.randomSpecies(lucky: false), generation: 1, now: data.simNow)
                data.journey = []
                data.eggsLaid += 1
            }
            syncPowers()
            overlay = nil
            restoreOverlay()
        }
        data.waiting = nil
        save()
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: data.share != nil)
    }

    /// Another pet of your own, in a tab of its own (an egg): you can share one pet and keep one
    /// just for you, or share each with different friends.
    func addEgg() {
        guard petCount < Self.maxPets else { say(L.t("pets_full", Self.maxPets)); return }
        guard Plus.shared.active else { say(L.t("pets_plus")); return }
        Stats.shared.tap("new_pet")
        CoParent.shared.flush()
        putAside()
        data.pet = Pet(species: Self.randomSpecies(lucky: false), generation: 1, now: data.simNow)
        data.stepped = data.simNow
        data.share = nil
        data.journey = []
        data.eggsLaid += 1
        overlay = nil
        reaction = nil
        syncPowers()
        save()
        CoParent.shared.switched()
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: false)
        say(L.t("new_pet_toast"))
    }

    /// Care given from the widget counts for the helpers list too (most care happens there).
    private func widgetDeed(_ a: CareAction) {
        switch a {
        case .meal: CoParent.shared.note("fed")
        case .snack: CoParent.shared.note("snack")
        case .clean: CoParent.shared.note("cleaned")
        case .medicine: CoParent.shared.note("medicine")
        case .light: if pet.lightsOff { CoParent.shared.note("light") }
        case .scold: CoParent.shared.note("taught")
        case .pat: break
        }
    }

    /// Counts a deed for the album's helpers list (a pet looked after together).
    func tally(_ who: String, _ what: String, pet key: String? = nil) {
        let k = key ?? data.pet.widgetKey
        var all = data.helped ?? [:]
        all[k, default: [:]][who, default: [:]][what, default: 0] += 1
        data.helped = all
    }

    /// Who helped with the pet on screen, most helpful first.
    var helpers: [(name: String, deeds: [String: Int])] {
        (data.helped?[data.pet.widgetKey] ?? [:]).map { ($0.key, $0.value) }
            .sorted { $0.deeds.values.reduce(0, +) > $1.deeds.values.reduce(0, +) }
    }

    /// TestFlight: shows the Wise Elder page for the pet on screen.
    func previewSage() { overlay = .sage }

    /// Whether this pet can be sent to the stars. The pet on screen always can (a shared one stops
    /// being shared first); a pet in a tab can when it isn't shared.
    func canSendToStars(_ slot: UUID?) -> Bool {
        if let slot { return others.first { $0.id == slot }?.share == nil }
        return true
    }

    /// The question's small print: a shared pet leaves the friends first.
    var starsBody: String {
        let name = pet.stage == .egg || pet.name.isEmpty ? L.t("st.egg") : pet.name
        let more = petCount > 1     // other pets: no new egg, the next pet comes on screen
        guard let s = data.share else { return L.t(more ? "to_stars_body_more" : "to_stars_body", name) }
        if !s.mine { return L.t("to_stars_body_friend", name) }
        return L.t(more ? "to_stars_body_shared_more" : "to_stars_body_shared", name)
    }

    /// The button in the question: with only this pet, it also says a new egg hatches.
    var starsButton: String {
        petCount > 1 || (data.share.map { !$0.mine } ?? false) ? L.t("to_stars") : L.t("to_stars_egg")
    }

    /// Sends a pet to the stars: it goes into the album. If it was your only pet, a new egg takes its place.
    func sendToStars(_ slot: UUID?) {
        guard canSendToStars(slot) else { return }
        if slot == nil, let s = data.share {
            // Shared: stop sharing first. The owner then sends it off; a friend just hands it back.
            Task { @MainActor in
                await CoParent.shared.leave()
                if s.mine && self.data.share == nil { self.sendToStars(nil) }
            }
            return
        }
        Stats.shared.tap("to_stars")
        // With other pets there's no new egg: the pet just goes, and (if it was on screen) the
        // next one comes on. Only your last pet is replaced by an egg, so there's always one.
        var egg = false
        if let slot {
            guard let p = others.first(where: { $0.id == slot })?.pet else { return }
            keepMemory(p, cause: .stars)
            data.others = others.filter { $0.id != slot }
            save()
        } else if let next = others.first {
            keepMemory(pet, cause: .stars)
            switchPet(to: next.id)              // the pet that's going takes next's place in the list…
            data.others = Array(others.dropFirst())   // …first, so it's the one dropped
            save()
        } else {
            keepMemory(pet, cause: .stars)
            newEgg()
            egg = true
        }
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: data.share != nil)
        Sound.shared.play("evolve")
        say(L.t(egg ? "to_stars_toast" : "to_stars_toast_more"))
    }

    private func keepMemory(_ p: Pet, cause: Cause) {
        guard p.stage != .egg else { return }
        data.album.append(Memory(name: p.name.isEmpty ? "?" : p.name, species: p.species, stage: p.stage, generation: p.generation,
                                 days: p.ageDays(data.simNow), cause: cause, careMistakes: p.careMistakes, died: data.simNow,
                                 form: p.form, sage: p.sage))
        GameCenter.shared.reportLife(days: p.ageDays(data.simNow))
    }

    /// Says goodbye to one of your own pets in a tab (not shared, so nobody else loses it). It goes
    /// into the album like any pet that leaves.
    func releasePet(_ id: UUID) {
        guard let slot = others.first(where: { $0.id == id }), slot.share == nil else { return }
        let p = slot.pet
        if p.stage != .egg {
            data.album.append(Memory(name: p.name, species: p.species, stage: p.stage, generation: p.generation,
                                     days: p.ageDays(data.simNow), cause: .away, careMistakes: p.careMistakes, died: data.simNow, form: p.form))
        }
        data.others = others.filter { $0.id != id }
        Stats.shared.tap("release_pet")
        save()
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: data.share != nil)
        say(L.t("released", p.stage == .egg || p.name.isEmpty ? L.t("st.egg") : p.name))
    }

    /// Whether one of your pets (on screen or in a tab) is this shared pet already.
    func hasShared(record: String) -> Bool {
        data.share?.record == record || others.contains { $0.share?.record == record }
    }

    /// A shared pet in a tab, as merged after you'd switched away from it.
    func updateSlot(record: String, pet p: Pet) {
        guard var list = data.others, let i = list.firstIndex(where: { $0.share?.record == record }) else { return }
        list[i].pet = p
        data.others = list
        save()
    }

    /// A tab whose friend stopped sharing (or removed you), found while it wasn't on screen.
    func dropSlot(_ id: UUID) {
        data.others = others.filter { $0.id != id }
        save()
    }

    /// Older saves kept your own pet in `waiting` while you looked after a friend's: it becomes a tab.
    private func migrateWaiting() {
        guard let w = data.waiting else { return }
        if data.share != nil && !(data.share?.mine ?? true) {
            data.others = others + [PetSlot(pet: w, stepped: data.simNow, share: nil, journey: nil)]
        }
        data.waiting = nil
    }

    // MARK: Messages

    /// Friends' news for the shared pet: a card, unless something bigger is showing (then a message).
    func showAway(_ r: AwayReport) {
        if overlay == nil {
            overlay = .away(r)
        } else {
            let names = r.lines.map(\.name).joined(separator: ", ")
            say(L.t("away_toast", names, r.pet))
        }
    }

    func say(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            // Long enough to read: a longer message (an iCloud problem) stays longer.
            try? await Task.sleep(for: .seconds(max(1.8, Double(text.count) * 0.06)))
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
        // Every shared pet stops being shared (yours) or is let go (friends').
        if data.share != nil { await CoParent.shared.leave() }
        var guardN = 0
        while let slot = others.first(where: { $0.share != nil }), guardN < Self.maxPets {
            guardN += 1
            switchPet(to: slot.id)
            await CoParent.shared.leave()
        }
        CloudSave.shared.erase()
        let online = await Stats.shared.forget()
        Shared.eraseAll()
        Notify.clear()
        if let id = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: id) }
        Prefs.shared.resetAll()
        let now = Date()
        data = SaveData(pet: Pet(species: Self.randomSpecies(lucky: false), generation: 1, now: now), simNow: now, stepped: now, lastReal: now)
        save()
        WidgetLink.write(pet: data.pet, stepped: data.stepped, simNow: data.simNow, lastReal: data.lastReal, speed: data.speed, coins: data.coins, boxes: boxes, reload: true, others: widgetOthers, shared: data.share != nil)
        overlay = nil               // the tour starts again (Prefs were reset)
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
        Prefs.shared.onboarded = false
        overlay = nil
        save()
    }
}
