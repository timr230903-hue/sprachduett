import Foundation
import SwiftData

/// Eigenes Profil und Zähler. Genau ein Datensatz.
@Model
final class LearnerProfile {
    var memberID: String = UUID().uuidString
    var name: String = ""
    var avatar: String = "coral.flower"
    var dailyGoalMinutes: Int = 10
    var reminderEnabled: Bool = true
    var reminderHour: Int = 19
    var reminderMinute: Int = 0
    /// male | female – bestimmt ครับ/ค่ะ in Hinweisen.
    var particleStyle: String = "male"
    var showRomanization: Bool = true
    var handicapEnabled: Bool = false
    var soundsEnabled: Bool = true
    var hapticsEnabled: Bool = true
    var onboardingCompleted: Bool = false
    var everReachedWeeklyGoal: Bool = false
    var totalXP: Int = 0
    var perfectLessons: Int = 0
    var reviewsDone: Int = 0
    var duelsPlayed: Int = 0
    var duelsWon: Int = 0
    var weeklyWins: Int = 0
    var nudgesSent: Int = 0
    var couchRounds: Int = 0
    var storyScenes: Int = 0
    /// Letzte ausgewertete Woche für das Wochen-Duell.
    var lastSettledWeek: String = ""
    var createdAt: Date = Date.now

    init() {}
}

/// SRS-Stand je Wort oder Satz.
@Model
final class CardProgress {
    @Attribute(.unique) var itemID: String
    var ease: Double
    var intervalDays: Double
    var repetitions: Int
    var lapses: Int
    var due: Date
    var lastReviewed: Date?

    init(itemID: String, due: Date) {
        self.itemID = itemID
        ease = 2.5
        intervalDays = 0
        repetitions = 0
        lapses = 0
        self.due = due
        lastReviewed = nil
    }
}

@Model
final class LessonRecord {
    @Attribute(.unique) var lessonID: String
    var completedAt: Date
    var bestScore: Double
    var timesCompleted: Int

    init(lessonID: String, completedAt: Date, score: Double) {
        self.lessonID = lessonID
        self.completedAt = completedAt
        bestScore = score
        timesCompleted = 1
    }
}

/// Aktivität je Kalendertag.
@Model
final class DayRecord {
    @Attribute(.unique) var dayKey: String
    var xp: Int = 0
    var seconds: Int = 0
    var lessons: Int = 0
    var reviews: Int = 0
    var storyScenes: Int = 0
    var duels: Int = 0

    init(dayKey: String) {
        self.dayKey = dayKey
    }
}

@Model
final class AchievementRecord {
    @Attribute(.unique) var achievementID: String
    var earnedAt: Date

    init(achievementID: String, earnedAt: Date) {
        self.achievementID = achievementID
        self.earnedAt = earnedAt
    }
}

/// Pokal im Schrank (Wochensieg, Duellsieg, Kapitel, Wochenziel).
@Model
final class TrophyRecord {
    @Attribute(.unique) var trophyID: String
    var kind: String
    var title: String
    var detail: String
    var earnedAt: Date

    init(trophyID: String, kind: String, title: String, detail: String, earnedAt: Date) {
        self.trophyID = trophyID
        self.kind = kind
        self.title = title
        self.detail = detail
        self.earnedAt = earnedAt
    }
}

enum PersistenceSchema {
    static var models: [any PersistentModel.Type] {
        [LearnerProfile.self, CardProgress.self, LessonRecord.self, DayRecord.self,
         AchievementRecord.self, TrophyRecord.self]
    }

    @MainActor
    static func makeContainer(inMemory: Bool) -> ModelContainer {
        let schema = Schema(models)
        // Auf frischen Geräten existiert Application Support noch nicht – SwiftData legt ihn nicht selbst an.
        if let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            // Notfall: Speicher defekt → im Speicher weiterlaufen, statt abzustürzen.
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            // swiftlint:disable:next force_try
            return try! ModelContainer(for: schema, configurations: [fallback])
        }
    }
}
