@preconcurrency import CloudKit
import DuettCore
import Foundation

/// Abbildung zwischen CloudKit-Records und Werttypen. Record-Typen siehe PLAN.md.
enum CloudKitRecordType {
    static let member = "Member"
    static let duel = "Duel"
    static let duelResult = "DuelResult"
    static let storyTurn = "StoryTurn"
    static let nudge = "Nudge"
    static let writing = "Writing"
    static let feedback = "WritingFeedback"
}

enum CloudKitMapping {
    static func record(for item: SyncRecord, zoneID: CKRecordZone.ID) -> CKRecord {
        let id = CKRecord.ID(recordName: item.recordName, zoneID: zoneID)
        switch item {
        case .member(let m):
            let r = CKRecord(recordType: CloudKitRecordType.member, recordID: id)
            r["memberID"] = m.memberID
            r["role"] = m.role.rawValue
            r["displayName"] = m.displayName
            r["avatar"] = m.avatar
            r["dailyGoalMinutes"] = m.dailyGoalMinutes
            r["totalXP"] = m.totalXP
            r["weekKey"] = m.weekKey
            r["weekXP"] = m.weekXP
            r["streak"] = m.streak
            r["lastActiveDay"] = m.lastActiveDay
            r["activeDays"] = m.activeDays
            r["lessonsCompleted"] = m.lessonsCompleted
            r["handicapEnabled"] = m.handicapEnabled ? 1 : 0
            r["updatedAt"] = m.updatedAt
            r["packID"] = m.packID
            return r
        case .duel(let d):
            let r = CKRecord(recordType: CloudKitRecordType.duel, recordID: id)
            r["duelID"] = d.duelID
            r["createdBy"] = d.createdBy
            r["seed"] = String(d.seed)
            r["packVersion"] = d.packVersion
            r["lessonIDs"] = d.lessonIDs
            r["createdAt"] = d.createdAt
            r["packID"] = d.packID
            return r
        case .duelResult(let x):
            let r = CKRecord(recordType: CloudKitRecordType.duelResult, recordID: id)
            r["duelID"] = x.duelID
            r["memberID"] = x.memberID
            r["correct"] = x.correct
            r["total"] = x.total
            r["durationMs"] = x.durationMs
            r["answers"] = x.answers
            r["finishedAt"] = x.finishedAt
            return r
        case .storyTurn(let t):
            let r = CKRecord(recordType: CloudKitRecordType.storyTurn, recordID: id)
            r["chapterID"] = t.chapterID
            r["sceneID"] = t.sceneID
            r["memberID"] = t.memberID
            r["choiceID"] = t.choiceID
            r["completedAt"] = t.completedAt
            r["packID"] = t.packID
            return r
        case .nudge(let n):
            let r = CKRecord(recordType: CloudKitRecordType.nudge, recordID: id)
            r["nudgeID"] = n.id
            r["fromMemberID"] = n.fromMemberID
            r["toMemberID"] = n.toMemberID
            r["kind"] = n.kind.rawValue
            r["message"] = n.message
            r["createdAt"] = n.createdAt
            return r
        case .writing(let w):
            let r = CKRecord(recordType: CloudKitRecordType.writing, recordID: id)
            r["writingID"] = w.id
            r["packID"] = w.packID
            r["promptID"] = w.promptID
            r["authorID"] = w.authorID
            r["text"] = w.text
            r["createdAt"] = w.createdAt
            return r
        case .feedback(let f):
            let r = CKRecord(recordType: CloudKitRecordType.feedback, recordID: id)
            r["writingID"] = f.writingID
            r["reviewerID"] = f.reviewerID
            r["stars"] = f.stars
            r["correctedText"] = f.correctedText
            r["comment"] = f.comment
            r["createdAt"] = f.createdAt
            return r
        }
    }

    static func syncRecord(from r: CKRecord) -> SyncRecord? {
        switch r.recordType {
        case CloudKitRecordType.member:
            guard let memberID = r["memberID"] as? String else { return nil }
            return .member(MemberSnapshot(
                memberID: memberID,
                role: CoupleRole(rawValue: r["role"] as? String ?? "A") ?? .a,
                displayName: r["displayName"] as? String ?? "",
                avatar: r["avatar"] as? String ?? "lagoon.cap",
                dailyGoalMinutes: int(r["dailyGoalMinutes"]) ?? 10,
                totalXP: int(r["totalXP"]) ?? 0,
                weekKey: r["weekKey"] as? String ?? "",
                weekXP: int(r["weekXP"]) ?? 0,
                streak: int(r["streak"]) ?? 0,
                lastActiveDay: r["lastActiveDay"] as? String,
                activeDays: r["activeDays"] as? [String] ?? [],
                lessonsCompleted: int(r["lessonsCompleted"]) ?? 0,
                handicapEnabled: (int(r["handicapEnabled"]) ?? 0) == 1,
                updatedAt: r["updatedAt"] as? Date ?? r.modificationDate ?? .now,
                packID: r["packID"] as? String))
        case CloudKitRecordType.duel:
            guard let duelID = r["duelID"] as? String else { return nil }
            return .duel(DuelRecord(
                duelID: duelID,
                createdBy: r["createdBy"] as? String ?? "",
                seed: UInt64(r["seed"] as? String ?? "") ?? 0,
                packVersion: r["packVersion"] as? String ?? "",
                lessonIDs: r["lessonIDs"] as? [String] ?? [],
                createdAt: r["createdAt"] as? Date ?? .now,
                packID: r["packID"] as? String))
        case CloudKitRecordType.duelResult:
            guard let duelID = r["duelID"] as? String, let memberID = r["memberID"] as? String else { return nil }
            return .duelResult(DuelResultRecord(
                duelID: duelID, memberID: memberID,
                correct: int(r["correct"]) ?? 0, total: int(r["total"]) ?? 0,
                durationMs: int(r["durationMs"]) ?? 0,
                answers: (r["answers"] as? [Int64])?.map { Int($0) } ?? (r["answers"] as? [Int]) ?? [],
                finishedAt: r["finishedAt"] as? Date ?? .now))
        case CloudKitRecordType.storyTurn:
            guard let chapterID = r["chapterID"] as? String, let sceneID = r["sceneID"] as? String else { return nil }
            return .storyTurn(StoryTurnRecord(
                chapterID: chapterID, sceneID: sceneID,
                memberID: r["memberID"] as? String ?? "",
                choiceID: r["choiceID"] as? String,
                completedAt: r["completedAt"] as? Date ?? .now,
                packID: r["packID"] as? String))
        case CloudKitRecordType.nudge:
            guard let id = r["nudgeID"] as? String else { return nil }
            return .nudge(NudgeRecord(
                id: id,
                fromMemberID: r["fromMemberID"] as? String ?? "",
                toMemberID: r["toMemberID"] as? String ?? "",
                kind: NudgeRecord.Kind(rawValue: r["kind"] as? String ?? "") ?? .nudge,
                message: r["message"] as? String ?? "",
                createdAt: r["createdAt"] as? Date ?? .now))
        case CloudKitRecordType.writing:
            guard let id = r["writingID"] as? String else { return nil }
            return .writing(WritingRecord(
                id: id, packID: r["packID"] as? String ?? "th-de", promptID: r["promptID"] as? String ?? "",
                authorID: r["authorID"] as? String ?? "", text: r["text"] as? String ?? "",
                createdAt: r["createdAt"] as? Date ?? .now))
        case CloudKitRecordType.feedback:
            guard let wid = r["writingID"] as? String, let reviewer = r["reviewerID"] as? String else { return nil }
            return .feedback(WritingFeedbackRecord(
                writingID: wid, reviewerID: reviewer, stars: int(r["stars"]) ?? 0,
                correctedText: r["correctedText"] as? String ?? "", comment: r["comment"] as? String ?? "",
                createdAt: r["createdAt"] as? Date ?? .now))
        default:
            return nil
        }
    }

    private static func int(_ value: Any?) -> Int? {
        if let v = value as? Int { return v }
        if let v = value as? Int64 { return Int(v) }
        if let v = value as? NSNumber { return v.intValue }
        return nil
    }
}
