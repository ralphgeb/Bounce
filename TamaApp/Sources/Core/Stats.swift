import Foundation
import UIKit
import WidgetKit

/// Anonymous usage numbers for the owner's page (halopro.xyz/kibi), sent to a small Cloudflare
/// worker (backend/tama-stats). Nothing that identifies a person: a random install number, time
/// played per day, and a snapshot of the game (pets, coins, games, purchases). Off when the build
/// has no worker address (TAMA_STATS_URL) or the player turns it off in Settings.
@MainActor
final class Stats {
    static let shared = Stats()

    private let d = UserDefaults.standard
    private var started: Date?
    private var lastSent = Date.distantPast
    private var sending = false
    private var widgets = 0
    private var timer: Task<Void, Never>?

    static var base: String? {
        guard let s = Bundle.main.object(forInfoDictionaryKey: "TamaStatsURL") as? String,
              s.hasPrefix("https://") else { return nil }
        return s.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
    static var appKey: String {
        let k = Bundle.main.object(forInfoDictionaryKey: "TamaStatsKey") as? String ?? ""
        return k.hasPrefix("$") ? "" : k
    }

    /// Whether this build can send (a worker address was built in).
    static var available: Bool { base != nil }

    /// Settings › Share anonymous stats (on unless turned off).
    var sharing: Bool {
        get { d.object(forKey: "stats.on") as? Bool ?? true }
        set {
            d.set(newValue, forKey: "stats.on")
            if !newValue { d.removeObject(forKey: "stats.pending"); d.removeObject(forKey: "stats.events"); sessionTaps = [] }
        }
    }

    /// The random install number (a new one after Delete all my data).
    var device: String {
        if let id = d.string(forKey: "stats.device") { return id }
        let id = UUID().uuidString
        d.set(id, forKey: "stats.device")
        if d.object(forKey: "stats.installed") == nil { d.set(Date(), forKey: "stats.installed") }
        return id
    }

    // MARK: Time played

    // MARK: What was tapped

    /// The taps of the visit going on now (seconds since it began, and what), sent with each report.
    private var sessionStart = Date()
    private var sessionTaps: [String] = []

    /// Counts a tap (feed, clean, a game, a purchase, a screen opened…) for today, and adds it to
    /// this visit's list. Names only, never anything typed.
    func tap(_ name: String) {
        guard sharing, Self.available else { return }
        var e = d.dictionary(forKey: "stats.events") as? [String: [String: Int]] ?? [:]
        let day = Self.dayString(Date())
        var today = e[day] ?? [:]
        guard today.count < 300 || today[name] != nil else { return }
        today[name, default: 0] += 1
        e[day] = today
        d.set(e, forKey: "stats.events")
        if sessionTaps.count < 400 {
            sessionTaps.append("\(Int(Date().timeIntervalSince(sessionStart)))|\(name)")
        }
    }

    /// The app came to the front.
    func began() {
        sessionStart = Date()
        sessionTaps = []
        started = Date()
        add(seconds: 0, sessions: 1)
        // Called back on a background queue.
        WidgetCenter.shared.getCurrentConfigurations { @Sendable r in
            let n = (try? r.get().count) ?? 0
            Task { @MainActor in Stats.shared.widgets = n }
        }
        timer?.cancel()
        timer = Task { @MainActor [weak self] in
            await self?.send(force: true)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(600))
                self?.checkpoint()
                await self?.send(force: false)
            }
        }
    }

    /// The app went to the background.
    func ended() {
        timer?.cancel()
        checkpoint()
        started = nil
        Task { await send(force: true) }
    }

    /// Moves the time since the last checkpoint into today's count.
    private func checkpoint() {
        guard let s = started else { return }
        let now = Date()
        let secs = min(4 * 3600, max(0, now.timeIntervalSince(s)))
        started = now
        add(seconds: Int(secs.rounded()), sessions: 0)
    }

    private func add(seconds: Int, sessions: Int) {
        guard sharing, Self.available else { return }
        var p = d.dictionary(forKey: "stats.pending") as? [String: [Int]] ?? [:]
        let day = Self.dayString(Date())
        let old = p[day] ?? [0, 0]
        p[day] = [old[0] + seconds, old[1] + sessions]
        d.set(p, forKey: "stats.pending")
    }

    static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    // MARK: Sending

    private func send(force: Bool) async {
        guard sharing, let base = Self.base, !sending else { return }
        guard force || Date().timeIntervalSince(lastSent) > 540 else { return }
        let pending = d.dictionary(forKey: "stats.pending") as? [String: [Int]] ?? [:]
        let days = pending.map { ["day": $0.key, "seconds": $0.value[0], "sessions": $0.value[1]] as [String: Any] }
        let events = d.dictionary(forKey: "stats.events") as? [String: [String: Int]] ?? [:]
        let body: [String: Any] = [
            "device": device,
            "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            "build": Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "",
            "model": Self.model,
            "os": UIDevice.current.systemVersion,
            "lang": Prefs.shared.isJapanese ? "ja" : "en",
            "region": Locale.current.region?.identifier ?? "",
            "channel": Self.channel,
            "days": days,
            "stats": snapshot(),
            "events": events,
            "session": ["start": Int(sessionStart.timeIntervalSince1970), "taps": sessionTaps],
        ]
        guard let url = URL(string: base + "/tama/ping"),
              let raw = try? JSONSerialization.data(withJSONObject: body) else { return }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.httpBody = raw
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        if !Self.appKey.isEmpty { req.setValue(Self.appKey, forHTTPHeaderField: "x-tama-app") }
        sending = true
        defer { sending = false }
        guard let (_, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return }
        lastSent = Date()
        // Take away what was sent (time may have been added meanwhile).
        var now = d.dictionary(forKey: "stats.pending") as? [String: [Int]] ?? [:]
        for (day, v) in pending {
            let cur = now[day] ?? [0, 0]
            let left = [max(0, cur[0] - v[0]), max(0, cur[1] - v[1])]
            now[day] = left == [0, 0] ? nil : left
        }
        d.set(now, forKey: "stats.pending")
        // And the taps that were sent.
        var left = d.dictionary(forKey: "stats.events") as? [String: [String: Int]] ?? [:]
        for (day, names) in events {
            var cur = left[day] ?? [:]
            for (name, n) in names {
                let rest = (cur[name] ?? 0) - n
                cur[name] = rest > 0 ? rest : nil
            }
            left[day] = cur.isEmpty ? nil : cur
        }
        d.set(left, forKey: "stats.events")
    }

    /// Settings › Delete all my data: asks the worker to delete this phone's rows, then forgets the
    /// install number. True when the worker confirmed (or there's no worker in this build).
    func forget() async -> Bool {
        timer?.cancel()
        defer {
            for k in ["stats.device", "stats.pending", "stats.installed", "stats.events"] { d.removeObject(forKey: k) }
            sessionTaps = []
        }
        // The play-date mailbox goes too (cards left there for this phone).
        let box = PlayDates.shared.box
        PlayDates.shared.reset()
        guard let base = Self.base, let url = URL(string: base + "/tama/forget"),
              let raw = try? JSONSerialization.data(withJSONObject: ["device": d.string(forKey: "stats.device") ?? "no-device", "box": box])
        else { return true }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.httpBody = raw
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        guard let (_, resp) = try? await URLSession.shared.data(for: req) else { return false }
        return (resp as? HTTPURLResponse)?.statusCode == 200
    }

    // MARK: What's sent

    private func snapshot() -> [String: Any] {
        let g = Game.shared
        let s = g.data
        let p = s.pet
        let now = g.simNow
        let installed = d.object(forKey: "stats.installed") as? Date ?? Date()
        var pet: [String: Any] = [
            "species": p.species.rawValue, "stage": p.stage.rawValue, "alive": p.alive,
            "age_days": (p.ageDays(now) * 10).rounded() / 10, "mistakes": p.careMistakes,
            "health": Int(p.health), "hunger": Int(p.hunger), "happy": Int(p.happy),
            "weight": p.weight, "sick": p.sick, "poops": p.poops, "asleep": p.asleep,
        ]
        if let h = p.hat { pet["hat"] = h }
        if let f = p.form { pet["form"] = f }
        if p.youth != nil { pet["youth"] = true }
        return [
            "installed": Self.dayString(installed),
            "generation": p.generation,
            "eggs": s.eggsLaid,
            "pet": pet,
            "album": s.album.count,
            "album_species": Array(Set(s.album.map(\.species.rawValue))).sorted(),
            "seen": s.seen,
            "coins": s.coins,
            "energy": s.boxes ?? 0,
            "streak": s.streak ?? 0,
            "steps_today": g.stepsToday,
            "games_won": s.gamesWon,
            "played_today": s.playedDay == Self.gameDay ? (s.played ?? []) : [],
            "best": s.arcade ?? [:],
            "hats": s.owned.filter { $0.hasPrefix("hat_") }.count,
            "toys": s.owned.filter { Item.find($0)?.kind == .toy }.count,
            "powers": s.owned.filter { Item.find($0)?.kind == .power },
            "packs_bought": (d.stringArray(forKey: "coins.credited") ?? []).count,
            "plus": Plus.shared.active,
            "plus_paid": Plus.shared.subscribed,
            "friends": s.friends.count,
            "together": s.share != nil,
            "widgets": widgets,
            "notifications": Prefs.shared.notifications,
            "speed": s.speed,
        ]
    }

    private static var gameDay: String { Game.day(Date()) }

    private static var channel: String {
        #if DEBUG
        return "debug"
        #else
        return Distribution.isTestFlight ? "testflight" : "appstore"
        #endif
    }

    /// "iPhone17,1", "iPad14,8"…
    private static var model: String {
        var u = utsname()
        uname(&u)
        let id = withUnsafeBytes(of: &u.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        if id == "x86_64" || id == "arm64" { return "Simulator" }
        return id
    }
}
