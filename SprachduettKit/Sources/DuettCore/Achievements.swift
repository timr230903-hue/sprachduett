import Foundation

/// Kennzahlen, aus denen Erfolge berechnet werden.
public struct ProgressStats: Sendable, Hashable {
    public var totalXP: Int
    public var lessonsCompleted: Int
    public var perfectLessons: Int
    public var reviewsDone: Int
    public var streak: Int
    public var longestStreak: Int
    public var coupleStreak: Int
    public var duelsPlayed: Int
    public var duelsWon: Int
    public var weeklyWins: Int
    public var storyScenes: Int
    public var chaptersFinished: Int
    public var nudgesSent: Int
    public var couchRounds: Int
    public var unitsCompleted: Int
    public var wordsMature: Int

    public init(totalXP: Int = 0, lessonsCompleted: Int = 0, perfectLessons: Int = 0, reviewsDone: Int = 0,
                streak: Int = 0, longestStreak: Int = 0, coupleStreak: Int = 0, duelsPlayed: Int = 0,
                duelsWon: Int = 0, weeklyWins: Int = 0, storyScenes: Int = 0, chaptersFinished: Int = 0,
                nudgesSent: Int = 0, couchRounds: Int = 0, unitsCompleted: Int = 0, wordsMature: Int = 0) {
        self.totalXP = totalXP
        self.lessonsCompleted = lessonsCompleted
        self.perfectLessons = perfectLessons
        self.reviewsDone = reviewsDone
        self.streak = streak
        self.longestStreak = longestStreak
        self.coupleStreak = coupleStreak
        self.duelsPlayed = duelsPlayed
        self.duelsWon = duelsWon
        self.weeklyWins = weeklyWins
        self.storyScenes = storyScenes
        self.chaptersFinished = chaptersFinished
        self.nudgesSent = nudgesSent
        self.couchRounds = couchRounds
        self.unitsCompleted = unitsCompleted
        self.wordsMature = wordsMature
    }
}

public struct Achievement: Sendable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String
    public let symbol: String
    public let isCouple: Bool
    let check: @Sendable (ProgressStats) -> Bool

    public func isEarned(_ stats: ProgressStats) -> Bool { check(stats) }

    public static func == (lhs: Achievement, rhs: Achievement) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

public enum AchievementCatalog {
    public static let all: [Achievement] = [
        .init(id: "first-lesson", title: "Erste Worte", detail: "Die erste Lektion geschafft", symbol: "sparkles", isCouple: false) { $0.lessonsCompleted >= 1 },
        .init(id: "ten-lessons", title: "Fleißige Biene", detail: "10 Lektionen abgeschlossen", symbol: "books.vertical.fill", isCouple: false) { $0.lessonsCompleted >= 10 },
        .init(id: "fifty-lessons", title: "Bücherwurm", detail: "50 Lektionen abgeschlossen", symbol: "graduationcap.fill", isCouple: false) { $0.lessonsCompleted >= 50 },
        .init(id: "perfect", title: "Fehlerfrei", detail: "Eine Lektion ohne Fehler", symbol: "checkmark.seal.fill", isCouple: false) { $0.perfectLessons >= 1 },
        .init(id: "perfect-10", title: "Präzise wie ein Uhrwerk", detail: "10 fehlerfreie Lektionen", symbol: "target", isCouple: false) { $0.perfectLessons >= 10 },
        .init(id: "review-100", title: "Auffrischer", detail: "100 Karten wiederholt", symbol: "arrow.triangle.2.circlepath", isCouple: false) { $0.reviewsDone >= 100 },
        .init(id: "streak-3", title: "Drei am Stück", detail: "3 Tage Serie", symbol: "flame", isCouple: false) { $0.longestStreak >= 3 },
        .init(id: "streak-7", title: "Eine Woche Feuer", detail: "7 Tage Serie", symbol: "flame.fill", isCouple: false) { $0.longestStreak >= 7 },
        .init(id: "streak-30", title: "Monatsflamme", detail: "30 Tage Serie", symbol: "flame.circle.fill", isCouple: false) { $0.longestStreak >= 30 },
        .init(id: "xp-1000", title: "Tausender", detail: "1.000 XP gesammelt", symbol: "star.fill", isCouple: false) { $0.totalXP >= 1000 },
        .init(id: "xp-5000", title: "Sternenhimmel", detail: "5.000 XP gesammelt", symbol: "star.circle.fill", isCouple: false) { $0.totalXP >= 5000 },
        .init(id: "unit-1", title: "Erste Etappe", detail: "Eine Einheit abgeschlossen", symbol: "map.fill", isCouple: false) { $0.unitsCompleted >= 1 },
        .init(id: "words-50", title: "Wortschatz wächst", detail: "50 Wörter sitzen fest", symbol: "leaf.fill", isCouple: false) { $0.wordsMature >= 50 },
        .init(id: "couple-streak-3", title: "Im Gleichtakt", detail: "3 Tage Paar-Serie", symbol: "heart", isCouple: true) { $0.coupleStreak >= 3 },
        .init(id: "couple-streak-14", title: "Unzertrennlich", detail: "14 Tage Paar-Serie", symbol: "heart.fill", isCouple: true) { $0.coupleStreak >= 14 },
        .init(id: "first-duel", title: "Fehdehandschuh", detail: "Das erste Duell gespielt", symbol: "bolt.fill", isCouple: true) { $0.duelsPlayed >= 1 },
        .init(id: "duel-5", title: "Duell-Champion", detail: "5 Duelle gewonnen", symbol: "crown.fill", isCouple: true) { $0.duelsWon >= 5 },
        .init(id: "weekly-win", title: "Wochensieg", detail: "Ein Wochen-Duell gewonnen", symbol: "trophy.fill", isCouple: true) { $0.weeklyWins >= 1 },
        .init(id: "story-1", title: "Reisebeginn", detail: "Die erste Story-Szene gelöst", symbol: "book.fill", isCouple: true) { $0.storyScenes >= 1 },
        .init(id: "chapter-3", title: "Weltenbummler", detail: "3 Story-Kapitel abgeschlossen", symbol: "airplane", isCouple: true) { $0.chaptersFinished >= 3 },
        .init(id: "nudge", title: "Anstupser", detail: "Den Partner angestupst", symbol: "hand.point.right.fill", isCouple: true) { $0.nudgesSent >= 1 },
        .init(id: "couch", title: "Sofa-Duo", detail: "Eine Couch-Runde gespielt", symbol: "sofa.fill", isCouple: true) { $0.couchRounds >= 1 },
    ]

    public static func newlyEarned(_ stats: ProgressStats, alreadyEarned: Set<String>) -> [Achievement] {
        all.filter { !alreadyEarned.contains($0.id) && $0.isEarned(stats) }
    }
}
