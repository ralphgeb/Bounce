import Foundation
import UserNotifications

/// Calls from your pet while the app is closed: it works out when it'll next be hungry, bored,
/// messy or sleepy, and asks iOS to tell you then.
@MainActor
enum Notify {
    static func ask() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func clear() {
        let c = UNUserNotificationCenter.current()
        c.removeAllPendingNotificationRequests()
        c.removeAllDeliveredNotifications()
        c.setBadgeCount(0) { _ in }
    }

    /// Plans the next calls by running a copy of the pet forward (up to a game day).
    static func schedule(pet: Pet, simNow: Date, speed: Double) {
        clear()
        guard Prefs.shared.notifications, pet.alive else { return }
        var p = pet
        var t = simNow
        var found: [Need: Date] = [:]
        var hatch: Date?
        for _ in 0..<(24 * 60) {
            t = t.addingTimeInterval(60)
            let ev = Sim.step(&p, now: t, random: { 1 })      // no surprises (illness, tantrums) when planning
            if ev.contains(.hatched) { hatch = t }
            for e in ev {
                if case .call(let need) = e, found[need] == nil { found[need] = t }
            }
            if !p.alive { break }
        }
        let name = pet.name.isEmpty ? (Prefs.shared.isJapanese ? "ペット" : "Your pet") : pet.name
        func at(_ sim: Date) -> TimeInterval { max(5, sim.timeIntervalSince(simNow) / max(1, speed)) }
        if let hatch { add("hatch", L.t("n.hatch"), at(hatch)) }
        let lines: [(Need, String)] = [(.hungry, "n.hungry"), (.dirty, "n.dirty"), (.bored, "n.bored"), (.sleepyLight, "n.sleep")]
        for (need, key) in lines {
            if let d = found[need] { add(need.rawValue, L.t(key, name), at(d)) }
        }
    }

    private static func add(_ id: String, _ title: String, _ after: TimeInterval) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = L.t("n.body")
        c.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: after, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: trigger))
    }

    /// TestFlight: a call in five seconds.
    static func test(name: String) {
        add("test", L.t("n.hungry", name), 5)
    }
}
