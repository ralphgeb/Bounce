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

/// What goes up to iCloud: the pet and the game clock it was saved at, so the other phone can
/// run the clock on from there.
private struct Snapshot: Codable {
    var pet: Pet
    var simNow: Date
    var stepped: Date
    var real: Date
    var by: String
}

/// Looking after one pet together: the pet is kept in iCloud (an Apple share, the same thing
/// Notes and Reminders use), so no account or sign-in beyond the phone's own iCloud. One of you
/// shares; the other scans the code; after that, whatever either of you does shows up on the
/// other phone. If you both do something at the same moment, both count: changes are merged
/// stat by stat, not overwritten.
@MainActor
@Observable
final class CoParent {
    static let shared = CoParent()

    /// Turned on in the build once the iCloud container is set up (project.yml).
    static var enabled: Bool { Bundle.main.object(forInfoDictionaryKey: "TamaCloudKit") as? Bool == true }

    var busy = false
    var problem: String?
    var lastSync: Date?
    /// A share someone opened, waiting for a yes.
    var pending: CKShare.Metadata?
    var pendingName: String?

    @ObservationIgnored private var base: Pet?
    @ObservationIgnored private var lastSeen: Date?
    @ObservationIgnored private var pushTask: Task<Void, Never>?
    @ObservationIgnored private var poll: Task<Void, Never>?

    private static let containerID = "iCloud.com.ralphgeb.bounce"
    private var container: CKContainer { CKContainer(identifier: Self.containerID) }
    private let type = "SharedPet"

    var game: Game { Game.shared }
    var active: Bool { Self.enabled && game.data.share != nil }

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
            let rid = CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID)
            let rec = CKRecord(recordType: type, recordID: rid)
            fill(rec)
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
            if meta.participantRole == .owner { return }
            pending = meta
            pendingName = meta.share[CKShare.SystemFieldKey.title] as? String
        } catch {
            problem = describe(error)
        }
    }

    /// From iOS, when a share link was tapped outside the app.
    func offer(_ meta: CKShare.Metadata) {
        guard meta.participantRole != .owner else { return }
        pending = meta
        pendingName = meta.share[CKShare.SystemFieldKey.title] as? String
    }

    /// Yes: your own pet waits safely aside, and the shared one comes in.
    func acceptPending() async {
        guard let meta = pending else { return }
        pending = nil
        busy = true
        defer { busy = false }
        do {
            _ = try await container.accept(meta)
            guard let rootID = meta.hierarchicalRootRecordID else { return }
            let rec = try await container.sharedCloudDatabase.record(for: rootID)
            guard let snap = read(rec) else { problem = L.t("share_failed"); return }
            game.joinShared(snap.pet, simNow: snap.simNow, stepped: snap.stepped, real: snap.real,
                            share: PetShare(record: rootID.recordName, zone: rootID.zoneID.zoneName, owner: rootID.zoneID.ownerName,
                                            mine: false, url: meta.share.url?.absoluteString, since: Date()))
            base = snap.pet
            lastSeen = rec["updated"] as? Date
            startPolling()
            Sound.shared.play("win")
        } catch {
            problem = describe(error)
        }
    }

    func declinePending() {
        pending = nil
        pendingName = nil
    }

    /// Stops looking after it together. The owner keeps the pet; whoever joined gets their own back.
    func leave() async {
        guard let s = game.data.share else { return }
        poll?.cancel()
        if s.mine {
            // Stop sharing: delete the share (the pet stays here).
            let zoneID = CKRecordZone.ID(zoneName: s.zone, ownerName: s.owner)
            if let rec = try? await container.privateCloudDatabase.record(for: CKRecord.ID(recordName: s.record, zoneID: zoneID)),
               let shareRef = rec.share {
                _ = try? await container.privateCloudDatabase.modifyRecords(saving: [], deleting: [shareRef.recordID])
            }
        }
        game.leaveShared()
        base = nil
    }

    // MARK: Keeping in step

    /// Called after anything is done for the pet: sends it up shortly (a burst of taps is one send).
    func changed() {
        guard active else { return }
        pushTask?.cancel()
        pushTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            if Task.isCancelled { return }
            await push()
        }
    }

    /// Checks for the other phone's changes every 15 seconds while the app is open.
    func startPolling() {
        guard active else { return }
        poll?.cancel()
        poll = Task { @MainActor in
            while !Task.isCancelled {
                await pull()
                try? await Task.sleep(for: .seconds(15))
            }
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
        do {
            let rec = try await database(s).record(for: recordID(s))
            guard let snap = read(rec), let updated = rec["updated"] as? Date else { return }
            lastSync = Date()
            problem = nil
            if let seen = lastSeen, updated <= seen { return }
            // Someone else changed it. Keep anything done here since we last looked, on top.
            let merged = base.map { Self.merge(base: $0, local: game.pet, remote: snap.pet) } ?? snap.pet
            game.adoptShared(merged, simNow: snap.simNow, stepped: snap.stepped, real: snap.real)
            base = snap.pet
            lastSeen = updated
            if merged != snap.pet { changed() }
        } catch let e as CKError where e.code == .unknownItem || e.code == .zoneNotFound || e.code == .userDeletedZone {
            // The owner stopped sharing: you get your own pet back.
            game.leaveShared()
            game.say(L.t("share_ended"))
        } catch {
            problem = describe(error)
        }
    }

    private func push() async {
        guard let s = game.data.share else { return }
        let db = database(s)
        for _ in 0..<3 {
            do {
                let rec = try await db.record(for: recordID(s))
                if let snap = read(rec), let updated = rec["updated"] as? Date, let seen = lastSeen, updated > seen {
                    // Changed on the other phone since we last looked: merge first.
                    let merged = base.map { Self.merge(base: $0, local: game.pet, remote: snap.pet) } ?? game.pet
                    game.adoptShared(merged, simNow: max(snap.simNow, game.simNow), stepped: max(snap.stepped, game.data.stepped), real: Date())
                }
                fill(rec)
                _ = try await db.modifyRecords(saving: [rec], deleting: [], savePolicy: .ifServerRecordUnchanged)
                base = game.pet
                lastSeen = rec["updated"] as? Date
                lastSync = Date()
                problem = nil
                return
            } catch let e as CKError where e.code == .serverRecordChanged {
                continue
            } catch {
                problem = describe(error)
                return
            }
        }
    }

    private func fill(_ rec: CKRecord) {
        let snap = Snapshot(pet: game.pet, simNow: game.simNow, stepped: game.data.stepped, real: game.data.lastReal,
                            by: UIDevice.current.name)
        rec["snapshot"] = (try? JSONEncoder().encode(snap)) as CKRecordValue?
        rec["updated"] = Date() as CKRecordValue
    }

    private func read(_ rec: CKRecord) -> Snapshot? {
        guard let raw = rec["snapshot"] as? Data else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: raw)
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
