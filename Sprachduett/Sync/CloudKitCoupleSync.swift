@preconcurrency import CloudKit
import DuettCore
import Foundation

/// Paar-Sync über CloudKit ohne eigenen Server.
///
/// Rolle A (lädt ein) legt in der **privaten** Datenbank die Zone `Couple-<UUID>` an und teilt sie
/// zonenweit per `CKShare`. Rolle B nimmt den Link an; die Zone liegt dann in seiner **geteilten**
/// Datenbank. Beide abonnieren ihre Datenbank mit einer `CKDatabaseSubscription` (stille Pushes) und
/// holen Änderungen mit Change-Tokens.
actor CloudKitCoupleSync: CoupleSyncing {
    static let containerID = "iCloud.de.timroot.sprachduett"
    nonisolated let isSimulated = false

    private let container: CKContainer
    private let defaults: UserDefaults
    private let subscriptionID = "couple-changes"

    private enum Key {
        static let zoneName = "ck.zoneName"
        static let zoneOwner = "ck.zoneOwner"
        static let role = "ck.role"
        static let token = "ck.changeToken"
        static let subscribed = "ck.subscribed"
    }

    init(suiteName: String? = nil) {
        container = CKContainer(identifier: Self.containerID)
        defaults = suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard
    }

    // MARK: Zustand

    private var role: CoupleRole? {
        defaults.string(forKey: Key.role).flatMap(CoupleRole.init(rawValue:))
    }

    private var zoneID: CKRecordZone.ID? {
        guard let name = defaults.string(forKey: Key.zoneName) else { return nil }
        let owner = defaults.string(forKey: Key.zoneOwner) ?? CKCurrentUserDefaultName
        return CKRecordZone.ID(zoneName: name, ownerName: owner)
    }

    private var database: CKDatabase {
        role == .b ? container.sharedCloudDatabase : container.privateCloudDatabase
    }

    private func store(zone: CKRecordZone.ID, role: CoupleRole) {
        defaults.set(zone.zoneName, forKey: Key.zoneName)
        defaults.set(zone.ownerName, forKey: Key.zoneOwner)
        defaults.set(role.rawValue, forKey: Key.role)
        defaults.removeObject(forKey: Key.token)
        defaults.set(false, forKey: Key.subscribed)
    }

    private func clearState() {
        for key in [Key.zoneName, Key.zoneOwner, Key.role, Key.token, Key.subscribed] {
            defaults.removeObject(forKey: key)
        }
    }

    // MARK: CoupleSyncing

    func status() async -> PairingStatus {
        do {
            let account = try await container.accountStatus()
            guard account == .available else {
                return .unavailable(reason: String(localized: "Bitte melde dich in den Einstellungen bei iCloud an."))
            }
        } catch {
            return .unavailable(reason: error.localizedDescription)
        }
        guard let zoneID, let role else { return .solo }
        if role == .b { return .paired(role: .b) }
        // A: gekoppelt, sobald jemand die Freigabe angenommen hat.
        do {
            let share = try await fetchShare(in: zoneID)
            let joined = share?.participants.contains {
                $0.role != .owner && $0.acceptanceStatus == .accepted
            } ?? false
            if joined {
                await lockShareIfNeeded(share)
                return .paired(role: .a)
            }
            return .invited(url: share?.url)
        } catch {
            return .invited(url: nil)
        }
    }

    func stableMemberID() async -> String? {
        guard let id = try? await container.userRecordID() else { return nil }
        // recordName beginnt mit "_" – für Record-Namen gekürzt und neutralisiert.
        return "u" + id.recordName.filter { $0.isLetter || $0.isNumber }.prefix(32)
    }

    func createInvite(ownerName: String) async throws -> URL {
        let zone: CKRecordZone.ID
        if let existing = zoneID, role == .a {
            zone = existing
        } else {
            zone = CKRecordZone.ID(zoneName: "Couple-\(UUID().uuidString)", ownerName: CKCurrentUserDefaultName)
            _ = try await container.privateCloudDatabase.modifyRecordZones(saving: [CKRecordZone(zoneID: zone)], deleting: [])
            store(zone: zone, role: .a)
        }
        if let share = try await fetchShare(in: zone), let url = share.url {
            return url
        }
        let share = CKShare(recordZoneID: zone)
        share[CKShare.SystemFieldKey.title] = String(localized: "Sprachduett mit \(ownerName)")
        // Einladung per Link: wer den Link hat, darf beitreten. Nach dem Beitritt wird gesperrt.
        share.publicPermission = .readWrite
        let result = try await container.privateCloudDatabase.modifyRecords(saving: [share], deleting: [])
        if case .some(.success(let saved)) = result.saveResults[share.recordID], let savedShare = saved as? CKShare,
           let url = savedShare.url {
            return url
        }
        throw CKError(.internalError)
    }

    /// Wird vom SceneDelegate mit den Metadaten des angenommenen Links aufgerufen.
    func accept(_ metadata: CKShare.Metadata) async throws {
        _ = try await container.accept(metadata)
        store(zone: metadata.share.recordID.zoneID, role: .b)
    }

    func fetchChanges() async throws -> [SyncChange] {
        guard let zoneID else { return [] }
        var token: CKServerChangeToken? = defaults.data(forKey: Key.token).flatMap {
            try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: $0)
        }
        var changes: [SyncChange] = []
        var more = true
        while more {
            do {
                let batch = try await database.recordZoneChanges(inZoneWith: zoneID, since: token)
                for (_, result) in batch.modificationResultsByID {
                    if case .success(let mod) = result, let item = CloudKitMapping.syncRecord(from: mod.record) {
                        changes.append(.upsert(item))
                    }
                }
                for deletion in batch.deletions {
                    changes.append(.delete(recordName: deletion.recordID.recordName))
                }
                token = batch.changeToken
                more = batch.moreComing
            } catch let error as CKError where error.code == .changeTokenExpired && token != nil {
                token = nil
                defaults.removeObject(forKey: Key.token)
            } catch let error as CKError where error.code == .zoneNotFound || error.code == .userDeletedZone {
                clearState()
                throw error
            }
        }
        if let token, let data = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true) {
            defaults.set(data, forKey: Key.token)
        }
        return changes
    }

    func save(_ records: [SyncRecord]) async throws {
        guard let zoneID, !records.isEmpty else { return }
        let ckRecords = records.map { CloudKitMapping.record(for: $0, zoneID: zoneID) }
        let result = try await database.modifyRecords(saving: ckRecords, deleting: [], savePolicy: .allKeys, atomically: false)
        for (_, r) in result.saveResults {
            if case .failure(let error) = r { throw error }
        }
    }

    func subscribe() async throws {
        guard zoneID != nil, !defaults.bool(forKey: Key.subscribed) else { return }
        let sub = CKDatabaseSubscription(subscriptionID: subscriptionID)
        let info = CKSubscription.NotificationInfo()
        info.shouldSendContentAvailable = true
        sub.notificationInfo = info
        _ = try await database.modifySubscriptions(saving: [sub], deleting: [])
        defaults.set(true, forKey: Key.subscribed)
    }

    func leave() async throws {
        defer { clearState() }
        guard let zoneID, let role else { return }
        if role == .a {
            _ = try await container.privateCloudDatabase.modifyRecordZones(saving: [], deleting: [zoneID])
        } else {
            _ = try await container.sharedCloudDatabase.modifyRecordZones(saving: [], deleting: [zoneID])
        }
    }

    // MARK: Hilfen

    private func fetchShare(in zone: CKRecordZone.ID) async throws -> CKShare? {
        let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone)
        do {
            return try await database.record(for: shareID) as? CKShare
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    /// Sobald der Partner da ist, kann niemand sonst mehr über den Link beitreten.
    private func lockShareIfNeeded(_ share: CKShare?) async {
        guard let share, share.publicPermission != .none else { return }
        share.publicPermission = .none
        _ = try? await container.privateCloudDatabase.modifyRecords(saving: [share], deleting: [])
    }
}
