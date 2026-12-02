import Foundation

/// XP-Regeln.
public enum XPRules {
    public static let correctAnswer = 10
    public static let lessonComplete = 20
    public static let perfectBonus = 10
    public static let reviewCard = 5
    public static let duelCorrect = 2
    public static let duelWinBonus = 20
    public static let storyScene = 25
    public static let couchRound = 15

    /// XP einer Lektion.
    public static func lesson(correct: Int, mistakes: Int) -> Int {
        correct * correctAnswer + lessonComplete + (mistakes == 0 ? perfectBonus : 0)
    }
}

/// Level aus Gesamt-XP. Level n braucht insgesamt `50·n·(n+1)` XP (Level 1 ab 100).
public struct LevelInfo: Sendable, Hashable {
    public let level: Int
    public let xpIntoLevel: Int
    public let xpForNextLevel: Int

    public var progress: Double {
        xpForNextLevel == 0 ? 0 : Double(xpIntoLevel) / Double(xpForNextLevel)
    }

    public static func threshold(for level: Int) -> Int { 50 * level * (level + 1) }

    public init(totalXP: Int) {
        var lvl = 0
        while LevelInfo.threshold(for: lvl + 1) <= totalXP { lvl += 1 }
        let base = LevelInfo.threshold(for: lvl)
        let next = LevelInfo.threshold(for: lvl + 1)
        level = lvl
        xpIntoLevel = totalXP - base
        xpForNextLevel = next - base
    }

    public var title: String {
        switch level {
        case 0: "Neugierig"
        case 1...2: "Sà-wàt-dii-Profi"
        case 3...4: "Marktkenner"
        case 5...7: "Tuk-Tuk-Navigator"
        case 8...11: "Streetfood-Kenner"
        case 12...16: "Inselhüpfer"
        default: "Thai-Herz"
        }
    }
}

/// Streak-Berechnung aus aktiven Tagen.
public enum Streaks {
    /// Laufende Serie: zählt rückwärts ab heute; ist heute noch offen, ab gestern.
    public static func current(activeDays: Set<DayKey>, today: DayKey) -> Int {
        var day = activeDays.contains(today) ? today : today.adding(days: -1)
        var count = 0
        while activeDays.contains(day) {
            count += 1
            day = day.adding(days: -1)
        }
        return count
    }

    /// Längste Serie in der Historie.
    public static func longest(activeDays: Set<DayKey>) -> Int {
        let sorted = activeDays.sorted()
        var best = 0
        var run = 0
        var previous: DayKey?
        for d in sorted {
            if let p = previous, p.adding(days: 1) == d { run += 1 } else { run = 1 }
            best = max(best, run)
            previous = d
        }
        return best
    }

    /// Paar-Serie: nur Tage, an denen beide gelernt haben.
    public static func couple(_ a: Set<DayKey>, _ b: Set<DayKey>, today: DayKey) -> Int {
        current(activeDays: a.intersection(b), today: today)
    }

    /// Ob ein Tag als Lerntag zählt.
    public static func counts(lessons: Int, reviews: Int, storyScenes: Int = 0, duels: Int = 0) -> Bool {
        lessons > 0 || reviews >= 5 || storyScenes > 0 || duels > 0
    }
}

/// Wochen-Duell mit optionalem Handicap.
public enum WeeklyDuel {
    public enum Outcome: Equatable, Sendable {
        case leading(memberID: String, by: Int)
        case tie
    }

    /// Bonus-Faktor für die Person, die bei den Gesamt-XP zurückliegt (1.0 … 1.5).
    public static func handicapMultiplier(myTotalXP: Int, partnerTotalXP: Int) -> Double {
        guard partnerTotalXP > myTotalXP, partnerTotalXP > 0 else { return 1.0 }
        let gap = Double(partnerTotalXP - myTotalXP) / Double(partnerTotalXP)
        return 1.0 + min(0.5, (gap * 0.75 * 20).rounded() / 20)
    }

    /// Gewertete Wochen-XP (mit Handicap, falls einer der beiden es aktiviert hat).
    public static func adjustedXP(weekXP: Int, totalXP: Int, partnerTotalXP: Int, handicap: Bool) -> Int {
        guard handicap else { return weekXP }
        return Int((Double(weekXP) * handicapMultiplier(myTotalXP: totalXP, partnerTotalXP: partnerTotalXP)).rounded())
    }

    public static func outcome(aID: String, aXP: Int, bID: String, bXP: Int) -> Outcome {
        if aXP == bXP { return .tie }
        return aXP > bXP ? .leading(memberID: aID, by: aXP - bXP) : .leading(memberID: bID, by: bXP - aXP)
    }

    /// Gemeinsames Wochenziel aus den Tageszielen (Minuten → ca. 15 XP pro Minute, 5 Tage).
    public static func coupleGoal(dailyMinutesA: Int, dailyMinutesB: Int) -> Int {
        let minutes = max(5, dailyMinutesA) + max(5, dailyMinutesB)
        return minutes * 15 * 5 / 2
    }
}
