import DuettContent
import DuettCore
import Foundation
import Observation
import SwiftData

/// Ergebnis einer abgeschlossenen Lern-Session.
struct SessionOutcome: Equatable {
    var xpEarned: Int
    var correct: Int
    var total: Int
    var levelBefore: Int
    var levelAfter: Int
    var streak: Int
    var newAchievements: [String]
    var dailyGoalReached: Bool

    var leveledUp: Bool { levelAfter > levelBefore }
    var accuracy: Double { total == 0 ? 1 : Double(correct) / Double(total) }
}

/// Antwort auf ein einzelnes Lernelement (für SRS).
struct ItemAnswer: Sendable {
    var itemID: String
    var correct: Bool
    var seconds: Double
}

/// Lokaler Lernstand auf SwiftData. Einzige Stelle, die die lokalen Modelle schreibt.
@MainActor
@Observable
final class ProgressStore {
    private let context: ModelContext
    private(set) var profile: LearnerProfile
    /// Zähler, damit Views bei Änderungen neu rechnen.
    private(set) var revision = 0
    var now: () -> Date = { .now }

    private let shared: UserDefaults

    init(context: ModelContext, shared: UserDefaults = .standard) {
        self.context = context
        self.shared = shared
        let existing = (try? context.fetch(FetchDescriptor<LearnerProfile>()))?.first
        if let existing {
            profile = existing
        } else {
            let p = LearnerProfile()
            context.insert(p)
            profile = p
        }
        // Name, Figur, Erinnerung usw. gelten für alle Sprachen – XP, Serien und Karten nicht.
        if let data = shared.data(forKey: SharedProfile.key),
           let values = try? JSONDecoder().decode(SharedProfile.self, from: data) {
            values.apply(to: profile)
        }
        try? context.save()
        storeShared()
    }

    private func storeShared() {
        if let data = try? JSONEncoder().encode(SharedProfile(profile)) { shared.set(data, forKey: SharedProfile.key) }
    }

    var today: DayKey { DayKey(now()) }
    var week: WeekKey { WeekKey(now()) }

    func save() {
        do { try context.save() } catch { print("SwiftData-Speichern fehlgeschlagen: \(error)") }
        storeShared()
        revision += 1
    }

    // MARK: - Tage

    func dayRecord(_ key: DayKey) -> DayRecord {
        let raw = key.rawValue
        var descriptor = FetchDescriptor<DayRecord>(predicate: #Predicate { $0.dayKey == raw })
        descriptor.fetchLimit = 1
        if let found = try? context.fetch(descriptor).first { return found }
        let rec = DayRecord(dayKey: raw)
        context.insert(rec)
        return rec
    }

    /// Nur lesen – legt nichts an (sicher während des Renderns).
    func existingDayRecord(_ key: DayKey) -> DayRecord? {
        let raw = key.rawValue
        var descriptor = FetchDescriptor<DayRecord>(predicate: #Predicate { $0.dayKey == raw })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    var allDays: [DayRecord] {
        (try? context.fetch(FetchDescriptor<DayRecord>(sortBy: [SortDescriptor(\.dayKey)]))) ?? []
    }

    var activeDays: Set<DayKey> {
        Set(allDays.filter {
            Streaks.counts(lessons: $0.lessons, reviews: $0.reviews, storyScenes: $0.storyScenes, duels: $0.duels)
        }.map { DayKey(rawValue: $0.dayKey) })
    }

    var streak: Int { _ = revision; return Streaks.current(activeDays: activeDays, today: today) }
    var longestStreak: Int { _ = revision; return Streaks.longest(activeDays: activeDays) }
    var learnedToday: Bool { _ = revision; return activeDays.contains(today) }

    var todaySeconds: Int { _ = revision; return existingDayRecord(today)?.seconds ?? 0 }
    var dailyGoalProgress: Double {
        Double(todaySeconds) / Double(max(1, profile.dailyGoalMinutes * 60))
    }

    func weekXP(_ week: WeekKey) -> Int {
        _ = revision
        let start = WeekKey.startOfWeek(now())
        guard week == self.week else { return 0 }
        return allDays.filter { day in
            guard let d = DayKey(rawValue: day.dayKey).date() else { return false }
            return d >= start
        }.reduce(0) { $0 + $1.xp }
    }

    var level: LevelInfo { _ = revision; return LevelInfo(totalXP: profile.totalXP) }

    // MARK: - XP

    @discardableResult
    func addXP(_ amount: Int, seconds: Int = 0) -> Int {
        guard amount > 0 || seconds > 0 else { return 0 }
        let day = dayRecord(today)
        day.xp += amount
        day.seconds += seconds
        profile.totalXP += amount
        return amount
    }

    // MARK: - Lektionen

    func lessonRecord(_ id: String) -> LessonRecord? {
        var d = FetchDescriptor<LessonRecord>(predicate: #Predicate { $0.lessonID == id })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    var completedLessonIDs: Set<String> {
        _ = revision
        return Set(((try? context.fetch(FetchDescriptor<LessonRecord>())) ?? []).map(\.lessonID))
    }

    /// Hauptpfad A1 → B1: eine Lektion ist offen, wenn die vorige abgeschlossen ist. Zwischen zwei Stufen
    /// muss der Checkpoint-Test der vorigen Stufe bestanden sein. Der Schrift-Kurs (A0) läuft für sich.
    func isUnlocked(_ lesson: Lesson, in pack: ContentPack) -> Bool {
        let done = completedLessonIDs
        if done.contains(lesson.id) { return true }
        let script = pack.scriptLessons
        if let idx = script.firstIndex(where: { $0.id == lesson.id }) {
            return idx == 0 || done.contains(script[idx - 1].id)
        }
        let path = pack.pathLessons
        guard let idx = path.firstIndex(where: { $0.id == lesson.id }) else { return false }
        if idx == 0 { return true }
        // Spätere Lektionen schon erledigt (z. B. Einstufungstest) → offen.
        if path[(idx + 1)...].contains(where: { done.contains($0.id) }) { return true }
        guard done.contains(path[idx - 1].id) else { return false }
        let level = pack.level(ofLesson: lesson.id)
        let previousLevel = pack.level(ofLesson: path[idx - 1].id)
        if let previousLevel, level != previousLevel {
            return done.contains(CourseLevel.checkpointID(previousLevel))
        }
        return true
    }

    func nextLesson(in pack: ContentPack) -> Lesson? {
        pack.pathLessons.first { !completedLessonIDs.contains($0.id) && isUnlocked($0, in: pack) }
    }

    /// Checkpoint einer Stufe ist spielbar, sobald alle Lektionen der Stufe abgeschlossen sind.
    func checkpointAvailable(_ level: CourseLevel) -> Bool {
        let done = completedLessonIDs
        return level.lessons.allSatisfy { done.contains($0.id) }
    }

    func passedCheckpoint(_ level: CourseLevel) -> Bool {
        completedLessonIDs.contains(level.checkpointID)
    }

    /// Checkpoint bestanden ab 80 %.
    static let passRate = 0.8

    @discardableResult
    func completeCheckpoint(_ level: CourseLevel, correct: Int, total: Int, seconds: Int) -> Bool {
        let passed = total > 0 && Double(correct) / Double(total) >= Self.passRate
        addXP(correct * XPRules.correctAnswer + (passed ? 50 : 0), seconds: seconds)
        dayRecord(today).lessons += 1
        if passed {
            if let rec = lessonRecord(level.checkpointID) {
                rec.timesCompleted += 1
            } else {
                context.insert(LessonRecord(lessonID: level.checkpointID, completedAt: now(),
                                            score: Double(correct) / Double(max(1, total))))
            }
            addTrophy(id: "level-\(level.code)", kind: "level", title: "\(level.code) geschafft",
                      detail: level.title)
        }
        save()
        return passed
    }

    /// Einstufungstest: alle Stufen, die (zusammen mit allen darunter) zu mind. 80 % richtig waren, gelten als erledigt.
    func applyPlacement(results: [String: (correct: Int, total: Int)], pack: ContentPack) -> [String] {
        var passed: [String] = []
        for level in pack.levels where level.code != "A0" {
            guard let r = results[level.code], r.total > 0, Double(r.correct) / Double(r.total) >= Self.passRate else { break }
            passed.append(level.code)
            for lesson in level.lessons where lessonRecord(lesson.id) == nil {
                context.insert(LessonRecord(lessonID: lesson.id, completedAt: now(), score: 0.8))
            }
            if lessonRecord(level.checkpointID) == nil {
                context.insert(LessonRecord(lessonID: level.checkpointID, completedAt: now(), score: 0.8))
            }
        }
        save()
        return passed
    }

    /// Wie frisch eine Lektion sitzt (1 = alles gut, 0 = alles fällig). Nil, wenn noch nicht gelernt.
    func strength(of lesson: Lesson) -> Double? {
        guard completedLessonIDs.contains(lesson.id) else { return nil }
        let ids = lesson.wordIDs + lesson.sentenceIDs
        let cards = cardStates
        let known = ids.compactMap { cards[$0] }
        guard !known.isEmpty else { return 1 }
        let due = known.filter { $0.due <= now() }.count
        return 1 - Double(due) / Double(known.count)
    }

    func unitsCompleted(in pack: ContentPack) -> Int {
        let done = completedLessonIDs
        return pack.units.filter { $0.lessons.allSatisfy { done.contains($0.id) } }.count
    }

    func completeLesson(_ lesson: Lesson, answers: [ItemAnswer], mistakes: Int, seconds: Int, newItemIDs: [String],
                        coupleStreak: Int, pack: ContentPack) -> SessionOutcome {
        let before = LevelInfo(totalXP: profile.totalXP).level
        let goalBefore = dailyGoalProgress >= 1
        let correct = answers.filter(\.correct).count
        let xp = XPRules.lesson(correct: correct, mistakes: mistakes)
        addXP(xp, seconds: seconds)
        let day = dayRecord(today)
        day.lessons += 1
        let score = answers.isEmpty ? 1 : Double(correct) / Double(answers.count)
        if let rec = lessonRecord(lesson.id) {
            rec.timesCompleted += 1
            rec.bestScore = max(rec.bestScore, score)
            rec.completedAt = now()
        } else {
            context.insert(LessonRecord(lessonID: lesson.id, completedAt: now(), score: score))
        }
        if mistakes == 0 { profile.perfectLessons += 1 }
        // Neue Elemente ins SRS aufnehmen, beantwortete bewerten.
        for id in newItemIDs where card(id) == nil {
            context.insert(CardProgress(itemID: id, due: now().addingTimeInterval(86_400)))
        }
        for a in answers { review(itemID: a.itemID, correct: a.correct, seconds: a.seconds, createIfMissing: true) }
        save()
        let achievements = evaluateAchievements(coupleStreak: coupleStreak, pack: pack)
        return SessionOutcome(xpEarned: xp, correct: correct, total: answers.count, levelBefore: before,
                              levelAfter: level.level, streak: streak, newAchievements: achievements,
                              dailyGoalReached: !goalBefore && dailyGoalProgress >= 1)
    }

    // MARK: - SRS

    func card(_ id: String) -> CardProgress? {
        var d = FetchDescriptor<CardProgress>(predicate: #Predicate { $0.itemID == id })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    var cardStates: [String: CardState] {
        _ = revision
        let cards = (try? context.fetch(FetchDescriptor<CardProgress>())) ?? []
        return Dictionary(cards.map { ($0.itemID, Self.state(of: $0)) }, uniquingKeysWith: { a, _ in a })
    }

    func dueItemIDs(limit: Int = 15) -> [String] {
        SpacedRepetition.dueItems(cardStates, at: now(), limit: limit)
    }

    var dueCount: Int { dueItemIDs(limit: 999).count }
    var matureCount: Int { cardStates.values.filter(\.isMature).count }

    func review(itemID: String, correct: Bool, seconds: Double, createIfMissing: Bool = false) {
        var target = card(itemID)
        if target == nil, createIfMissing {
            let c = CardProgress(itemID: itemID, due: now())
            context.insert(c)
            target = c
        }
        guard let c = target else { return }
        let grade = SpacedRepetition.grade(correct: correct, seconds: seconds)
        let next = SpacedRepetition.review(Self.state(of: c), grade: grade, at: now())
        c.ease = next.ease
        c.intervalDays = next.intervalDays
        c.repetitions = next.repetitions
        c.lapses = next.lapses
        c.due = next.due
        c.lastReviewed = next.lastReviewed
    }

    func completeReview(answers: [ItemAnswer], seconds: Int, coupleStreak: Int, pack: ContentPack) -> SessionOutcome {
        let before = level.level
        let goalBefore = dailyGoalProgress >= 1
        for a in answers { review(itemID: a.itemID, correct: a.correct, seconds: a.seconds) }
        let correct = answers.filter(\.correct).count
        let xp = correct * XPRules.reviewCard
        addXP(xp, seconds: seconds)
        dayRecord(today).reviews += answers.count
        profile.reviewsDone += answers.count
        save()
        let achievements = evaluateAchievements(coupleStreak: coupleStreak, pack: pack)
        return SessionOutcome(xpEarned: xp, correct: correct, total: answers.count, levelBefore: before,
                              levelAfter: level.level, streak: streak, newAchievements: achievements,
                              dailyGoalReached: !goalBefore && dailyGoalProgress >= 1)
    }

    private static func state(of c: CardProgress) -> CardState {
        CardState(ease: c.ease, intervalDays: c.intervalDays, repetitions: c.repetitions, lapses: c.lapses,
                  due: c.due, lastReviewed: c.lastReviewed)
    }

    // MARK: - Paar-Aktivitäten

    func recordDuel(correct: Int, won: Bool?) {
        addXP(correct * XPRules.duelCorrect, seconds: 60)
        dayRecord(today).duels += 1
        profile.duelsPlayed += 1
        if won == true { profile.duelsWon += 1 }
        save()
    }

    func recordDuelWin(duelID: String, partnerName: String) {
        guard trophy("duel-\(duelID)") == nil else { return }
        profile.duelsWon += 1
        addXP(XPRules.duelWinBonus)
        addTrophy(id: "duel-\(duelID)", kind: "duel", title: "Duell gewonnen",
                  detail: "Gegen \(partnerName)")
        save()
    }

    func recordStoryScene() {
        addXP(XPRules.storyScene, seconds: 90)
        dayRecord(today).storyScenes += 1
        profile.storyScenes += 1
        save()
    }

    func recordCouchRound() {
        addXP(XPRules.couchRound, seconds: 120)
        profile.couchRounds += 1
        save()
    }

    func recordNudge() {
        profile.nudgesSent += 1
        save()
    }

    // MARK: - Pokale & Erfolge

    var trophies: [TrophyRecord] {
        _ = revision
        return (try? context.fetch(FetchDescriptor<TrophyRecord>(sortBy: [SortDescriptor(\.earnedAt, order: .reverse)]))) ?? []
    }

    func trophy(_ id: String) -> TrophyRecord? {
        var d = FetchDescriptor<TrophyRecord>(predicate: #Predicate { $0.trophyID == id })
        d.fetchLimit = 1
        return try? context.fetch(d).first
    }

    func addTrophy(id: String, kind: String, title: String, detail: String) {
        guard trophy(id) == nil else { return }
        context.insert(TrophyRecord(trophyID: id, kind: kind, title: title, detail: detail, earnedAt: now()))
    }

    var earnedAchievementIDs: Set<String> {
        _ = revision
        return Set(((try? context.fetch(FetchDescriptor<AchievementRecord>())) ?? []).map(\.achievementID))
    }

    func stats(coupleStreak: Int, pack: ContentPack) -> ProgressStats {
        ProgressStats(totalXP: profile.totalXP, lessonsCompleted: completedLessonIDs.count,
                      perfectLessons: profile.perfectLessons, reviewsDone: profile.reviewsDone, streak: streak,
                      longestStreak: longestStreak, coupleStreak: coupleStreak, duelsPlayed: profile.duelsPlayed,
                      duelsWon: profile.duelsWon, weeklyWins: profile.weeklyWins, storyScenes: profile.storyScenes,
                      chaptersFinished: trophies.filter { $0.kind == "story" }.count, nudgesSent: profile.nudgesSent,
                      couchRounds: profile.couchRounds, unitsCompleted: unitsCompleted(in: pack), wordsMature: matureCount)
    }

    /// Prüft Erfolge und speichert neue. Gibt die Titel der neuen zurück.
    @discardableResult
    func evaluateAchievements(coupleStreak: Int, pack: ContentPack) -> [String] {
        let new = AchievementCatalog.newlyEarned(stats(coupleStreak: coupleStreak, pack: pack), alreadyEarned: earnedAchievementIDs)
        for a in new { context.insert(AchievementRecord(achievementID: a.id, earnedAt: now())) }
        if !new.isEmpty { save() }
        return new.map(\.title)
    }

    /// Wochen-Duell der Vorwoche auswerten (einmal pro Woche).
    func settleWeek(previousWeek: WeekKey, iWon: Bool?, partnerName: String) {
        guard profile.lastSettledWeek != previousWeek.rawValue else { return }
        profile.lastSettledWeek = previousWeek.rawValue
        if iWon == true {
            profile.weeklyWins += 1
            addTrophy(id: "weekly-\(previousWeek.rawValue)", kind: "weekly", title: "Wochensieg",
                      detail: "\(previousWeek.rawValue) gegen \(partnerName)")
        }
        save()
    }

    // MARK: - Paar-Snapshot

    func memberSnapshot(role: CoupleRole, pack: ContentPack) -> MemberSnapshot {
        let packID = pack.manifest.id
        let days = activeDays.sorted().suffix(60).map(\.rawValue)
        return MemberSnapshot(memberID: profile.memberID, role: role, displayName: profile.name, avatar: profile.avatar,
                              dailyGoalMinutes: profile.dailyGoalMinutes, totalXP: profile.totalXP,
                              weekKey: week.rawValue, weekXP: weekXP(week), streak: streak,
                              lastActiveDay: days.last, activeDays: Array(days),
                              lessonsCompleted: completedLessonIDs.count, handicapEnabled: profile.handicapEnabled,
                              updatedAt: now(), packID: packID)
    }

    // MARK: - Debug

    func resetAll() {
        try? context.delete(model: LearnerProfile.self)
        try? context.delete(model: CardProgress.self)
        try? context.delete(model: LessonRecord.self)
        try? context.delete(model: DayRecord.self)
        try? context.delete(model: AchievementRecord.self)
        try? context.delete(model: TrophyRecord.self)
        let p = LearnerProfile()
        context.insert(p)
        profile = p
        shared.removeObject(forKey: SharedProfile.key)
        save()
    }

    /// Simuliert vergangene Lerntage (Debug).
    func seedHistory(days: Int) {
        for i in 1...max(1, days) {
            let d = dayRecord(today.adding(days: -i))
            d.lessons = max(d.lessons, 1)
            d.xp += 80
            d.seconds += 400
            profile.totalXP += 80
        }
        save()
    }
}
