import Foundation
import CloudKit
import UIKit

/// Where a shared pet lives in iCloud, and whose it is.
struct PetShare: Codable, Equatable {
    var record: String
    var zone: String
    var owner: String
    var mine: Bool
    var url: String?
    var since: Date
}

/// Someone looking after a shared pet: the owner, or a friend who joined. Each phone writes its
/// own line (with the name its owner chose), so everyone can see who's looking after the pet.
struct Member: Codable, Identifiable, Equatable {
    var id: String           // their iCloud user record (anonymous to the app: a random-looking id)
    var name: String
    var owner: Bool
    var joined: Date
    var changed: Date        // the last time their phone sent anything
    var gone: Bool?          // they left
    var avatar: String?      // their pixel face (Avatar.code)
}

/// One thing someone did for a shared pet ("Sam fed it"), for the "while you were away" summary.
struct Deed: Codable, Identifiable, Equatable {
    var id = UUID()
    var who: String          // their member id
    var name: String
    var what: String         // fed, snack, cleaned, medicine, light, taught, played, stroked, walked
    var at: Date
}

/// What goes up to iCloud: the pet and the game clock it was saved at, so the other phone can
/// run the clock on from there, who's looking after it, and what each of them did lately.
private struct Snapshot: Codable {
    var pet: Pet
    var simNow: Date
    var stepped: Date
    var real: Date
    var by: String
    var members: [Member]?
    var removed: [String]?
    var log: [Deed]?
}

/// Looking after one pet together: the pet is kept in iCloud (an Apple share, the same thing
/// Notes and Reminders use), so no account or sign-in beyond the phone's own iCloud. The owner
/// shares it with up to five friends; each scans the code and chooses to swap their pet for it or
/// to give it a tab of its own. After that, whatever anyone does shows up on every phone. If two
/// of you do something at the same moment, both count: changes are merged stat by stat. The owner
/// sees who's looking after it and can remove anyone; a friend can leave whenever they like.
@MainActor
@Observable
final class CoParent {
    static let shared = CoParent()

    /// Turned on in the build once the iCloud container is set up (project.yml).
    static var enabled: Bool { Bundle.main.object(forInfoDictionaryKey: "TamaCloudKit") as? Bool == true }

    /// The most friends one pet can be shared with (besides its owner).
    static let maxFriends = 5

    var busy = false
    var problem: String?
    var lastSync: Date?
    /// A share someone opened, waiting for a yes.
    var pending: CKShare.Metadata?
    var pendingName: String?
    /// Who looks after the pet on screen, and who the owner removed.
    var members: [Member] = [] {
        // Remembered per pet, so swiping back to a shared pet shows its friends at once.
        didSet {
            guard !members.isEmpty, members != oldValue, let r = game.data.share?.record,
                  let raw = try? JSONEncoder().encode(members) else { return }
            UserDefaults.standard.set(raw, forKey: "co.members." + r)
        }
    }
    var removed: [String] = []
    /// This phone's iCloud user (to find our own line in `members`).
    private(set) var me: String?
    /// What everyone did lately (the newest 80, from the last three days).
    private var log: [Deed] = []
    /// The app just came to the front: the next news is a summary, not a passing message.
    private var justOpened = true

    /// The name friends see for you.
    var myName: String {
        get { UserDefaults.standard.string(forKey: "co.name") ?? "" }
        set {
            UserDefaults.standard.set(String(newValue.prefix(20)), forKey: "co.name")
            CloudSave.shared.profileChanged()
            if let i = members.firstIndex(where: { $0.id == me }) { members[i].name = shownName; changed() }
        }
    }
    private var shownName: String {
        let n = myName.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? L.t("friend_anon") : n
    }

    /// Friends looking after the pet now (not the owner, not anyone who left or was removed).
    var friends: [Member] { members.filter { !$0.owner && $0.gone != true && !removed.contains($0.id) } }
    var owner: Member? { members.first { $0.owner } }

    @ObservationIgnored private var base: Pet?
    @ObservationIgnored private var lastSeen: Date?
    @ObservationIgnored private var pushTask: Task<Void, Never>?
    @ObservationIgnored private var poll: Task<Void, Never>?

    private static let containerID = "iCloud.com.ralphgeb.bounce"
    private var container: CKContainer { CKContainer(identifier: Self.containerID) }
    private let type = "SharedPet"

    var game: Game { Game.shared }
    var active: Bool { Self.enabled && game.data.share != nil }

    private func whoAmI() async -> String? {
        if let me { return me }
        if let saved = UserDefaults.standard.string(forKey: "co.me") { me = saved; return saved }
        guard let id = try? await container.userRecordID() else { return nil }
        me = id.recordName
        UserDefaults.standard.set(id.recordName, forKey: "co.me")
        return me
    }

    #if DEBUG
    /// Screenshots: who's looking after the pet, without iCloud.
    func demo(members m: [Member], me id: String) {
        members = m
        me = id
        lastSync = Date()
        UserDefaults.standard.set(m.first { $0.id == id }?.name, forKey: "co.name")
    }
    #endif

    // MARK: Starting and joining

    /// Puts this pet in iCloud and returns the link to share (shown as a QR code).
    func startSharing() async -> URL? {
        Stats.shared.tap("together_start")
        guard Self.enabled else { return nil }
        if let s = game.data.share, let u = s.url.flatMap(URL.init(string:)) { return u }
        busy = true
        defer { busy = false }
        do {
            let db = container.privateCloudDatabase
            let zoneID = CKRecordZone.ID(zoneName: "Pets", ownerName: CKCurrentUserDefaultName)
            _ = try await db.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
            let id = await whoAmI() ?? "owner"
            members = [Member(id: id, name: shownName, owner: true, joined: Date(), changed: Date())]
            removed = []
            let rid = CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID)
            let rec = CKRecord(recordType: type, recordID: rid)
            fill(rec, snapshot())
            let share = CKShare(rootRecord: rec)
            share[CKShare.SystemFieldKey.title] = game.pet.name as CKRecordValue
            share.publicPermission = .readWrite
            let (saved, _) = try await db.modifyRecords(saving: [rec, share], deleting: [])
            // Each record answers on its own: show the pet's or the share's own error, with its number.
            // ("Batch failed" on one only means the other one failed: show the one that did.)
            var failures: [Error] = []
            for id in [share.recordID, rid] { if case .failure(let e)? = saved[id] { failures.append(e) } }
            if let e = failures.first(where: { ($0 as? CKError)?.code != .batchRequestFailed }) ?? failures.first {
                problem = describe(e)
                return nil
            }
            guard case .success(let r)? = saved[share.recordID], let s = r as? CKShare, let url = s.url else {
                problem = L.t("share_failed") + " (no link)"
                return nil
            }
            game.setShare(PetShare(record: rid.recordName, zone: zoneID.zoneName, owner: zoneID.ownerName, mine: true,
                                   url: url.absoluteString, since: Date()))
            base = game.pet
            lastSeen = Date()
            startPolling()
            return url
        } catch {
            problem = describe(error)
            return nil
        }
    }

    /// A link from a QR code or a message: asks first, then joins.
    func open(url: URL) async {
        guard Self.enabled else { problem = L.t("share_off"); return }
        busy = true
        defer { busy = false }
        do {
            let meta = try await container.shareMetadata(for: url)
            offer(meta)
        } catch {
            problem = describe(error)
            game.say(problem ?? "")
        }
    }

    /// From iOS, when a share link was tapped outside the app.
    func offer(_ meta: CKShare.Metadata) {
        guard meta.participantRole != .owner else { game.say(L.t("share_yours")); return }
        if let root = meta.hierarchicalRootRecordID, game.hasShared(record: root.recordName) {
            game.say(L.t("share_already"))
            return
        }
        pending = meta
        pendingName = meta.share[CKShare.SystemFieldKey.title] as? String
    }

    /// Yes. `replace`: the shared pet takes the place of the one on screen; otherwise it gets a tab.
    /// Takes the invitation at once (the alert clears `pending` as it closes), then joins.
    func acceptPending(replace: Bool) {
        guard let meta = pending else { return }
        pending = nil
        game.say(L.t("joining", pendingName ?? "Kibi"))
        Task { await join(meta, replace: replace) }
    }

    private func join(_ meta: CKShare.Metadata, replace: Bool) async {
        busy = true
        defer { busy = false }
        do {
            _ = try await container.accept(meta)
            guard let rootID = meta.hierarchicalRootRecordID ?? meta.rootRecord?.recordID else {
                problem = L.t("share_failed")
                game.say(problem ?? "")
                return
            }
            let rec = try await container.sharedCloudDatabase.record(for: rootID)
            guard let snap = read(rec) else { problem = L.t("share_failed"); return }
            let id = await whoAmI() ?? UUID().uuidString
            let others = (snap.members ?? []).filter { !$0.owner && $0.gone != true && !(snap.removed ?? []).contains($0.id) && $0.id != id }
            if (snap.removed ?? []).contains(id) || others.count >= Self.maxFriends {
                // Removed by the owner, or five friends already: say so, and step out of the share again.
                problem = L.t((snap.removed ?? []).contains(id) ? "share_blocked" : "share_full5", pendingName ?? snap.pet.name, Self.maxFriends)
                game.say(problem ?? "")
                if let shareID = rec.share?.recordID { _ = try? await container.sharedCloudDatabase.modifyRecords(saving: [], deleting: [shareID]) }
                return
            }
            if replace { await leaveCloud() }
            poll?.cancel()
            game.joinShared(snap.pet, simNow: snap.simNow, stepped: snap.stepped, real: snap.real,
                            share: PetShare(record: rootID.recordName, zone: rootID.zoneID.zoneName, owner: rootID.zoneID.ownerName,
                                            mine: false, url: meta.share.url?.absoluteString, since: Date()),
                            replace: replace)
            members = (snap.members ?? []).filter { $0.id != id }
            members.append(Member(id: id, name: shownName, owner: false, joined: Date(), changed: Date()))
            if !members.contains(where: { $0.owner }) {
                // Shared from an older Kibi: the owner's line isn't there yet.
                members.insert(Member(id: "owner", name: L.t("owner_anon"), owner: true, joined: Date(), changed: Date()), at: 0)
            }
            removed = snap.removed ?? []
            log = snap.log ?? []
            UserDefaults.standard.set(Date(), forKey: "co.seen." + rootID.recordName)   // old news isn't news
            base = snap.pet
            lastSeen = rec["updated"] as? Date
            pushNow()
            startPolling()
            Stats.shared.tap(replace ? "together_join_replace" : "together_join_tab")
            Sound.shared.play("win")
            game.say(L.t(replace ? "joined_toast_one" : "joined_toast", snap.pet.name))
        } catch {
            problem = describe(error)
            game.say(problem ?? "")
        }
    }

    func declinePending() {
        pending = nil
        pendingName = nil
    }

    /// Stops looking after the pet on screen together. The owner keeps it (the share is deleted, so
    /// nobody else can reach it); a friend who leaves loses that tab.
    func leave() async {
        guard game.data.share != nil else { return }
        poll?.cancel()
        await leaveCloud()
        game.leaveShared()
        reset()
        startPolling()
    }

    /// The iCloud half of leaving the pet on screen: the owner deletes the share; a friend marks
    /// their line as gone and steps out of the share.
    private func leaveCloud() async {
        guard let s = game.data.share else { return }
        pushTask?.cancel()
        let id = recordID(s)
        if s.mine {
            if let rec = try? await container.privateCloudDatabase.record(for: id), let shareRef = rec.share {
                _ = try? await container.privateCloudDatabase.modifyRecords(saving: [], deleting: [shareRef.recordID])
            }
        } else {
            if let i = members.firstIndex(where: { $0.id == me }) {
                members[i].gone = true
                members[i].changed = Date()
                await push(s, snapshot())
            }
            if let rec = try? await container.sharedCloudDatabase.record(for: id), let shareRef = rec.share {
                _ = try? await container.sharedCloudDatabase.modifyRecords(saving: [], deleting: [shareRef.recordID])
            }
        }
    }

    /// The owner takes a friend off the pet: their Kibi lets go of it the next time it looks.
    func remove(_ m: Member) async {
        guard let s = game.data.share, s.mine, !m.owner else { return }
        if !removed.contains(m.id) { removed.append(m.id) }
        await push(s, snapshot())
        Stats.shared.tap("together_remove")
        // Also take them off Apple's share (best effort: the list above is what Kibi goes by).
        let db = container.privateCloudDatabase
        if let rec = try? await db.record(for: recordID(s)), let ref = rec.share,
           let share = try? await db.record(for: ref.recordID) as? CKShare,
           let p = share.participants.first(where: { $0.userIdentity.userRecordID?.recordName == m.id }) {
            share.removeParticipant(p)
            _ = try? await db.modifyRecords(saving: [share], deleting: [])
        }
    }

    // MARK: Keeping in step

    /// Called after anything is done for the pet: sends it up shortly (a burst of taps is one send).
    func changed() {
        guard active else { return }
        pushTask?.cancel()
        pushTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.4))
            if Task.isCancelled { return }
            pushNow()
        }
    }

    /// Sends the pet on screen now (before switching to another tab).
    func flush() {
        guard active, pushTask != nil else { return }
        pushTask?.cancel()
        pushTask = nil
        pushNow()
    }

    private func pushNow() {
        guard let s = game.data.share else { return }
        let snap = snapshot()
        Task { await push(s, snap) }
    }

    /// Another pet is on screen: start again with that one.
    func switched() {
        poll?.cancel()
        reset()
        startPolling()
    }

    private func reset() {
        base = nil
        log = []
        lastSeen = nil
        members = []
        removed = []
        problem = nil
        lastSync = nil
    }

    /// Checks for the other phones' changes every few seconds while the app is open (every 3
    /// seconds while someone else was just active, 6 when it's quiet).
    func startPolling() {
        guard active, UserDefaults.standard.string(forKey: "demo") == nil else { return }
        if members.isEmpty, let r = game.data.share?.record, let raw = UserDefaults.standard.data(forKey: "co.members." + r),
           let list = try? JSONDecoder().decode([Member].self, from: raw) {
            members = list         // the last list we saw, until iCloud answers
        }
        poll?.cancel()
        poll = Task { @MainActor in
            while !Task.isCancelled {
                await pull()
                let busy = members.contains { $0.id != me && Date().timeIntervalSince($0.changed) < 120 }
                try? await Task.sleep(for: .seconds(busy ? 3 : 6))
            }
        }
    }

    /// The app came to the front: catch up now, and sum up what friends did meanwhile.
    func opened() {
        justOpened = true
        startPolling()
    }

    /// Something done for the shared pet on screen, for the friends' summary.
    func note(_ what: String) {
        guard active else { return }
        // Counted here at once, even before iCloud has said who we are (friends see it once it has).
        game.tally("@me", what)
        guard let me else { return }
        log.append(Deed(who: me, name: shownName, what: what, at: Date()))
        trimLog()
    }

    private func trimLog() {
        let cutoff = Date().addingTimeInterval(-3 * 86400)
        log = Array(log.filter { $0.at > cutoff }.sorted { $0.at < $1.at }.suffix(80))
    }

    /// Everything friends did that this phone hasn't shown yet: a summary card when you've just
    /// opened the app, otherwise a passing message ("Sam fed Uni").
    private func report(_ remote: [Deed], record: String) {
        let key = "co.seen." + record
        let seen = UserDefaults.standard.object(forKey: key) as? Date ?? .distantPast
        let fresh = remote.filter { $0.who != me && $0.at > seen }.sorted { $0.at < $1.at }
        let wasOpening = justOpened
        justOpened = false
        guard let last = fresh.last else { return }
        UserDefaults.standard.set(last.at, forKey: key)
        for d in fresh { game.tally(d.name, d.what) }
        let pet = game.pet.name
        if wasOpening && fresh.count > 1 {
            var order: [String] = []
            var byName: [String: [String: Int]] = [:]
            for d in fresh {
                if byName[d.name] == nil { order.append(d.name) }
                byName[d.name, default: [:]][d.what, default: 0] += 1
            }
            let lines = order.map { n in AwayLine(name: n, deeds: byName[n] ?? [:]) }
            game.showAway(AwayReport(pet: pet, since: fresh.first?.at ?? Date(), lines: lines))
        } else {
            game.say(L.t("deed_toast", last.name, L.t("deed." + last.what), pet))
        }
    }

    func stopPolling() { poll?.cancel() }

    private func database(_ s: PetShare) -> CKDatabase {
        s.mine ? container.privateCloudDatabase : container.sharedCloudDatabase
    }

    private func recordID(_ s: PetShare) -> CKRecord.ID {
        CKRecord.ID(recordName: s.record, zoneID: CKRecordZone.ID(zoneName: s.zone, ownerName: s.owner))
    }

    func pull() async {
        guard let s = game.data.share else { return }
        _ = await whoAmI()
        do {
            let rec = try await database(s).record(for: recordID(s))
            guard game.data.share?.record == s.record else { return }      // switched meanwhile
            guard let snap = read(rec), let updated = rec["updated"] as? Date else { return }
            lastSync = Date()
            problem = nil
            members = Self.mergeMembers(members, snap.members ?? [])
            removed = Array(Set(removed).union(snap.removed ?? []))
            log = Self.mergeLog(log, snap.log ?? [])
            report(snap.log ?? [], record: s.record)
            if !s.mine, let me, removed.contains(me) {
                // The owner took us off this pet.
                if let shareRef = rec.share { _ = try? await container.sharedCloudDatabase.modifyRecords(saving: [], deleting: [shareRef.recordID]) }
                let name = game.pet.name
                game.leaveShared()
                reset()
                game.say(L.t("share_removed", name))
                startPolling()
                return
            }
            if let me, !members.contains(where: { $0.id == me }) {
                // Shared before names were kept: add our own line.
                members.append(Member(id: me, name: shownName, owner: s.mine, joined: s.since, changed: Date()))
                changed()
            }
            if let seen = lastSeen, updated <= seen { return }
            // Someone else changed it. Keep anything done here since we last looked, on top.
            let merged = base.map { Self.merge(base: $0, local: game.pet, remote: snap.pet) } ?? snap.pet
            game.adoptShared(merged, simNow: snap.simNow, stepped: snap.stepped, real: snap.real)
            base = snap.pet
            lastSeen = updated
            if merged != snap.pet { changed() }
        } catch let e as CKError where e.code == .unknownItem || e.code == .zoneNotFound || e.code == .userDeletedZone {
            // The owner stopped sharing: that tab goes.
            guard !s.mine, game.data.share?.record == s.record else { return }
            let name = game.pet.name
            game.leaveShared()
            reset()
            game.say(L.t("share_ended", name))
            startPolling()
        } catch {
            problem = describe(error)
        }
    }

    /// Sends a pet up. If it changed on another phone meanwhile, both sets of changes are merged
    /// first; the result goes to the pet on screen, or to its tab if you've switched since.
    private func push(_ s: PetShare, _ local: Snapshot) async {
        let db = database(s)
        var snap = local
        for _ in 0..<3 {
            do {
                let rec = try await db.record(for: recordID(s))
                let remote = read(rec)
                if let r = remote, let updated = rec["updated"] as? Date, let seen = lastSeen, updated > seen, let b = base {
                    // Changed on another phone since we last looked: merge first.
                    snap.pet = Self.merge(base: b, local: local.pet, remote: r.pet)
                    // Both are on our clock now (see read): ours carries on.
                    snap.simNow = local.simNow
                    snap.stepped = local.stepped
                }
                snap.members = Self.mergeMembers(local.members ?? [], remote?.members ?? [])
                snap.removed = Array(Set(local.removed ?? []).union(remote?.removed ?? []))
                snap.log = Self.mergeLog(local.log ?? [], remote?.log ?? [])
                fill(rec, snap)
                _ = try await db.modifyRecords(saving: [rec], deleting: [], savePolicy: .ifServerRecordUnchanged)
                if game.data.share?.record == s.record {
                    if snap.pet != game.pet && snap.pet != local.pet {
                        // The merge keeps our own clock (never the later of the two: one phone that
                        // once ran fast would pull everyone's nights out of line).
                        game.adoptShared(snap.pet, simNow: game.simNow, stepped: game.data.stepped, real: Date())
                    }
                    base = snap.pet
                    lastSeen = rec["updated"] as? Date
                    members = snap.members ?? members
                    removed = snap.removed ?? removed
                    log = snap.log ?? log
                    lastSync = Date()
                    problem = nil
                } else {
                    game.updateSlot(record: s.record, pet: snap.pet)
                }
                return
            } catch let e as CKError where e.code == .serverRecordChanged {
                continue
            } catch {
                if game.data.share?.record == s.record { problem = describe(error) }
                return
            }
        }
    }

    /// The pet on screen and who's looking after it, ready to send (our own line marked as just now).
    private func snapshot() -> Snapshot {
        var m = members
        if let me, let i = m.firstIndex(where: { $0.id == me }) {
            m[i].changed = Date()
            m[i].name = shownName
            m[i].avatar = Avatar.mine?.code
        }
        return Snapshot(pet: game.pet, simNow: game.simNow, stepped: game.data.stepped, real: game.data.lastReal,
                        by: UIDevice.current.name, members: m, removed: removed, log: log)
    }

    /// Both logs together, each deed once, newest 80.
    static func mergeLog(_ a: [Deed], _ b: [Deed]) -> [Deed] {
        var seen = Set<UUID>()
        let cutoff = Date().addingTimeInterval(-3 * 86400)
        let all = (a + b).filter { seen.insert($0.id).inserted && $0.at > cutoff }.sorted { $0.at < $1.at }
        return Array(all.suffix(80))
    }

    /// Both lists of who's looking after the pet: for each person, the line their phone changed last.
    static func mergeMembers(_ a: [Member], _ b: [Member]) -> [Member] {
        var out: [Member] = []
        for m in a + b {
            if let i = out.firstIndex(where: { $0.id == m.id }) {
                if m.changed > out[i].changed { out[i] = m }
            } else {
                out.append(m)
            }
        }
        return out.sorted { ($0.owner ? 0 : 1, $0.joined) < ($1.owner ? 0 : 1, $1.joined) }
    }

    private func fill(_ rec: CKRecord, _ snap: Snapshot) {
        rec["snapshot"] = (try? JSONEncoder().encode(snap)) as CKRecordValue?
        rec["updated"] = Date() as CKRecordValue
    }

    private func read(_ rec: CKRecord) -> Snapshot? {
        guard let raw = rec["snapshot"] as? Data,
              var snap = try? JSONDecoder().decode(Snapshot.self, from: raw) else { return nil }
        // Brought onto this phone's game clock as it's read: the other phone's clock can be
        // somewhere else (it once ran fast, or it's an older version that took the later of two
        // clocks). Every moment in the pet's life moves by the difference, so it keeps its age and
        // needs, and nothing here ever moves our own clock.
        guard game.speed == 1 else { return snap }
        let now = Date()
        let theirs = snap.simNow.addingTimeInterval(max(0, now.timeIntervalSince(min(snap.real, now))))
        let off = game.simNow.addingTimeInterval(max(0, now.timeIntervalSince(game.data.lastReal))).timeIntervalSince(theirs)
        if abs(off) > 1 {
            snap.pet.shift(by: off)
            snap.stepped = snap.stepped.addingTimeInterval(off)
        }
        snap.simNow = theirs.addingTimeInterval(off)
        snap.real = now
        return snap
    }

    /// A three-way merge: what changed here since we last synced is added on top of what the
    /// other phone did. Stats add up; switches take whichever side changed them.
    static func merge(base: Pet, local: Pet, remote: Pet) -> Pet {
        var p = remote
        func num(_ k: WritableKeyPath<Pet, Double>) {
            let d = local[keyPath: k] - base[keyPath: k]
            if abs(d) > 0.01 { p[keyPath: k] = max(0, min(100, remote[keyPath: k] + d)) }
        }
        for k in [\Pet.hunger, \Pet.happy, \Pet.energy, \Pet.hygiene, \Pet.health, \Pet.discipline] { num(k) }
        if local.weight != base.weight { p.weight = max(1, remote.weight + local.weight - base.weight) }
        if local.poops != base.poops { p.poops = min(remote.poops, local.poops) }
        if local.sick != base.sick { p.sick = local.sick; p.doses = local.doses }
        if local.lightsOff != base.lightsOff { p.lightsOff = local.lightsOff }
        if local.asleep != base.asleep { p.asleep = local.asleep }
        if local.tantrum != base.tantrum { p.tantrum = local.tantrum }
        if local.hat != base.hat { p.hat = local.hat }
        if local.name != base.name && !local.name.isEmpty { p.name = local.name }
        if local.lastTouched > remote.lastTouched { p.lastTouched = local.lastTouched }
        if local.calls != base.calls {
            // A call answered here is answered for both.
            p.calls = p.calls.filter { local.calls[$0.key] != nil || base.calls[$0.key] == nil }
        }
        return p
    }

    /// What went wrong, in words, with Apple's error number at the end so a tester can report it.
    private func describe(_ error: Error) -> String {
        var e = error as? CKError
        // A batch that failed reports the first item's own error inside.
        if let p = e, p.code == .partialFailure,
           let inner = p.partialErrorsByItemID?.values.first(where: { ($0 as? CKError)?.code != .batchRequestFailed }) as? CKError {
            e = inner
        }
        guard let e else { return L.t("share_failed") + " (\((error as NSError).domain) \((error as NSError).code))" }
        let words: String
        switch e.code {
        case .notAuthenticated: words = L.t("share_icloud")
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            words = L.t("share_offline")
        case .serverRejectedRequest, .invalidArguments, .badContainer, .missingEntitlement, .permissionFailure,
             .unknownItem, .constraintViolation:
            words = L.t("share_setup")
        case .quotaExceeded: words = L.t("share_full")
        default: words = L.t("share_failed")
        }
        // Apple's own words too (TestFlight only), so a tester can send exactly what iCloud said.
        var detail = ""
        if Distribution.isTestFlight {
            let msg = (e.userInfo[NSLocalizedDescriptionKey] as? String) ?? e.localizedDescription
            detail = "\n" + String(msg.prefix(220))
        }
        return words + " (iCloud \(e.code.rawValue))" + detail
    }
}
