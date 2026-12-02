@testable import DuettContent
import Foundation
import Testing

/// Lädt das echte Pack aus `Content/` im Repository.
enum Fixture {
    static let contentRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // DuettContentTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // SprachduettKit
        .deletingLastPathComponent() // Repo
        .appendingPathComponent("Content", isDirectory: true)

    static let pack: ContentPack = {
        do {
            return try ContentLoader.load(root: contentRoot)
        } catch {
            fatalError("Content konnte nicht geladen werden: \(error)")
        }
    }()
}

@Suite("Content-Pack Thai")
struct ContentPackTests {
    let pack = Fixture.pack

    @Test func manifest() {
        #expect(pack.manifest.id == "th-de")
        #expect(pack.manifest.locale == "th-TH")
        #expect(pack.manifest.hasTones)
    }

    @Test func sizeMeetsTargets() {
        #expect(pack.units.count >= 10)
        #expect(pack.words.count + pack.sentences.count >= 400)
        #expect(pack.chapters.count >= 6)
        #expect(pack.units.allSatisfy { $0.lessons.count >= 4 })
    }

    @Test func referencesResolve() {
        for lesson in pack.allLessons {
            #expect(lesson.wordIDs.allSatisfy { pack.word($0) != nil }, "Lektion \(lesson.id)")
            #expect(lesson.sentenceIDs.allSatisfy { pack.sentence($0) != nil }, "Lektion \(lesson.id)")
            #expect(pack.unit(ofLesson: lesson.id) != nil)
        }
    }

    @Test func tonesMatchRomanization() {
        for w in pack.words {
            #expect(Romanization.tones(of: w.romanization) == w.tones, "\(w.id) \(w.romanization)")
        }
    }

    @Test func everythingIsMarkedForReview() {
        #expect(pack.words.allSatisfy { !$0.reviewed })
        #expect(pack.chapters.allSatisfy { !$0.reviewed })
    }

    @Test func storyRolesAlternate() {
        for chapter in pack.chapters {
            let roles = chapter.scenes.map(\.role)
            for (a, b) in zip(roles, roles.dropFirst()) {
                #expect(a != b, "Kapitel \(chapter.id)")
            }
            #expect(chapter.scenes.allSatisfy { s in s.task.options.contains(where: \.correct) })
        }
    }
}

@Suite("Umschrift")
struct RomanizationTests {
    @Test func tonesFromMarks() {
        #expect(Romanization.tones(of: "sà-wàt-dii") == [.low, .low, .mid])
        #expect(Romanization.tones(of: "khɔ̀ɔp-khun mâak") == [.low, .mid, .falling])
        #expect(Romanization.tones(of: "mǎa") == [.rising])
        #expect(Romanization.tones(of: "máa?") == [.high])
    }

    @Test func plainDropsToneMarks() {
        #expect(Romanization.plain("Sà-wàt-dii") == "sa-wat-dii")
    }

    @Test func seededRandomIsDeterministic() {
        var a = SeededRandom(seed: 7)
        var b = SeededRandom(seed: 7)
        #expect((0..<5).map { _ in a.next() } == (0..<5).map { _ in b.next() })
        var c = SeededRandom(seed: 7)
        var d = SeededRandom(seed: 7)
        #expect(Array(1...20).seededShuffle(&c) == Array(1...20).seededShuffle(&d))
    }
}

@Suite("Übungsgenerator")
struct ExerciseGeneratorTests {
    let pack = Fixture.pack
    var generator: ExerciseGenerator { ExerciseGenerator(pack: pack) }

    @Test func lessonHasVarietyAndValidAnswers() throws {
        let lesson = try #require(pack.pathLessons.first)
        let exercises = generator.lesson(lesson, seed: 1, speechAvailable: true)
        #expect(exercises.count >= 8)
        #expect(exercises.first?.kind == .flashcard)
        #expect(exercises.last?.kind == .speakRepeat)
        #expect(Set(exercises.map(\.kind)).count >= 4)
        for ex in exercises {
            switch ex.payload {
            case .choice(let q):
                #expect(q.options.indices.contains(q.correctIndex))
                #expect(Set(q.options.map(\.title)).count == q.options.count, "doppelte Optionen in \(ex.id)")
            case .cloze(let q):
                #expect(q.options[q.correctIndex] == q.tokens[q.gapIndex])
            case .wordOrder(let q):
                #expect(q.tiles.sorted { $0.script < $1.script } == q.solution.sorted { $0.script < $1.script })
            default:
                break
            }
        }
    }

    @Test func withoutSpeechNoSpeakExercise() throws {
        let lesson = try #require(pack.pathLessons.first)
        let exercises = generator.lesson(lesson, seed: 1, speechAvailable: false)
        #expect(!exercises.contains { $0.kind == .speakRepeat })
    }

    @Test func everyLessonGenerates() {
        for lesson in pack.allLessons {
            let ex = generator.lesson(lesson, seed: 3, speechAvailable: false)
            #expect(ex.filter(\.isScored).count >= 4, "Lektion \(lesson.id)")
        }
    }

    @Test func duelIsIdenticalForSameSeed() {
        let lessons = pack.pathLessons.prefix(6).map(\.id)
        let a = generator.duel(lessonIDs: Array(lessons), seed: 99)
        let b = ExerciseGenerator(pack: pack).duel(lessonIDs: Array(lessons), seed: 99)
        #expect(a.count == 10)
        #expect(a == b)
        let c = generator.duel(lessonIDs: Array(lessons), seed: 100)
        #expect(a != c)
    }

    @Test func reviewCoversWordsAndSentences() throws {
        let lesson = try #require(pack.pathLessons.first)
        let ids = Array(lesson.wordIDs.prefix(3)) + Array(lesson.sentenceIDs.prefix(1))
        let ex = generator.review(itemIDs: ids, seed: 5)
        #expect(ex.count == ids.count)
        #expect(Set(ex.compactMap(\.itemID)).isSubset(of: Set(ids)))
    }

    @Test func couchMixesSentences() {
        let ids = pack.pathLessons.prefix(4).map(\.id)
        let ex = generator.couch(lessonIDs: Array(ids), seed: 2)
        #expect(ex.count == 12)
        #expect(ex.contains { $0.kind == .wordOrder })
    }
}

@Suite("Alle Sprachpakete")
struct AllPacksTests {
    static let packIDs = ["th-de", "ru-de", "en-de", "zh-de"]

    @Test(arguments: packIDs)
    func packLoadsAndGenerates(_ id: String) throws {
        let pack = try ContentLoader.load(root: Fixture.contentRoot, packID: id)
        #expect(pack.manifest.id == id)
        #expect(pack.units.count >= 10)
        #expect(pack.chapters.count >= 4)
        let generator = ExerciseGenerator(pack: pack)
        for lesson in pack.allLessons {
            #expect(lesson.wordIDs.allSatisfy { pack.word($0) != nil }, "\(lesson.id)")
            let ex = generator.lesson(lesson, seed: 9, speechAvailable: false)
            #expect(ex.filter(\.isScored).count >= 3, "\(lesson.id)")
            if !pack.manifest.hasScript { #expect(!ex.contains { $0.kind == .scriptRecognition }) }
            if !pack.manifest.hasTones { #expect(!ex.contains { $0.kind == .toneDiscrimination }) }
        }
        let duel = generator.duel(lessonIDs: pack.pathLessons.prefix(4).map(\.id), seed: 5)
        #expect(duel == ExerciseGenerator(pack: pack).duel(lessonIDs: pack.pathLessons.prefix(4).map(\.id), seed: 5))
    }

    @Test func indexListsAllPacks() throws {
        let index = try ContentLoader.index(at: Fixture.contentRoot)
        #expect(index.packs.map(\.id) == Self.packIDs)
    }

    @Test func mandarinTonesFromPinyin() throws {
        #expect(Romanization.tones(of: "nǐ hǎo ma", system: "mandarin") == [.dipping, .dipping, .neutral])
        #expect(Romanization.tones(of: "xiè xie", system: "mandarin") == [.falling, .neutral])
        #expect(Romanization.tones(of: "lǜ sè", system: "mandarin") == [.falling, .falling])
        let zh = try ContentLoader.load(root: Fixture.contentRoot, packID: "zh-de")
        for w in zh.words {
            #expect(Romanization.tones(of: w.romanization, system: "mandarin") == w.tones, "\(w.id)")
        }
    }

    @Test func toneExercisesUsePackToneSystem() throws {
        let zh = try ContentLoader.load(root: Fixture.contentRoot, packID: "zh-de")
        let gen = ExerciseGenerator(pack: zh)
        var rng = SeededRandom(seed: 1)
        let word = try #require(zh.words.first { $0.tones.count == 1 && $0.tones[0] != .neutral })
        let ex = try #require(gen.wordExercise(.toneDiscrimination, word: word, reverse: false, rng: &rng))
        guard case .choice(let q) = ex.payload else { Issue.record("Auswahlfrage erwartet"); return }
        #expect(q.options.allSatisfy { Tone.mandarin.contains($0.tone ?? .mid) })
    }
}


@Suite("Kurs nach Stufen")
struct CourseTests {
    let pack = Fixture.pack

    @Test func levelsInOrder() {
        #expect(pack.levels.map(\.code) == ["A0", "A1", "A2", "B1"])
        #expect(pack.pathLessons.first?.id == "u01-l1")
        #expect(pack.scriptLessons.allSatisfy { !($0.characterIDs ?? []).isEmpty })
    }

    @Test func everyUnitHasTipAndGoal() {
        for unit in pack.units {
            #expect(unit.tip != nil, "\(unit.id)")
            #expect(unit.goal != nil, "\(unit.id)")
        }
    }

    @Test func scriptLessonTracesAndQuizzes() throws {
        let lesson = try #require(pack.scriptLessons.first)
        let ex = ExerciseGenerator(pack: pack).lesson(lesson, seed: 1, speechAvailable: false)
        #expect(ex.first?.kind == .trace)
        #expect(ex.contains { $0.kind == .letterSound })
    }

    @Test func advancedLessonsWriteAndListen() throws {
        let unit = try #require(pack.units.first { $0.cefr == "A2" && $0.dialogue != nil })
        let lesson = try #require(unit.lessons.last)
        let ex = ExerciseGenerator(pack: pack).lesson(lesson, seed: 2, speechAvailable: false)
        #expect(ex.contains { $0.kind == .typeAnswer })
        #expect(ex.contains { $0.kind == .dictation })
        #expect(ex.contains { $0.kind == .translate })
        #expect(ex.contains { $0.kind == .dialogue })
        for e in ex {
            if case .dialogue(let q) = e.payload { #expect(q.options.indices.contains(q.correctIndex)) }
            if case .typing(let q) = e.payload { #expect(!q.answers.isEmpty) }
        }
    }

    @Test(arguments: ["th-de", "ru-de", "en-de", "zh-de"])
    func checkpointAndPlacement(_ id: String) throws {
        let p = try ContentLoader.load(root: Fixture.contentRoot, packID: id)
        let gen = ExerciseGenerator(pack: p)
        for level in p.levels where level.code != "A0" {
            #expect(gen.checkpoint(level: level.code, seed: 1).count >= 10, "\(id) \(level.code)")
        }
        let placement = gen.placement(seed: 3)
        #expect(Set(placement.map(\.level)) == Set(p.levels.map(\.code).filter { $0 != "A0" }))
        #expect(!p.writingPrompts.isEmpty)
    }
}
