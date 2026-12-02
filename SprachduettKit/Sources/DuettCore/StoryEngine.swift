import DuettContent
import Foundation

/// Leitet den Story-Stand aus den gespeicherten Zügen ab.
public struct StoryEngine: Sendable {
    public let chapters: [StoryChapter]

    public init(chapters: [StoryChapter]) {
        self.chapters = chapters.sorted { $0.order < $1.order }
    }

    public enum ChapterState: Equatable, Sendable {
        case locked(reason: String)
        case inProgress(nextScene: StoryScene, completed: Int)
        case finished
    }

    /// Gesetzte Flags aus allen Entscheidungen.
    public func flags(turns: [StoryTurnRecord]) -> Set<String> {
        var out = Set<String>()
        for t in turns {
            guard let choiceID = t.choiceID,
                  let chapter = chapters.first(where: { $0.id == t.chapterID }),
                  let scene = chapter.scenes.first(where: { $0.id == t.sceneID }),
                  let choice = scene.choices.first(where: { $0.id == choiceID }) else { continue }
            out.insert(choice.flag)
        }
        return out
    }

    public func isFinished(_ chapter: StoryChapter, turns: [StoryTurnRecord]) -> Bool {
        let done = Set(turns.filter { $0.chapterID == chapter.id }.map(\.sceneID))
        return chapter.scenes.allSatisfy { done.contains($0.id) }
    }

    public func state(of chapter: StoryChapter, turns: [StoryTurnRecord], weeklyGoalReached: Bool,
                      everReachedWeeklyGoal: Bool = false) -> ChapterState {
        switch chapter.unlock.type {
        case .start:
            break
        case .afterChapter:
            if let req = chapter.unlock.chapterID, let prev = chapters.first(where: { $0.id == req }),
               !isFinished(prev, turns: turns) {
                return .locked(reason: "Erst „\(prev.title)“ abschließen")
            }
        case .weeklyGoal:
            if let req = chapter.unlock.chapterID, let prev = chapters.first(where: { $0.id == req }),
               !isFinished(prev, turns: turns) {
                return .locked(reason: "Erst „\(prev.title)“ abschließen")
            }
            let started = turns.contains { $0.chapterID == chapter.id }
            if !(weeklyGoalReached || everReachedWeeklyGoal || started) {
                return .locked(reason: "Gemeinsames Wochenziel erreichen")
            }
        }
        let done = Set(turns.filter { $0.chapterID == chapter.id }.map(\.sceneID))
        guard let next = chapter.scenes.first(where: { !done.contains($0.id) }) else { return .finished }
        return .inProgress(nextScene: next, completed: done.count)
    }

    /// Wer ist in der nächsten offenen Szene dran?
    public func whoseTurn(in chapter: StoryChapter, turns: [StoryTurnRecord]) -> StoryRole? {
        let done = Set(turns.filter { $0.chapterID == chapter.id }.map(\.sceneID))
        return chapter.scenes.first { !done.contains($0.id) }?.role
    }

    /// Erzähltext unter Berücksichtigung früherer Entscheidungen.
    public func narration(for scene: StoryScene, flags: Set<String>) -> String {
        scene.variants.first { flags.contains($0.flag) }?.narration ?? scene.narration
    }

    /// Aktuelles Kapitel: erstes nicht abgeschlossenes, freigeschaltetes Kapitel.
    public func currentChapter(turns: [StoryTurnRecord], weeklyGoalReached: Bool) -> StoryChapter? {
        chapters.first { ch in
            if case .inProgress = state(of: ch, turns: turns, weeklyGoalReached: weeklyGoalReached) { return true }
            return false
        }
    }
}
