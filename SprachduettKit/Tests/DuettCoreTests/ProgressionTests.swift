import DuettContent
@testable import DuettCore
import Foundation
import Testing

@Suite("Streaks")
struct StreakTests {
    let today = DayKey(rawValue: "2026-12-02")

    func days(_ offsets: [Int]) -> Set<DayKey> { Set(offsets.map { today.adding(days: -$0) }) }

    @Test func currentStreakCountsBackFromToday() {
        #expect(Streaks.current(activeDays: days([0, 1, 2]), today: today) == 3)
    }

    @Test func openTodayDoesNotBreakStreak() {
        #expect(Streaks.current(activeDays: days([1, 2, 3]), today: today) == 3)
    }

    @Test func gapBreaksStreak() {
        #expect(Streaks.current(activeDays: days([0, 2, 3]), today: today) == 1)
        #expect(Streaks.current(activeDays: days([2, 3]), today: today) == 0)
    }

    @Test func coupleStreakNeedsBoth() {
        let a = days([0, 1, 2, 3])
        let b = days([1, 2, 4])
        #expect(Streaks.couple(a, b, today: today) == 2)
    }

    @Test func longestStreak() {
        #expect(Streaks.longest(activeDays: days([0, 1, 5, 6, 7, 8])) == 4)
    }

    @Test func dayKeyCrossesMonths() {
        #expect(DayKey(rawValue: "2026-03-01").adding(days: -1).rawValue == "2026-02-28")
        #expect(DayKey(rawValue: "2026-12-31").adding(days: 1).rawValue == "2027-01-01")
    }
}

@Suite("XP und Level")
struct LevelTests {
    @Test(arguments: zip([0, 99, 100, 299, 300, 600], [0, 0, 1, 1, 2, 3]))
    func levelThresholds(xp: Int, level: Int) {
        #expect(LevelInfo(totalXP: xp).level == level)
    }

    @Test func progressWithinLevel() {
        let info = LevelInfo(totalXP: 200)
        #expect(info.level == 1)
        #expect(info.xpIntoLevel == 100)
        #expect(info.xpForNextLevel == 200)
        #expect(abs(info.progress - 0.5) < 0.0001)
    }

    @Test func lessonXP() {
        #expect(XPRules.lesson(correct: 10, mistakes: 0) == 130)
        #expect(XPRules.lesson(correct: 8, mistakes: 2) == 100)
    }
}

@Suite("Wochen-Duell und Handicap")
struct WeeklyDuelTests {
    @Test func noHandicapForLeader() {
        #expect(WeeklyDuel.handicapMultiplier(myTotalXP: 2000, partnerTotalXP: 1000) == 1.0)
    }

    @Test func handicapIsCapped() {
        #expect(WeeklyDuel.handicapMultiplier(myTotalXP: 0, partnerTotalXP: 5000) == 1.5)
        let m = WeeklyDuel.handicapMultiplier(myTotalXP: 800, partnerTotalXP: 1000)
        #expect(m > 1.0 && m < 1.5)
    }

    @Test func adjustedXPOnlyWithHandicap() {
        #expect(WeeklyDuel.adjustedXP(weekXP: 100, totalXP: 0, partnerTotalXP: 5000, handicap: false) == 100)
        #expect(WeeklyDuel.adjustedXP(weekXP: 100, totalXP: 0, partnerTotalXP: 5000, handicap: true) == 150)
    }

    @Test func outcome() {
        #expect(WeeklyDuel.outcome(aID: "a", aXP: 10, bID: "b", bXP: 10) == .tie)
        #expect(WeeklyDuel.outcome(aID: "a", aXP: 30, bID: "b", bXP: 10) == .leading(memberID: "a", by: 20))
    }

    @Test func summaryUsesCurrentWeekOnly() {
        let week = WeekKey(rawValue: "2026-W49")
        let today = DayKey(rawValue: "2026-12-02")
        let me = MemberSnapshot(memberID: "me", role: .a, displayName: "Tim", avatar: "sun", dailyGoalMinutes: 10,
                                totalXP: 500, weekKey: "2026-W49", weekXP: 120, activeDays: ["2026-12-02", "2026-12-01"])
        let partner = MemberSnapshot(memberID: "p", role: .b, displayName: "Mali", avatar: "moon", dailyGoalMinutes: 10,
                                     totalXP: 400, weekKey: "2026-W48", weekXP: 999, activeDays: ["2026-12-01"])
        let s = CoupleSummary(me: me, partner: partner, today: today, week: week)
        #expect(s.partnerAdjustedWeekXP == 0)
        #expect(s.coupleStreak == 1)
        #expect(s.meLearnedToday)
        #expect(!s.partnerLearnedToday)
        #expect(s.weeklyOutcome == .leading(memberID: "me", by: 120))
    }
}

@Suite("Duell-Auswertung")
struct DuelStatusTests {
    let duel = DuelRecord(duelID: "d1", createdBy: "a", seed: 42, packVersion: "1", lessonIDs: [], createdAt: .now)

    @Test func waitingStates() {
        var snap = CoupleSnapshot(duels: [duel])
        #expect(snap.status(of: duel, me: "a") == .waitingForMe)
        snap.upsert(result: DuelResultRecord(duelID: "d1", memberID: "a", correct: 7, total: 10, durationMs: 5000, answers: [], finishedAt: .now))
        #expect(snap.status(of: duel, me: "a") == .waitingForPartner(myScore: 7))
    }

    @Test func winnerByScoreThenTime() {
        var snap = CoupleSnapshot(duels: [duel])
        snap.upsert(result: DuelResultRecord(duelID: "d1", memberID: "a", correct: 7, total: 10, durationMs: 5000, answers: [], finishedAt: .now))
        snap.upsert(result: DuelResultRecord(duelID: "d1", memberID: "b", correct: 7, total: 10, durationMs: 4000, answers: [], finishedAt: .now))
        #expect(snap.status(of: duel, me: "a") == .finished(myScore: 7, partnerScore: 7, iWon: false))
        #expect(snap.status(of: duel, me: "b") == .finished(myScore: 7, partnerScore: 7, iWon: true))
    }

    @Test func memberUpsertKeepsNewest() {
        var snap = CoupleSnapshot()
        let old = MemberSnapshot(memberID: "a", role: .a, displayName: "Alt", avatar: "sun", dailyGoalMinutes: 5,
                                 weekKey: "w", updatedAt: Date(timeIntervalSince1970: 100))
        var new = old
        new.displayName = "Neu"
        new.updatedAt = Date(timeIntervalSince1970: 200)
        snap.upsert(member: new)
        snap.upsert(member: old)
        #expect(snap.member("a")?.displayName == "Neu")
        snap.remove(recordName: "member-a")
        #expect(snap.members.isEmpty)
    }
}

@Suite("Erfolge und Sprache")
struct AchievementTests {
    @Test func newlyEarned() {
        let stats = ProgressStats(lessonsCompleted: 1, perfectLessons: 1)
        let ids = Set(AchievementCatalog.newlyEarned(stats, alreadyEarned: ["perfect"]).map(\.id))
        #expect(ids == ["first-lesson"])
    }

    @Test func achievementIDsAreUnique() {
        let ids = AchievementCatalog.all.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func speechSimilarity() {
        #expect(SpeechScoring.similarity("สวัสดีครับ", "สวัสดี ครับ") == 1)
        #expect(SpeechScoring.passes("สวัสดีคับ", "สวัสดีครับ"))
        #expect(!SpeechScoring.passes("ขอบคุณ", "สวัสดีครับ"))
    }

    @Test func widgetSnapshotResetsNextDay() {
        var s = WidgetSnapshot.placeholder
        s.dayKey = "2026-12-01"
        let n = s.normalized(for: DayKey(rawValue: "2026-12-02"))
        #expect(!n.meLearnedToday)
        #expect(n.myStreak == s.myStreak)
        let old = s.normalized(for: DayKey(rawValue: "2026-12-05"))
        #expect(old.myStreak == 0)
    }
}

@Suite("Paar je Sprache")
struct PerLanguageCoupleTests {
    @Test func partnerIsScopedToLanguage() {
        let th = MemberSnapshot(memberID: "p", role: .b, displayName: "Mali", avatar: "x", dailyGoalMinutes: 10,
                                totalXP: 900, weekKey: "2026-W49", weekXP: 200, streak: 5, activeDays: ["2026-12-02"])
        var snap = CoupleSnapshot(members: [th])
        let ru = snap.partner(of: "me", packID: "ru-de", weekKey: "2026-W49")
        #expect(ru?.displayName == "Mali")
        #expect(ru?.totalXP == 0)
        #expect(ru?.activeDays.isEmpty == true)
        #expect(snap.partner(of: "me", packID: "th-de", weekKey: "2026-W49")?.totalXP == 900)

        var ruMember = th
        ruMember.packID = "ru-de"
        ruMember.totalXP = 50
        snap.upsert(member: ruMember)
        #expect(snap.members.count == 2)
        #expect(ruMember.recordName == "member-p-ru-de")
        #expect(th.recordName == "member-p")
        #expect(snap.partner(of: "me", packID: "ru-de", weekKey: "2026-W49")?.totalXP == 50)
    }

    @Test func storyAndDuelsAreScoped() {
        var snap = CoupleSnapshot()
        snap.upsert(turn: StoryTurnRecord(chapterID: "ch1", sceneID: "s1", memberID: "a", choiceID: nil, completedAt: .now))
        snap.upsert(turn: StoryTurnRecord(chapterID: "zh-ch1", sceneID: "s1", memberID: "a", choiceID: nil, completedAt: .now,
                                          packID: "zh-de"))
        snap.upsert(duel: DuelRecord(duelID: "d", createdBy: "a", seed: 1, packVersion: "1", lessonIDs: [], createdAt: .now,
                                     packID: "en-de"))
        #expect(snap.storyTurns(packID: "th-de").count == 1)
        #expect(snap.storyTurns(packID: "zh-de").count == 1)
        #expect(snap.duels(packID: "th-de").isEmpty)
        #expect(snap.duels(packID: "en-de").count == 1)
        snap.remove(recordName: "story-zh-de-zh-ch1-s1")
        #expect(snap.storyTurns(packID: "zh-de").isEmpty)
    }
}

@Suite("Schreiben zu zweit")
struct WritingExchangeTests {
    @Test func feedbackIsLinkedAndOldCacheDecodes() throws {
        var snap = CoupleSnapshot()
        snap.upsert(writing: WritingRecord(id: "w1", packID: "ru-de", promptID: "w-a1-1", authorID: "a", text: "Привет", createdAt: .now))
        snap.upsert(feedback: WritingFeedbackRecord(writingID: "w1", reviewerID: "b", stars: 4, correctedText: "Привет!",
                                                    comment: "Super", createdAt: .now))
        #expect(snap.writings(packID: "ru-de").count == 1)
        #expect(snap.writings(packID: "th-de").isEmpty)
        #expect(snap.feedback(for: "w1")?.stars == 4)
        let old = Data(#"{"members":[],"duels":[],"duelResults":[],"storyTurns":[],"nudges":[]}"#.utf8)
        let decoded = try JSONDecoder().decode(CoupleSnapshot.self, from: old)
        #expect(decoded.writings.isEmpty)
        let roundTrip = try JSONDecoder().decode(CoupleSnapshot.self, from: JSONEncoder().encode(snap))
        #expect(roundTrip == snap)
    }
}
