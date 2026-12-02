import DuettContent
import DuettCore
import Foundation
import Observation

/// Art der Session. Bestimmt Wertung, Wiederholung falscher Antworten und Abschluss.
enum SessionKind: Equatable {
    case lesson(Lesson)
    case review
    case duel(DuelRecord)
    case couch(names: [String])
    /// Abschlusstest einer Stufe.
    case checkpoint(level: String)
    /// Einstufungstest; `levels` gehört parallel zu den Übungen.
    case placement(levels: [String])

    var title: String {
        switch self {
        case .lesson(let l): l.title
        case .review: String(localized: "Auffrischen")
        case .duel: String(localized: "Duell-Challenge")
        case .couch: String(localized: "Couch-Modus")
        case .checkpoint(let level): String(localized: "Test \(level)")
        case .placement: String(localized: "Einstufungstest")
        }
    }

    /// Falsche Antworten am Ende noch einmal stellen.
    var repeatsMistakes: Bool {
        switch self {
        case .lesson, .review: true
        case .duel, .couch, .checkpoint, .placement: false
        }
    }

    var showsFeedback: Bool {
        if case .duel = self { return false }
        return true
    }
}

@MainActor
@Observable
final class SessionViewModel {
    enum Phase: Equatable {
        case answering
        case feedback(correct: Bool)
        case finished
    }

    let kind: SessionKind
    private(set) var queue: [Exercise]
    private(set) var index = 0
    private(set) var phase: Phase = .answering
    private(set) var answers: [ItemAnswer] = []
    /// Je Duell-Frage: 1 = richtig, 0 = falsch.
    private(set) var duelAnswers: [Int] = []
    private(set) var mistakes = 0
    /// Ergebnis je gewerteter Übung (für Einstufung).
    private(set) var outcomes: [String: Bool] = [:]
    private(set) var correctCount = 0
    private(set) var scoredCount = 0
    let originalCount: Int
    private let startedAt = Date.now
    private var exerciseStartedAt = Date.now
    private var retried: Set<String> = []

    init(kind: SessionKind, exercises: [Exercise]) {
        self.kind = kind
        queue = exercises
        originalCount = exercises.count
    }

    var current: Exercise? { queue.indices.contains(index) ? queue[index] : nil }

    var progress: Double {
        guard !queue.isEmpty else { return 1 }
        return Double(index + (phase == .answering ? 0 : 1)) / Double(queue.count)
    }

    var elapsedSeconds: Int { Int(Date.now.timeIntervalSince(startedAt)) }
    var elapsedMs: Int { Int(Date.now.timeIntervalSince(startedAt) * 1000) }

    /// Neue Elemente dieser Session (für SRS).
    var introducedItemIDs: [String] {
        queue.compactMap { ex in
            if case .flashcard(let item) = ex.payload { return item.id }
            return nil
        }
    }

    /// Couch-Modus: wer ist dran?
    var currentPlayerName: String? {
        guard case .couch(let names) = kind, !names.isEmpty else { return nil }
        return names[index % names.count]
    }

    func submit(correct: Bool) {
        guard phase == .answering, let ex = current else { return }
        let seconds = Date.now.timeIntervalSince(exerciseStartedAt)
        if ex.isScored {
            outcomes[ex.id] = correct
            scoredCount += 1
            if correct { correctCount += 1 } else { mistakes += 1 }
            if case .duel = kind { duelAnswers.append(correct ? 1 : 0) }
            if let id = ex.itemID, !retried.contains(ex.id) {
                answers.append(ItemAnswer(itemID: id, correct: correct, seconds: seconds))
            }
            if !correct, kind.repeatsMistakes, !retried.contains(ex.id) {
                retried.insert(ex.id)
                var again = ex
                again.id = ex.id + "-again"
                retried.insert(again.id)
                queue.append(again)
            }
        }
        if kind.showsFeedback && ex.isScored {
            phase = .feedback(correct: correct)
        } else {
            advance()
        }
    }

    func advance() {
        if index + 1 >= queue.count {
            phase = .finished
        } else {
            index += 1
            phase = .answering
            exerciseStartedAt = .now
        }
    }

    /// Übung überspringen (z. B. Nachsprechen ohne Mikrofon). Zählt nicht.
    func skip() {
        guard phase == .answering else { return }
        advance()
    }
}
