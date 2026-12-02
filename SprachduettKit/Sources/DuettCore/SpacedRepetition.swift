import Foundation

/// Bewertung einer Wiederholung.
public enum ReviewGrade: Int, Codable, Sendable, CaseIterable {
    case again = 0
    case hard = 1
    case good = 2
    case easy = 3

    public var germanName: String {
        switch self {
        case .again: "Nochmal"
        case .hard: "Schwer"
        case .good: "Gut"
        case .easy: "Leicht"
        }
    }
}

/// Stand einer Karte im SRS.
public struct CardState: Codable, Sendable, Hashable {
    public var ease: Double
    public var intervalDays: Double
    public var repetitions: Int
    public var lapses: Int
    public var due: Date
    public var lastReviewed: Date?

    public init(ease: Double = 2.5, intervalDays: Double = 0, repetitions: Int = 0, lapses: Int = 0,
                due: Date, lastReviewed: Date? = nil) {
        self.ease = ease
        self.intervalDays = intervalDays
        self.repetitions = repetitions
        self.lapses = lapses
        self.due = due
        self.lastReviewed = lastReviewed
    }

    public static func new(at date: Date) -> CardState { CardState(due: date) }

    /// Gilt als „sitzt“, wenn das Intervall mindestens drei Wochen beträgt.
    public var isMature: Bool { intervalDays >= 21 }
}

/// SM-2-Variante (Anki-ähnlich) mit vier Bewertungen.
public enum SpacedRepetition {
    public static let minimumEase = 1.3
    public static let maximumIntervalDays = 365.0

    public static func review(_ card: CardState, grade: ReviewGrade, at now: Date) -> CardState {
        var c = card
        c.lastReviewed = now
        switch grade {
        case .again:
            c.lapses += 1
            c.repetitions = 0
            c.ease = max(minimumEase, c.ease - 0.2)
            c.intervalDays = 0
            c.due = now.addingTimeInterval(10 * 60)
            return c
        case .hard:
            c.ease = max(minimumEase, c.ease - 0.15)
            c.intervalDays = c.repetitions == 0 ? 1 : max(1, c.intervalDays * 1.2)
        case .good:
            switch c.repetitions {
            case 0: c.intervalDays = 1
            case 1: c.intervalDays = 3
            default: c.intervalDays = max(c.intervalDays + 1, c.intervalDays * c.ease)
            }
        case .easy:
            c.ease += 0.15
            switch c.repetitions {
            case 0: c.intervalDays = 3
            case 1: c.intervalDays = 6
            default: c.intervalDays = max(c.intervalDays + 1, c.intervalDays * c.ease * 1.3)
            }
        }
        c.repetitions += 1
        c.intervalDays = min(maximumIntervalDays, c.intervalDays)
        c.due = now.addingTimeInterval(c.intervalDays * 86_400)
        return c
    }

    /// Bewertung aus einer Übung: falsch → Nochmal, richtig mit Zögern → Schwer, sonst Gut.
    public static func grade(correct: Bool, seconds: Double) -> ReviewGrade {
        guard correct else { return .again }
        if seconds > 12 { return .hard }
        if seconds < 3 { return .easy }
        return .good
    }

    /// Fällige Karten, die überfälligsten zuerst.
    public static func dueItems(_ cards: [String: CardState], at now: Date, limit: Int) -> [String] {
        cards.filter { $0.value.due <= now }
            .sorted { lhs, rhs in
                lhs.value.due == rhs.value.due ? lhs.key < rhs.key : lhs.value.due < rhs.value.due
            }
            .prefix(limit)
            .map(\.key)
    }
}
