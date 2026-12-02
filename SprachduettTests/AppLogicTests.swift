import DuettContent
import DuettCore
import Foundation
@testable import Sprachduett
import SwiftData
import Testing

/// App-Logik mit SwiftData im Speicher.
@MainActor
@Suite("Lernstand (SwiftData)")
struct ProgressStoreTests {
    let pack: ContentPack
    let container: ModelContainer
    let store: ProgressStore

    init() throws {
        pack = try #require(ContentService.loadDefaultPack())
        container = PersistenceSchema.makeContainer(inMemory: true)
        store = ProgressStore(context: container.mainContext)
    }

    @Test func freshProfile() {
        #expect(store.profile.totalXP == 0)
        #expect(store.streak == 0)
        #expect(!store.learnedToday)
    }

    @Test func completingLessonAwardsXPAndStreak() throws {
        let lesson = try #require(pack.pathLessons.first)
        let answers = lesson.wordIDs.map { ItemAnswer(itemID: $0, correct: true, seconds: 5) }
        let outcome = store.completeLesson(lesson, answers: answers, mistakes: 0, seconds: 200,
                                           newItemIDs: lesson.wordIDs, coupleStreak: 0, pack: pack)
        #expect(outcome.xpEarned == XPRules.lesson(correct: answers.count, mistakes: 0))
        #expect(store.profile.totalXP == outcome.xpEarned)
        #expect(store.streak == 1)
        #expect(store.learnedToday)
        #expect(outcome.newAchievements.contains("Erste Worte"))
        #expect(store.completedLessonIDs.contains(lesson.id))
        #expect(store.weekXP(store.week) == outcome.xpEarned)
    }

    @Test func pathUnlocksLinearly() throws {
        let lessons = pack.pathLessons
        #expect(store.isUnlocked(lessons[0], in: pack))
        #expect(!store.isUnlocked(lessons[1], in: pack))
        _ = store.completeLesson(lessons[0], answers: [], mistakes: 0, seconds: 10, newItemIDs: [], coupleStreak: 0, pack: pack)
        #expect(store.isUnlocked(lessons[1], in: pack))
        #expect(store.nextLesson(in: pack)?.id == lessons[1].id)
    }

    @Test func reviewSchedulesCards() throws {
        let lesson = try #require(pack.pathLessons.first)
        let id = try #require(lesson.wordIDs.first)
        store.now = { Date.now.addingTimeInterval(-2 * 86_400) }
        _ = store.completeLesson(lesson, answers: [ItemAnswer(itemID: id, correct: false, seconds: 3)], mistakes: 1,
                                 seconds: 60, newItemIDs: lesson.wordIDs, coupleStreak: 0, pack: pack)
        store.now = { .now }
        #expect(store.dueItemIDs().contains(id))
        let outcome = store.completeReview(answers: [ItemAnswer(itemID: id, correct: true, seconds: 4)], seconds: 30,
                                           coupleStreak: 0, pack: pack)
        #expect(outcome.xpEarned == XPRules.reviewCard)
        #expect(!store.dueItemIDs().contains(id))
    }

    @Test func memberSnapshotReflectsProgress() throws {
        let lesson = try #require(pack.pathLessons.first)
        _ = store.completeLesson(lesson, answers: [], mistakes: 0, seconds: 10, newItemIDs: [], coupleStreak: 0, pack: pack)
        let snap = store.memberSnapshot(role: .a, pack: pack)
        #expect(snap.activeDays.contains(store.today.rawValue))
        #expect(snap.lessonsCompleted == 1)
        #expect(snap.weekKey == store.week.rawValue)
    }
}

@MainActor
@Suite("Session")
struct SessionTests {
    @Test func wrongAnswersAreRepeatedInLessons() throws {
        let pack = try #require(ContentService.loadDefaultPack())
        let lesson = try #require(pack.pathLessons.first)
        let exercises = ExerciseGenerator(pack: pack).lesson(lesson, seed: 1, speechAvailable: false)
        let vm = SessionViewModel(kind: .lesson(lesson), exercises: exercises)
        var guardCount = 0
        var firstScoredWrong = false
        while vm.phase != .finished, guardCount < 200 {
            guardCount += 1
            let scored = vm.current?.isScored ?? false
            if scored && !firstScoredWrong {
                firstScoredWrong = true
                vm.submit(correct: false)
            } else {
                vm.submit(correct: true)
            }
            if case .feedback = vm.phase { vm.advance() }
        }
        #expect(vm.phase == .finished)
        #expect(vm.queue.count == exercises.count + 1)
        #expect(vm.mistakes == 1)
    }

    @Test func duelHasNoFeedbackAndRecordsAnswers() throws {
        let pack = try #require(ContentService.loadDefaultPack())
        let duelEx = ExerciseGenerator(pack: pack).duel(lessonIDs: pack.pathLessons.prefix(3).map(\.id), seed: 4)
        let duel = DuelRecord(duelID: "d", createdBy: "me", seed: 4, packVersion: "1", lessonIDs: [], createdAt: .now)
        let vm = SessionViewModel(kind: .duel(duel), exercises: duelEx)
        for i in 0..<duelEx.count { vm.submit(correct: i % 2 == 0) }
        #expect(vm.phase == .finished)
        #expect(vm.duelAnswers.count == duelEx.count)
        #expect(vm.correctCount == (duelEx.count + 1) / 2)
    }
}

@MainActor
@Suite("Simulierter Partner")
struct SimulatedPartnerTests {
    @Test func partnerAnswersDuelsAndStory() async throws {
        let pack = try #require(ContentService.loadDefaultPack())
        let suite = "test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let sim = SimulatedCoupleSync(suiteName: suite, chapters: pack.chapters, reactionDelay: 0)
        let couple = CoupleStore(myID: "me", sync: sim, defaults: defaults, cacheName: "couple-unittest-\(UUID().uuidString).json")
        await couple.refresh()
        #expect(couple.partner?.displayName == "Mali")
        #expect(couple.isPaired)

        let duel = await couple.createDuel(lessonIDs: pack.pathLessons.prefix(2).map(\.id), packVersion: "1")
        await couple.submit(result: DuelResultRecord(duelID: duel.duelID, memberID: "me", correct: 10, total: 10,
                                                     durationMs: 1000, answers: [], finishedAt: .now))
        try await Task.sleep(nanoseconds: 50_000_000)
        await couple.refresh()
        if case .finished = couple.snapshot.status(of: duel, me: "me") {} else {
            Issue.record("Duell sollte abgeschlossen sein")
        }

        let chapter = try #require(pack.chapters.first)
        await couple.completeStoryScene(chapterID: chapter.id, sceneID: chapter.scenes[0].id, choiceID: nil, sceneTitle: "x")
        try await Task.sleep(nanoseconds: 50_000_000)
        await couple.refresh()
        #expect(couple.snapshot.storyTurns.contains { $0.sceneID == chapter.scenes[1].id && $0.memberID == SimulatedCoupleSync.partnerID })
    }
}

@MainActor
@Suite("Sprachen getrennt")
struct LanguageIsolationTests {
    @Test func progressStartsAtZeroPerLanguageButProfileIsShared() throws {
        let shared = try #require(UserDefaults(suiteName: "lang-\(UUID().uuidString)"))
        let thai = try #require(ContentService.loadDefaultPack())
        let thContainer = PersistenceSchema.makeContainer(packID: "th-de", inMemory: true)
        let th = ProgressStore(context: thContainer.mainContext, shared: shared)
        th.profile.name = "Ben"
        th.profile.avatar = "lagoon.cap"
        let lesson = try #require(thai.pathLessons.first)
        _ = th.completeLesson(lesson, answers: [], mistakes: 0, seconds: 120, newItemIDs: lesson.wordIDs,
                              coupleStreak: 0, pack: thai)
        #expect(th.profile.totalXP > 0)
        #expect(th.streak == 1)

        let ruContainer = PersistenceSchema.makeContainer(packID: "ru-de", inMemory: true)
        let ru = ProgressStore(context: ruContainer.mainContext, shared: shared)
        #expect(ru.profile.totalXP == 0)
        #expect(ru.streak == 0)
        #expect(ru.completedLessonIDs.isEmpty)
        #expect(ru.earnedAchievementIDs.isEmpty)
        #expect(ru.dueCount == 0)
        #expect(ru.profile.name == "Ben")
        #expect(ru.profile.avatar == "lagoon.cap")
        #expect(ru.profile.memberID == th.profile.memberID)
    }
}
