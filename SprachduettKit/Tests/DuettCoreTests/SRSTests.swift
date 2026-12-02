@testable import DuettCore
import Foundation
import Testing

@Suite("Spaced Repetition")
struct SRSTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func goodAnswersGrowInterval() {
        var c = CardState.new(at: now)
        c = SpacedRepetition.review(c, grade: .good, at: now)
        #expect(c.intervalDays == 1)
        c = SpacedRepetition.review(c, grade: .good, at: now)
        #expect(c.intervalDays == 3)
        c = SpacedRepetition.review(c, grade: .good, at: now)
        #expect(c.intervalDays == 7.5)
        #expect(c.repetitions == 3)
    }

    @Test func againResetsAndLowersEase() {
        var c = CardState(ease: 2.5, intervalDays: 20, repetitions: 5, due: now)
        c = SpacedRepetition.review(c, grade: .again, at: now)
        #expect(c.repetitions == 0)
        #expect(c.lapses == 1)
        #expect(abs(c.ease - 2.3) < 0.0001)
        #expect(c.due == now.addingTimeInterval(600))
    }

    @Test func easeHasFloor() {
        var c = CardState(ease: 1.3, due: now)
        c = SpacedRepetition.review(c, grade: .again, at: now)
        #expect(c.ease == SpacedRepetition.minimumEase)
    }

    @Test func intervalIsCapped() {
        var c = CardState(ease: 3.0, intervalDays: 300, repetitions: 9, due: now)
        c = SpacedRepetition.review(c, grade: .easy, at: now)
        #expect(c.intervalDays == SpacedRepetition.maximumIntervalDays)
    }

    @Test func gradeFromAnswer() {
        #expect(SpacedRepetition.grade(correct: false, seconds: 1) == .again)
        #expect(SpacedRepetition.grade(correct: true, seconds: 2) == .easy)
        #expect(SpacedRepetition.grade(correct: true, seconds: 6) == .good)
        #expect(SpacedRepetition.grade(correct: true, seconds: 20) == .hard)
    }

    @Test func dueItemsSortedAndLimited() {
        let cards: [String: CardState] = [
            "a": CardState(due: now.addingTimeInterval(-100)),
            "b": CardState(due: now.addingTimeInterval(-500)),
            "c": CardState(due: now.addingTimeInterval(100)),
        ]
        #expect(SpacedRepetition.dueItems(cards, at: now, limit: 5) == ["b", "a"])
        #expect(SpacedRepetition.dueItems(cards, at: now, limit: 1) == ["b"])
    }
}
