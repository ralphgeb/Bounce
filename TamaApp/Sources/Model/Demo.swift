import Foundation
import SwiftUI
import WidgetKit

#if DEBUG
/// Set-up scenes for screenshots: launch with `-demo adult` (debug builds only).
extension Game {
    func demo(_ scene: String) {
        // adult@ja: any scene in Japanese.
        if let at = scene.firstIndex(of: "@") {
            demo(String(scene[..<at]))
            Prefs.shared.language = Prefs.Language(rawValue: String(scene[scene.index(after: at)...])) ?? .en
            return
        }
        // land_shop: any scene, with the device turned on its side (a real turn, not a pretend one).
        if scene.hasPrefix("land") {
            let rest = String(scene.dropFirst(4)).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
            demo(rest.isEmpty ? "adult" : rest)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                for case let s as UIWindowScene in UIApplication.shared.connectedScenes {
                    s.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
                }
            }
            return
        }
        // turn_shop: any scene turned on its side and then back upright (an iPad's portrait layout
        // after a turn, where the old sideways size once lingered).
        if scene.hasPrefix("turn") {
            let rest = String(scene.dropFirst(4)).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
            demo(rest.isEmpty ? "adult" : rest)
            for (delay, way) in [(0.4, UIInterfaceOrientationMask.landscapeRight), (2.4, .portrait)] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    for case let s as UIWindowScene in UIApplication.shared.connectedScenes {
                        s.requestGeometryUpdate(.iOS(interfaceOrientations: way)) { _ in }
                    }
                }
            }
            return
        }
        // split_play: the "play" scene, laid out as on a foldable opened sideways.
        if scene.hasPrefix("split") {
            Layout.forced = true
            let rest = String(scene.dropFirst(5)).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
            demo(rest.isEmpty ? "adult" : rest)
            return
        }
        Prefs.shared.tutorialSeen = true
        // tour, tour3…: the first-launch tour (at that stop).
        // The tour may already be up from the first launch: close it, then open it at the stop.
        Prefs.shared.onboarded = true
        if scene.hasPrefix("tour") {
            Tour.startStep = max(0, (Int(scene.dropFirst(4)) ?? 1) - 1)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { Prefs.shared.onboarded = false }
        }
        if scene == "ja" { Prefs.shared.language = .ja } else { Prefs.shared.language = .en }
        let cal = Calendar.current
        let day = cal.startOfDay(for: Date())
        let afternoon = day.addingTimeInterval(14 * 3600 + 20 * 60)
        let lateNight = day.addingTimeInterval(23 * 3600 + 5 * 60)
        let now = scene == "night" ? lateNight : afternoon

        let stages: [String: (Species, Stage)] = [
            "egg": (.cat, .egg), "baby": (.chick, .baby), "child": (.rabbit, .child), "teen": (.dog, .teen),
            "adult": (.cat, .adult), "senior": (.bear, .senior), "unicorn": (.unicorn, .adult),
        ]
        let (sp, st) = stages[scene] ?? (.cat, .teen)
        var p = Pet(species: sp, generation: 3, now: now.addingTimeInterval(-6 * 86400))
        p.stage = st
        p.name = st == .egg ? "" : ["Mochi", "Kiki", "Pip", "Tofu", "Nori"].randomElement()!
        p.hatched = now.addingTimeInterval(-5 * 86400 - 3600)
        p.stageStart = now.addingTimeInterval(-3600)
        p.hunger = 70; p.happy = 85; p.energy = 64; p.hygiene = 90; p.health = 95; p.discipline = 50
        p.weight = p.idealWeight + 1
        p.lastTouched = now
        if st == .adult { p.hat = "hat_party"; p.form = 1 }
        if scene == "senior" { p.form = 2 }
        if scene == "unicorn" { p.hat = "hat_crown" }
        switch scene {
        case "night":
            p.asleep = true
            p.calls["sleepyLight"] = now
        case "dirty":
            p.poops = 3; p.hygiene = 25; p.hunger = 12
            p.calls["hungry"] = now; p.calls["dirty"] = now
        case "sick":
            p.sick = true; p.doses = 2; p.health = 40
            p.calls["sick"] = now
        case "teach":
            p.tantrum = true; p.discipline = 35
            p.calls["tantrum"] = now
        default:
            break
        }
        var d = SaveData(pet: p, simNow: now, stepped: now, lastReal: Date())
        d.coins = 340
        d.seen = ["cat", "rabbit", "dog", "chick"]
        d.food = ["apple": 2, "parfait": 1]
        d.owned = ["ball", "hat_bow", "hat_party"]
        d.stepsToday = 6420
        d.stepTreats = 3
        d.stepLots = 1
        d.dailyDay = Game.day(Date())
        d.streak = 4
        d.boxes = scene.hasPrefix("x_") ? 0 : 3
        d.reached = ["cat": 5, "rabbit": 3, "dog": 4, "chick": 2, "bear": 5]
        d.stepsDay = Game.day(Date())
        d.album = [
            Memory(name: "Pudding", species: .bear, stage: .senior, generation: 1, days: 19.4, cause: .age, careMistakes: 3, died: now.addingTimeInterval(-20 * 86400)),
            Memory(name: "Sora", species: .chick, stage: .teen, generation: 2, days: 3.2, cause: .hunger, careMistakes: 9, died: now.addingTimeInterval(-7 * 86400)),
        ]
        d.journey = [Moment(day: 1, key: "j.hatched", arg: sp.rawValue), Moment(day: 1, key: "j.named", arg: p.name),
                     Moment(day: 1, key: "j.evolved", arg: "child"), Moment(day: 2, key: "j.sick"), Moment(day: 2, key: "j.cured"),
                     Moment(day: 3, key: "j.evolved", arg: "teen"), Moment(day: 4, key: "j.visit", arg: "Kiki")]
        d.arcade = ["guess": 4, "catcher": 14, "bounce": 820, "match": 640, "memory": 176, "hop": 22]
        d.friends = [Friend(id: "Kiki·rabbit", name: "Kiki", species: .rabbit, stage: .adult, hat: "hat_bow", visits: 4, lastVisit: now)]
        Plus.shared.demoOff = true
        var face = Avatar(); face.skin = 1; face.hair = 4; face.hairColor = 2; face.eyes = 0; face.mouth = 1; face.hat = 5; face.back = 2; face.shirt = 1
        Avatar.mine = face
        if scene == "powers" { d.owned += ["p_shield", "clover"] }
        // Pets in tabs, and a pet looked after together.
        if scene == "pets_plus" { Plus.shared.demoOn = true }
        if ["tabs", "together", "joined", "pets", "pets_plus"].contains(scene) {
            var friendPet = Pet(species: .fox, generation: 1, now: now.addingTimeInterval(-4 * 86400))
            friendPet.stage = .child; friendPet.name = "Biscuit"; friendPet.hatched = friendPet.laid; friendPet.stageStart = now
            friendPet.lastTouched = now; friendPet.hunger = 14; friendPet.calls["hungry"] = now
            var egg = Pet(species: .penguin, generation: 1, now: now.addingTimeInterval(-600))
            egg.lastTouched = now
            let shared = PetShare(record: "demo", zone: "Pets", owner: "someone", mine: false, url: nil, since: now)
            d.others = [PetSlot(pet: friendPet, stepped: now, share: shared, journey: [])]
            if scene == "tabs" || scene == "pets" { d.others?.append(PetSlot(pet: egg, stepped: now, share: nil, journey: [])) }
            if scene == "together" {
                d.share = PetShare(record: "demo2", zone: "Pets", owner: "me", mine: true, url: "https://www.icloud.com/share/0abcDEFghiJKLmnoPQRstu", since: now)
            }
            if scene == "joined" {
                d.others = [PetSlot(pet: p, stepped: now, share: nil, journey: [])]
                d.pet = friendPet
                d.share = shared
            }
            let m = [Member(id: "me", name: "Ralph", owner: true, joined: now.addingTimeInterval(-5 * 86400), changed: Date()),
                     Member(id: "f1", name: "Sam", owner: false, joined: now.addingTimeInterval(-3 * 86400), changed: Date().addingTimeInterval(-40 * 60)),
                     Member(id: "f2", name: "Noor", owner: false, joined: now.addingTimeInterval(-2 * 86400), changed: Date().addingTimeInterval(-5 * 3600)),
                     Member(id: "f3", name: "Leo", owner: false, joined: now.addingTimeInterval(-86400), changed: Date().addingTimeInterval(-2 * 86400))]
            let faces = ["f1": "0.3.3.0.2.1.2.4.0", "f2": "1.1.8.4.0.0.4.1.4", "f3": "0.6.6.6.5.3.10.5.6"]
            let withFaces = m.map { x in var x = x; x.avatar = faces[x.id]; return x }
            CoParent.shared.demo(members: scene == "joined" ? withFaces.map { var x = $0; if x.id == "f2" { x.id = "you" }; return x } : withFaces,
                                 me: scene == "joined" ? "you" : "me")
        }
        if scene == "play" || scene.hasPrefix("p_") {
            d.playedDay = Self.day(Date())
            d.played = ["guess", "hop", "memory"]
        }
        replace(d)
        syncPowers()
        switch scene {
        case "hatch":
            var q = d.pet
            q.stage = .baby; q.name = ""; q.species = .chick
            d.pet = q
            replace(d)
            overlay = .hatch
        case "evolve": overlay = .evolve(from: .teen, to: .adult)
        case "death":
            overlay = .death(d.album[0])
        case "visit": overlay = .visit(d.friends[0], came: true)
        case "visit_out": overlay = .visit(d.friends[0], came: false)
        case "together", "joined": requestedSheet = .friends
        case "pets", "pets_plus": requestedSheet = .pets
        case "tutorial": overlay = .tutorial
        case "away":
            overlay = .away(AwayReport(pet: data.pet.name, since: Date().addingTimeInterval(-8 * 3600), lines: [
                AwayLine(name: "Sam", deeds: ["fed": 2, "cleaned": 1, "light": 1]),
                AwayLine(name: "Noor", deeds: ["played": 1, "medicine": 2, "taught": 1]),
            ]))
        case _ where scene.hasPrefix("tut") && Int(scene.dropFirst(3)) != nil:
            requestedTutorialPage = (Int(scene.dropFirst(3)) ?? 1) - 1
            overlay = .tutorial
        case "feed": requestedSheet = .feed
        case "play": requestedSheet = .play
        case "shop": requestedSheet = .shop
        case "coins":
            requestedShopTab = 3
            requestedSheet = .shop
        case "album": requestedSheet = .album
        case "helpers", "collection":
            AlbumSheet.startPage = scene == "helpers" ? 0 : 2
            AlbumSheet.startSub = scene == "helpers" ? 1 : 0
            var h = data
            h.helped = [h.pet.widgetKey: ["@me": ["fed": 9, "cleaned": 5, "light": 3, "played": 2],
                                          "Sam": ["fed": 4, "medicine": 2, "played": 3],
                                          "Noor": ["taught": 2, "cleaned": 1]]]
            replace(h)
            requestedSheet = .album
        case "sage":
            var h = data
            h.pet.stage = .senior
            h.pet.sage = true
            replace(h)
            overlay = .sage
        case "friends": requestedSheet = .friends
        case "settings": requestedSheet = .settings
        case "avatar":
            SettingsSheet.openAvatar = true
            requestedSheet = .settings
        case "walk": requestedSheet = .walk
        case "hats":
            requestedShopTab = 2
            requestedSheet = .shop
        case "powers":
            requestedShopTab = 4
            requestedSheet = .shop
        case "widget", "widget_night", "widget_pet":
            var q = d.pet
            q.poops = 1
            q.hunger = 20
            if scene == "widget_night" { q.asleep = true; q.lightsOff = false }
            d.pet = q
            if scene == "widget_night" { d.simNow = lateNight }
            replace(d)
            widgetPetOnly = scene == "widget_pet"
            showWidgets = true
        default:
            overlay = nil
            // g_maze opens a game (paid for); h_maze opens it on its how-to-play card; e_maze on the
            // card before a game; x_maze on that card with no energy left.
            // p_hop: the card for a game already played today (without Tama Plus).
            let prefixes = ["g_", "h_", "e_", "x_", "p_"]
            if let pre = prefixes.first(where: { scene.hasPrefix($0) }), let g = ArcadeGame(rawValue: String(scene.dropFirst(2))) {
                for k in ArcadeGame.allCases { UserDefaults.standard.set(pre != "h_", forKey: "howto." + k.rawValue) }
                demoAutoPay = pre == "g_"
                requestedArcade = g
                requestedSheet = .play
            }
        }
    }
}

/// The home-screen widget in every size, drawn in the app (for screenshots).
struct WidgetGallery: View {
    @Bindable var game: Game

    var body: some View {
        var e = PetEntry(date: Date(), pet: game.pet, simNow: game.simNow, japanese: Prefs.shared.isJapanese,
                         coins: game.coins, boxes: game.boxes, wander: 1, beat: 1)
        e.langCode = Prefs.shared.code
        var r = e
        r.reaction = "meal"
        r.wander = -2
        return ZStack {
            LinearGradient(colors: [Color(hex: 0x9CC6F2), Color(hex: 0xF7D3A6), Color(hex: 0xFFB59E)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                HStack(spacing: 22) {
                    tile(e, .systemSmall, width: 170, height: 170)
                    tile(r, .systemSmall, width: 170, height: 170)
                }
                tile(e, .systemMedium, width: 362, height: 170)
                tile(e, .systemLarge, width: 362, height: 380)
            }
        }
    }

    private func tile(_ e: PetEntry, _ f: WidgetFamily, width: CGFloat, height: CGFloat) -> some View {
        TamaWidgetView(entry: e, size: f, petOnly: game.widgetPetOnly)
            .padding(game.widgetPetOnly ? 0 : (f == .systemSmall ? 14 : 16))
            .frame(width: width, height: height)
            .background(Color(hex: 0xF8F2E7))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}
#endif
