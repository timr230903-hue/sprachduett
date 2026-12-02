import Foundation

/// Was das Widget anzeigt. Die App schreibt es als JSON in die App Group.
public struct WidgetSnapshot: Codable, Sendable, Hashable {
    public var myName: String
    public var myAvatar: String
    public var myStreak: Int
    public var meLearnedToday: Bool
    public var partnerName: String?
    public var partnerAvatar: String?
    public var partnerStreak: Int
    public var partnerLearnedToday: Bool
    public var coupleStreak: Int
    public var dayKey: String
    public var updatedAt: Date
    /// Flagge und Name der gerade gelernten Sprache.
    public var languageFlag: String?
    public var languageName: String?

    public init(myName: String, myAvatar: String, myStreak: Int, meLearnedToday: Bool, partnerName: String?,
                partnerAvatar: String?, partnerStreak: Int, partnerLearnedToday: Bool, coupleStreak: Int,
                dayKey: String, updatedAt: Date, languageFlag: String? = nil, languageName: String? = nil) {
        self.languageFlag = languageFlag
        self.languageName = languageName
        self.myName = myName
        self.myAvatar = myAvatar
        self.myStreak = myStreak
        self.meLearnedToday = meLearnedToday
        self.partnerName = partnerName
        self.partnerAvatar = partnerAvatar
        self.partnerStreak = partnerStreak
        self.partnerLearnedToday = partnerLearnedToday
        self.coupleStreak = coupleStreak
        self.dayKey = dayKey
        self.updatedAt = updatedAt
    }

    public static let placeholder = WidgetSnapshot(
        myName: "Du", myAvatar: "sun", myStreak: 4, meLearnedToday: true, partnerName: "Mali", partnerAvatar: "moon",
        partnerStreak: 3, partnerLearnedToday: false, coupleStreak: 3, dayKey: DayKey(.now).rawValue, updatedAt: .now)

    public static let storageKey = "widget.snapshot.v1"

    /// Ein am Vortag geschriebener Snapshot sagt nichts mehr über „heute“.
    public func normalized(for today: DayKey) -> WidgetSnapshot {
        guard dayKey != today.rawValue else { return self }
        var copy = self
        copy.meLearnedToday = false
        copy.partnerLearnedToday = false
        let yesterday = today.adding(days: -1).rawValue
        if dayKey != yesterday {
            copy.myStreak = 0
            copy.partnerStreak = 0
            copy.coupleStreak = 0
        }
        return copy
    }
}

/// Bewertet Nachsprechen: Ähnlichkeit zwischen erkanntem und erwartetem Thai-Text.
public enum SpeechScoring {
    public static func normalize(_ text: String) -> String {
        let drop = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters).union(.symbols)
        return String(String.UnicodeScalarView(text.lowercased().unicodeScalars.filter { !drop.contains($0) }))
    }

    /// 0…1, Levenshtein auf Unicode-Skalaren.
    public static func similarity(_ heard: String, _ expected: String) -> Double {
        let a = Array(normalize(heard).unicodeScalars)
        let b = Array(normalize(expected).unicodeScalars)
        if a.isEmpty && b.isEmpty { return 1 }
        if a.isEmpty || b.isEmpty { return 0 }
        var prev = Array(0...b.count)
        var cur = Array(repeating: 0, count: b.count + 1)
        for i in 1...a.count {
            cur[0] = i
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                cur[j] = Swift.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &cur)
        }
        let distance = prev[b.count]
        return 1 - Double(distance) / Double(Swift.max(a.count, b.count))
    }

    public static func passes(_ heard: String, _ expected: String) -> Bool {
        similarity(heard, expected) >= 0.6
    }
}
