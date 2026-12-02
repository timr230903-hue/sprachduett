import DuettContent
import Foundation

/// Prüft getippte Antworten tolerant: Groß-/Kleinschreibung, Satzzeichen, Leerzeichen und
/// Tonzeichen der Umschrift spielen keine Rolle; kleine Tippfehler werden verziehen.
public enum AnswerCheck {
    public enum Result: Equatable, Sendable {
        case correct
        /// Richtig bis auf Tippfehler.
        case almost
        case wrong
    }

    public static func normalize(_ text: String) -> String {
        let plain = Romanization.plain(text)
        let drop = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters).union(.symbols)
            .union(CharacterSet(charactersIn: "'’-"))
        return String(String.UnicodeScalarView(plain.unicodeScalars.filter { !drop.contains($0) }))
    }

    public static func check(_ input: String, answers: [String]) -> Result {
        let given = normalize(input)
        guard !given.isEmpty else { return .wrong }
        var best = 0.0
        for a in answers {
            let expected = normalize(a)
            if given == expected { return .correct }
            best = max(best, SpeechScoring.similarity(given, expected))
        }
        // Kurze Antworten müssen exakt sein; längere dürfen einen kleinen Fehler haben.
        let length = answers.map { normalize($0).count }.min() ?? 0
        return length >= 4 && best >= 0.85 ? .almost : .wrong
    }

    public static func isAccepted(_ input: String, answers: [String]) -> Bool {
        check(input, answers: answers) != .wrong
    }
}
