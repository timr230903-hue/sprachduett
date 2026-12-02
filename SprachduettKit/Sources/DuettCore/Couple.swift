import DuettContent
import Foundation

/// Rolle im Paar: A hat eingeladen (Zonen-Besitzer), B wurde eingeladen.
public typealias CoupleRole = StoryRole

/// Öffentlicher Stand einer Person, wie er im `Member`-Record geteilt wird.
/// Content-Pack, das vor der Mehrsprachigkeit implizit galt (Records ohne packID).
public let legacyPackID = "th-de"

/// CloudKit-recordName-Suffix je Sprache. Thai behält die alten Namen.
func packSuffix(_ packID: String?) -> String {
    guard let packID, packID != legacyPackID else { return "" }
    return "-\(packID)"
}

public struct MemberSnapshot: Codable, Sendable, Hashable, Identifiable {
    public var id: String { recordName }
    public var memberID: String
    /// Sprache, zu der dieser Lernstand gehört (nil = Thai, Altbestand).
    public var packID: String?
    public var role: CoupleRole
    public var displayName: String
    public var avatar: String
    public var dailyGoalMinutes: Int
    public var totalXP: Int
    public var weekKey: String
    public var weekXP: Int
    public var streak: Int
    public var lastActiveDay: String?
    public var activeDays: [String]
    public var lessonsCompleted: Int
    public var handicapEnabled: Bool
    public var updatedAt: Date

    public init(memberID: String, role: CoupleRole, displayName: String, avatar: String, dailyGoalMinutes: Int,
                totalXP: Int = 0, weekKey: String, weekXP: Int = 0, streak: Int = 0, lastActiveDay: String? = nil,
                activeDays: [String] = [], lessonsCompleted: Int = 0, handicapEnabled: Bool = false,
                updatedAt: Date = .now, packID: String? = nil) {
        self.memberID = memberID
        self.packID = packID
        self.role = role
        self.displayName = displayName
        self.avatar = avatar
        self.dailyGoalMinutes = dailyGoalMinutes
        self.totalXP = totalXP
        self.weekKey = weekKey
        self.weekXP = weekXP
        self.streak = streak
        self.lastActiveDay = lastActiveDay
        self.activeDays = activeDays
        self.lessonsCompleted = lessonsCompleted
        self.handicapEnabled = handicapEnabled
        self.updatedAt = updatedAt
    }

    public var pack: String { packID ?? legacyPackID }
    public var recordName: String { "member-\(memberID)\(packSuffix(packID))" }

    /// Gleiche Person, aber ohne Lernstand (für eine Sprache, die sie noch nicht begonnen hat).
    public func emptied(for packID: String, weekKey: String) -> MemberSnapshot {
        MemberSnapshot(memberID: memberID, role: role, displayName: displayName, avatar: avatar,
                       dailyGoalMinutes: dailyGoalMinutes, weekKey: weekKey, handicapEnabled: handicapEnabled,
                       updatedAt: updatedAt, packID: packID)
    }

    public var activeDaySet: Set<DayKey> { Set(activeDays.map(DayKey.init(rawValue:))) }

    public func learned(on day: DayKey) -> Bool { activeDays.contains(day.rawValue) }

    /// Wochen-XP nur, wenn sie zur gefragten Woche gehören.
    public func xp(inWeek week: WeekKey) -> Int { weekKey == week.rawValue ? weekXP : 0 }
}

public struct DuelRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: String { duelID }
    public var duelID: String
    public var createdBy: String
    public var seed: UInt64
    public var packVersion: String
    public var lessonIDs: [String]
    public var createdAt: Date
    public var packID: String?

    public init(duelID: String, createdBy: String, seed: UInt64, packVersion: String, lessonIDs: [String], createdAt: Date,
                packID: String? = nil) {
        self.packID = packID
        self.duelID = duelID
        self.createdBy = createdBy
        self.seed = seed
        self.packVersion = packVersion
        self.lessonIDs = lessonIDs
        self.createdAt = createdAt
    }
}

public struct DuelResultRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: String { "\(duelID)-\(memberID)" }
    public var duelID: String
    public var memberID: String
    public var correct: Int
    public var total: Int
    public var durationMs: Int
    public var answers: [Int]
    public var finishedAt: Date

    public init(duelID: String, memberID: String, correct: Int, total: Int, durationMs: Int, answers: [Int], finishedAt: Date) {
        self.duelID = duelID
        self.memberID = memberID
        self.correct = correct
        self.total = total
        self.durationMs = durationMs
        self.answers = answers
        self.finishedAt = finishedAt
    }
}

public struct StoryTurnRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: String { recordName }
    public var recordName: String { "story\(packSuffix(packID))-\(chapterID)-\(sceneID)" }
    public var pack: String { packID ?? legacyPackID }
    public var packID: String?
    public var chapterID: String
    public var sceneID: String
    public var memberID: String
    public var choiceID: String?
    public var completedAt: Date

    public init(chapterID: String, sceneID: String, memberID: String, choiceID: String?, completedAt: Date,
                packID: String? = nil) {
        self.packID = packID
        self.chapterID = chapterID
        self.sceneID = sceneID
        self.memberID = memberID
        self.choiceID = choiceID
        self.completedAt = completedAt
    }
}

public struct NudgeRecord: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        case nudge, cheer, duelInvite, storyTurn
    }
    public var id: String
    public var fromMemberID: String
    public var toMemberID: String
    public var kind: Kind
    public var message: String
    public var createdAt: Date

    public init(id: String, fromMemberID: String, toMemberID: String, kind: Kind, message: String, createdAt: Date) {
        self.id = id
        self.fromMemberID = fromMemberID
        self.toMemberID = toMemberID
        self.kind = kind
        self.message = message
        self.createdAt = createdAt
    }
}

/// Ein geschriebener Text zu einer Schreibaufgabe – der Partner korrigiert ihn.
public struct WritingRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var packID: String
    public var promptID: String
    public var authorID: String
    public var text: String
    public var createdAt: Date

    public init(id: String, packID: String, promptID: String, authorID: String, text: String, createdAt: Date) {
        self.id = id
        self.packID = packID
        self.promptID = promptID
        self.authorID = authorID
        self.text = text
        self.createdAt = createdAt
    }

    public var recordName: String { "writing-\(id)" }
}

/// Korrektur des Partners: Sterne, verbesserter Text, Kommentar.
public struct WritingFeedbackRecord: Codable, Sendable, Hashable, Identifiable {
    public var id: String { "\(writingID)-\(reviewerID)" }
    public var writingID: String
    public var reviewerID: String
    public var stars: Int
    public var correctedText: String
    public var comment: String
    public var createdAt: Date

    public init(writingID: String, reviewerID: String, stars: Int, correctedText: String, comment: String, createdAt: Date) {
        self.writingID = writingID
        self.reviewerID = reviewerID
        self.stars = stars
        self.correctedText = correctedText
        self.comment = comment
        self.createdAt = createdAt
    }

    public var recordName: String { "feedback-\(writingID)-\(reviewerID)" }
}

/// Alles, was das Paar teilt. Wird aus CloudKit gefüllt und lokal zwischengespeichert.
public struct CoupleSnapshot: Codable, Sendable, Hashable {
    public var members: [MemberSnapshot]
    public var duels: [DuelRecord]
    public var duelResults: [DuelResultRecord]
    public var storyTurns: [StoryTurnRecord]
    public var nudges: [NudgeRecord]
    public var writings: [WritingRecord]
    public var feedback: [WritingFeedbackRecord]

    public init(members: [MemberSnapshot] = [], duels: [DuelRecord] = [], duelResults: [DuelResultRecord] = [],
                storyTurns: [StoryTurnRecord] = [], nudges: [NudgeRecord] = [], writings: [WritingRecord] = [],
                feedback: [WritingFeedbackRecord] = []) {
        self.writings = writings
        self.feedback = feedback
        self.members = members
        self.duels = duels
        self.duelResults = duelResults
        self.storyTurns = storyTurns
        self.nudges = nudges
    }

    public static let empty = CoupleSnapshot()

    public func member(_ id: String) -> MemberSnapshot? { members.first { $0.memberID == id } }
    public func partner(of id: String) -> MemberSnapshot? { members.first { $0.memberID != id } }

    public func member(_ id: String, packID: String) -> MemberSnapshot? {
        members.first { $0.memberID == id && $0.pack == packID }
    }

    /// Partner in dieser Sprache. Hat er sie noch nicht begonnen: gleiche Person mit leerem Lernstand.
    public func partner(of id: String, packID: String, weekKey: String) -> MemberSnapshot? {
        if let m = members.first(where: { $0.memberID != id && $0.pack == packID }) { return m }
        return members.filter { $0.memberID != id }.max { $0.updatedAt < $1.updatedAt }?
            .emptied(for: packID, weekKey: weekKey)
    }

    public func duels(packID: String) -> [DuelRecord] { duels.filter { ($0.packID ?? legacyPackID) == packID } }
    public func storyTurns(packID: String) -> [StoryTurnRecord] { storyTurns.filter { $0.pack == packID } }

    /// Fügt Records ein oder ersetzt sie (gleiche ID). Neuere `updatedAt` gewinnt bei Members.
    public mutating func upsert(member m: MemberSnapshot) {
        if let i = members.firstIndex(where: { $0.recordName == m.recordName }) {
            if members[i].updatedAt <= m.updatedAt { members[i] = m }
        } else {
            members.append(m)
        }
    }

    public mutating func upsert(duel d: DuelRecord) {
        duels.removeAll { $0.duelID == d.duelID }
        duels.append(d)
        duels.sort { $0.createdAt > $1.createdAt }
    }

    public mutating func upsert(result r: DuelResultRecord) {
        duelResults.removeAll { $0.id == r.id }
        duelResults.append(r)
    }

    public mutating func upsert(turn t: StoryTurnRecord) {
        storyTurns.removeAll { $0.recordName == t.recordName }
        storyTurns.append(t)
        storyTurns.sort { $0.completedAt < $1.completedAt }
    }

    public mutating func upsert(nudge n: NudgeRecord) {
        nudges.removeAll { $0.id == n.id }
        nudges.append(n)
        nudges.sort { $0.createdAt > $1.createdAt }
        if nudges.count > 50 { nudges = Array(nudges.prefix(50)) }
    }

    public mutating func upsert(writing w: WritingRecord) {
        writings.removeAll { $0.id == w.id }
        writings.append(w)
        writings.sort { $0.createdAt > $1.createdAt }
    }

    public mutating func upsert(feedback f: WritingFeedbackRecord) {
        feedback.removeAll { $0.id == f.id }
        feedback.append(f)
    }

    public func writings(packID: String) -> [WritingRecord] { writings.filter { $0.packID == packID } }
    public func feedback(for writingID: String) -> WritingFeedbackRecord? { feedback.first { $0.writingID == writingID } }

    /// Entfernt einen Record anhand des CloudKit-recordName.
    public mutating func remove(recordName: String) {
        members.removeAll { $0.recordName == recordName }
        duels.removeAll { "duel-\($0.duelID)" == recordName }
        duelResults.removeAll { "duelresult-\($0.duelID)-\($0.memberID)" == recordName }
        storyTurns.removeAll { $0.recordName == recordName }
        nudges.removeAll { "nudge-\($0.id)" == recordName }
        writings.removeAll { $0.recordName == recordName }
        feedback.removeAll { $0.recordName == recordName }
    }
}

// MARK: - Abgeleitete Paar-Werte

public struct CoupleSummary: Sendable, Hashable {
    public var me: MemberSnapshot
    public var partner: MemberSnapshot?
    public var today: DayKey
    public var week: WeekKey

    public init(me: MemberSnapshot, partner: MemberSnapshot?, today: DayKey, week: WeekKey) {
        self.me = me
        self.partner = partner
        self.today = today
        self.week = week
    }

    public var coupleStreak: Int {
        guard let p = partner else { return 0 }
        return Streaks.couple(me.activeDaySet, p.activeDaySet, today: today)
    }

    public var meLearnedToday: Bool { me.learned(on: today) }
    public var partnerLearnedToday: Bool { partner?.learned(on: today) ?? false }

    public var handicapActive: Bool { me.handicapEnabled || (partner?.handicapEnabled ?? false) }

    public var myAdjustedWeekXP: Int {
        WeeklyDuel.adjustedXP(weekXP: me.xp(inWeek: week), totalXP: me.totalXP,
                              partnerTotalXP: partner?.totalXP ?? 0, handicap: handicapActive)
    }

    public var partnerAdjustedWeekXP: Int {
        guard let p = partner else { return 0 }
        return WeeklyDuel.adjustedXP(weekXP: p.xp(inWeek: week), totalXP: p.totalXP,
                                     partnerTotalXP: me.totalXP, handicap: handicapActive)
    }

    public var weeklyOutcome: WeeklyDuel.Outcome? {
        guard let p = partner else { return nil }
        return WeeklyDuel.outcome(aID: me.memberID, aXP: myAdjustedWeekXP, bID: p.memberID, bXP: partnerAdjustedWeekXP)
    }

    public var coupleWeekGoal: Int {
        WeeklyDuel.coupleGoal(dailyMinutesA: me.dailyGoalMinutes, dailyMinutesB: partner?.dailyGoalMinutes ?? me.dailyGoalMinutes)
    }

    public var coupleWeekXP: Int { me.xp(inWeek: week) + (partner?.xp(inWeek: week) ?? 0) }

    public var coupleGoalReached: Bool { coupleWeekXP >= coupleWeekGoal }
}

// MARK: - Duell-Auswertung

public enum DuelStatus: Equatable, Sendable {
    case waitingForMe
    case waitingForPartner(myScore: Int)
    case finished(myScore: Int, partnerScore: Int, iWon: Bool?)
}

public extension CoupleSnapshot {
    func status(of duel: DuelRecord, me: String) -> DuelStatus {
        let mine = duelResults.first { $0.duelID == duel.duelID && $0.memberID == me }
        let theirs = duelResults.first { $0.duelID == duel.duelID && $0.memberID != me }
        guard let mine else { return .waitingForMe }
        guard let theirs else { return .waitingForPartner(myScore: mine.correct) }
        let winner: Bool?
        if mine.correct != theirs.correct {
            winner = mine.correct > theirs.correct
        } else if mine.durationMs != theirs.durationMs {
            winner = mine.durationMs < theirs.durationMs
        } else {
            winner = nil
        }
        return .finished(myScore: mine.correct, partnerScore: theirs.correct, iWon: winner)
    }
}

extension CoupleSnapshot {
    /// Tolerant gegenüber älteren Zwischenspeichern ohne Schreib-Records.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(members: try c.decodeIfPresent([MemberSnapshot].self, forKey: .members) ?? [],
                  duels: try c.decodeIfPresent([DuelRecord].self, forKey: .duels) ?? [],
                  duelResults: try c.decodeIfPresent([DuelResultRecord].self, forKey: .duelResults) ?? [],
                  storyTurns: try c.decodeIfPresent([StoryTurnRecord].self, forKey: .storyTurns) ?? [],
                  nudges: try c.decodeIfPresent([NudgeRecord].self, forKey: .nudges) ?? [],
                  writings: try c.decodeIfPresent([WritingRecord].self, forKey: .writings) ?? [],
                  feedback: try c.decodeIfPresent([WritingFeedbackRecord].self, forKey: .feedback) ?? [])
    }
}
