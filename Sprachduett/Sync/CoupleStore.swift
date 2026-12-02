@preconcurrency import CloudKit
import DuettContent
import DuettCore
import Foundation
import Observation

/// Paar-Stand für die UI. Spricht über `CoupleSyncing` mit CloudKit oder dem simulierten Partner.
@MainActor
@Observable
final class CoupleStore {
    private(set) var snapshot: CoupleSnapshot
    private(set) var pairing: PairingStatus = .solo
    private(set) var isSyncing = false
    private(set) var lastSync: Date?
    var errorMessage: String?
    private(set) var sync: (any CoupleSyncing)?
    private(set) var inviteURL: URL?

    /// Eigene Member-ID (aus dem Profil).
    var myID: String
    /// Aktuell gelernte Sprache. Serien, Duelle und Story gelten je Sprache.
    var packID: String = legacyPackID
    /// Neue eingehende Stupser/Ereignisse.
    var onIncoming: ((NudgeRecord) -> Void)?

    @ObservationIgnored private let cacheURL: URL
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var lastSeenIncoming: Date
    @ObservationIgnored private var pollTask: Task<Void, Never>?

    init(myID: String, sync: (any CoupleSyncing)?, defaults: UserDefaults = .standard, cacheName: String = "couple.json") {
        self.myID = myID
        self.sync = sync
        self.defaults = defaults
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        cacheURL = dir.appendingPathComponent(cacheName)
        if let data = try? Data(contentsOf: cacheURL), let cached = try? JSONDecoder().decode(CoupleSnapshot.self, from: data) {
            snapshot = cached
        } else {
            snapshot = .empty
        }
        lastSeenIncoming = defaults.object(forKey: "couple.lastSeenIncoming") as? Date ?? .now
        if sync?.isSimulated == true { pairing = .paired(role: .a) }
    }

    // MARK: Abgeleitet

    var partner: MemberSnapshot? {
        snapshot.partner(of: myID, packID: packID, weekKey: WeekKey(.now).rawValue)
    }
    var duels: [DuelRecord] { snapshot.duels(packID: packID) }
    var storyTurns: [StoryTurnRecord] { snapshot.storyTurns(packID: packID) }
    var isSimulated: Bool { sync?.isSimulated ?? false }
    var isPaired: Bool { pairing.isPaired }
    var role: CoupleRole { pairing.role }

    var incomingNudges: [NudgeRecord] {
        snapshot.nudges.filter { $0.toMemberID == myID || ($0.fromMemberID != myID && $0.toMemberID.isEmpty) }
    }

    var openDuels: [DuelRecord] {
        duels.filter { duel in
            if case .finished = snapshot.status(of: duel, me: myID) { return false }
            return true
        }
    }

    var finishedDuels: [DuelRecord] {
        duels.filter { duel in
            if case .finished = snapshot.status(of: duel, me: myID) { return true }
            return false
        }
    }

    // MARK: Steuerung

    func use(_ newSync: (any CoupleSyncing)?) {
        sync = newSync
        snapshot = .empty
        persist()
        pairing = newSync?.isSimulated == true ? .paired(role: .a) : .solo
    }

    func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                let interval: UInt64 = (self?.isSimulated ?? false) ? 15 : 90
                try? await Task.sleep(nanoseconds: interval * 1_000_000_000)
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    /// Holt Stand und Änderungen. Liefert true, wenn neue Daten kamen.
    @discardableResult
    func refresh() async -> Bool {
        guard let sync, !isSyncing else { return false }
        isSyncing = true
        defer { isSyncing = false }
        let status = await sync.status()
        pairing = status
        if case .invited(let url) = status, let url { inviteURL = url }
        switch status {
        case .paired, .invited: break
        case .solo, .unavailable: return false
        }
        do {
            let changes = try await sync.fetchChanges()
            let before = snapshot
            apply(changes)
            lastSync = .now
            errorMessage = nil
            if status.isPaired { try? await sync.subscribe() }
            announceIncoming()
            persist()
            return before != snapshot
        } catch {
            errorMessage = Self.describe(error)
            return false
        }
    }

    func apply(_ changes: [SyncChange]) {
        for change in changes {
            switch change {
            case .upsert(let r): upsertLocal(r)
            case .delete(let name): snapshot.remove(recordName: name)
            }
        }
    }

    private func upsertLocal(_ r: SyncRecord) {
        switch r {
        case .member(let m): snapshot.upsert(member: m)
        case .duel(let d): snapshot.upsert(duel: d)
        case .duelResult(let x): snapshot.upsert(result: x)
        case .storyTurn(let t): snapshot.upsert(turn: t)
        case .nudge(let n): snapshot.upsert(nudge: n)
        case .writing(let w): snapshot.upsert(writing: w)
        case .feedback(let f): snapshot.upsert(feedback: f)
        }
    }

    private func announceIncoming() {
        let fresh = incomingNudges.filter { $0.createdAt > lastSeenIncoming }.sorted { $0.createdAt < $1.createdAt }
        guard let newest = fresh.last else { return }
        lastSeenIncoming = newest.createdAt
        defaults.set(lastSeenIncoming, forKey: "couple.lastSeenIncoming")
        for n in fresh { onIncoming?(n) }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(snapshot) { try? data.write(to: cacheURL, options: .atomic) }
    }

    /// Speichert lokal sofort und schickt im Hintergrund an den Sync.
    private func send(_ records: [SyncRecord]) async {
        for r in records { upsertLocal(r) }
        persist()
        guard let sync, isPaired || isSimulated else { return }
        do {
            try await sync.save(records)
        } catch {
            errorMessage = Self.describe(error)
        }
    }

    // MARK: Aktionen

    func publish(member: MemberSnapshot) async {
        if let existing = snapshot.member(member.memberID, packID: member.pack) {
            var a = existing
            var b = member
            a.updatedAt = .distantPast
            b.updatedAt = .distantPast
            if a == b { return }
        }
        await send([.member(member)])
    }

    func createInvite(ownerName: String) async -> URL? {
        guard let sync else { return nil }
        do {
            let url = try await sync.createInvite(ownerName: ownerName)
            inviteURL = url
            if let stable = await sync.stableMemberID() { myID = stable }
            pairing = await sync.status()
            return url
        } catch {
            errorMessage = Self.describe(error)
            return nil
        }
    }

    func accept(_ metadata: CKShare.Metadata) async {
        guard let cloud = sync as? CloudKitCoupleSync else { return }
        do {
            try await cloud.accept(metadata)
            if let stable = await cloud.stableMemberID() { myID = stable }
            await refresh()
        } catch {
            errorMessage = Self.describe(error)
        }
    }

    func leave() async {
        guard let sync else { return }
        do {
            try await sync.leave()
        } catch {
            errorMessage = Self.describe(error)
        }
        snapshot = .empty
        inviteURL = nil
        persist()
        pairing = await sync.status()
    }

    func createDuel(lessonIDs: [String], packVersion: String) async -> DuelRecord {
        let duel = DuelRecord(duelID: UUID().uuidString, createdBy: myID, seed: UInt64.random(in: 1...UInt64.max),
                              packVersion: packVersion, lessonIDs: lessonIDs, createdAt: .now, packID: packID)
        var records: [SyncRecord] = [.duel(duel)]
        if let partner {
            records.append(.nudge(NudgeRecord(id: UUID().uuidString, fromMemberID: myID, toMemberID: partner.memberID,
                                              kind: .duelInvite, message: String(localized: "Neue Duell-Challenge! ⚡️"),
                                              createdAt: .now)))
        }
        await send(records)
        return duel
    }

    func submit(result: DuelResultRecord) async {
        await send([.duelResult(result)])
    }

    func completeStoryScene(chapterID: String, sceneID: String, choiceID: String?, sceneTitle: String) async {
        var records: [SyncRecord] = [.storyTurn(StoryTurnRecord(chapterID: chapterID, sceneID: sceneID, memberID: myID,
                                                                choiceID: choiceID, completedAt: .now,
                                                                packID: packID))]
        if let partner {
            records.append(.nudge(NudgeRecord(id: UUID().uuidString, fromMemberID: myID, toMemberID: partner.memberID,
                                              kind: .storyTurn,
                                              message: String(localized: "„\(sceneTitle)“ ist gelöst – du bist dran!"),
                                              createdAt: .now)))
        }
        await send(records)
    }

    var writings: [WritingRecord] { snapshot.writings(packID: packID) }

    func submitWriting(promptID: String, text: String) async {
        let w = WritingRecord(id: UUID().uuidString, packID: packID, promptID: promptID, authorID: myID, text: text,
                              createdAt: .now)
        var records: [SyncRecord] = [.writing(w)]
        if let partner {
            records.append(.nudge(NudgeRecord(id: UUID().uuidString, fromMemberID: myID, toMemberID: partner.memberID,
                                              kind: .cheer, message: String(localized: "Neuer Text zum Korrigieren ✍️"),
                                              createdAt: .now)))
        }
        await send(records)
    }

    func submitFeedback(for writing: WritingRecord, stars: Int, correctedText: String, comment: String) async {
        let f = WritingFeedbackRecord(writingID: writing.id, reviewerID: myID, stars: stars, correctedText: correctedText,
                                      comment: comment, createdAt: .now)
        await send([.feedback(f), .nudge(NudgeRecord(id: UUID().uuidString, fromMemberID: myID, toMemberID: writing.authorID,
                                                     kind: .cheer, message: String(localized: "Dein Text wurde korrigiert ✅"),
                                                     createdAt: .now))])
    }

    func sendNudge(message: String) async {
        guard let partner else { return }
        await send([.nudge(NudgeRecord(id: UUID().uuidString, fromMemberID: myID, toMemberID: partner.memberID,
                                       kind: .nudge, message: message, createdAt: .now))])
    }

    static func describe(_ error: Error) -> String {
        if let ck = error as? CKError {
            switch ck.code {
            case .notAuthenticated: return String(localized: "Bitte bei iCloud anmelden.")
            case .networkUnavailable, .networkFailure: return String(localized: "Keine Verbindung. Wir versuchen es später erneut.")
            case .quotaExceeded: return String(localized: "Dein iCloud-Speicher ist voll.")
            case .zoneNotFound, .userDeletedZone: return String(localized: "Die Paarung wurde aufgelöst.")
            default: return String(localized: "iCloud-Fehler (\(ck.code.rawValue)).")
            }
        }
        return error.localizedDescription
    }
}
