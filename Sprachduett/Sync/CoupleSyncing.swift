import DuettCore
import Foundation

/// Ein geteilter Datensatz des Paares.
enum SyncRecord: Sendable, Hashable {
    case member(MemberSnapshot)
    case duel(DuelRecord)
    case duelResult(DuelResultRecord)
    case storyTurn(StoryTurnRecord)
    case nudge(NudgeRecord)
    case writing(WritingRecord)
    case feedback(WritingFeedbackRecord)

    var recordName: String {
        switch self {
        case .member(let m): m.recordName
        case .duel(let d): "duel-\(d.duelID)"
        case .duelResult(let r): "duelresult-\(r.duelID)-\(r.memberID)"
        case .storyTurn(let t): t.recordName
        case .nudge(let n): "nudge-\(n.id)"
        case .writing(let w): w.recordName
        case .feedback(let f): f.recordName
        }
    }
}

enum SyncChange: Sendable {
    case upsert(SyncRecord)
    case delete(recordName: String)
}

/// Stand der Paarung.
enum PairingStatus: Equatable, Sendable {
    /// Noch kein Paar.
    case solo
    /// Zone + Einladung angelegt, Partner noch nicht beigetreten.
    case invited(url: URL?)
    /// Gekoppelt (CloudKit oder simuliert).
    case paired(role: CoupleRole)
    /// iCloud nicht verfügbar.
    case unavailable(reason: String)

    var isPaired: Bool {
        if case .paired = self { return true }
        return false
    }

    var role: CoupleRole {
        if case .paired(let r) = self { return r }
        return .a
    }
}

/// Abstraktion über CloudKit und den simulierten Debug-Partner.
protocol CoupleSyncing: Sendable {
    var isSimulated: Bool { get }
    /// Ermittelt den aktuellen Paarungsstand.
    func status() async -> PairingStatus
    /// Holt neue Änderungen seit dem letzten Abruf.
    func fetchChanges() async throws -> [SyncChange]
    /// Speichert eigene Records.
    func save(_ records: [SyncRecord]) async throws
    /// Legt Zone und Freigabe an und liefert den Einladungslink.
    func createInvite(ownerName: String) async throws -> URL
    /// Paar auflösen (Owner löscht Zone, Partner verlässt die Freigabe).
    func leave() async throws
    /// Registriert Push-Abos für Änderungen.
    func subscribe() async throws
    /// Stabile ID der Person in diesem Sync-Kanal (nil = lokale ID behalten).
    func stableMemberID() async -> String?
}
