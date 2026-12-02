import DuettContent
import DuettCore
import Foundation

/// Debug-Partner „Mali“: spielt alle Paar-Funktionen ohne zweites Gerät durch.
///
/// Hält eine eigene kleine „Cloud“ (alle Records) in UserDefaults. Bei jedem Abruf reagiert der
/// Partner zeitversetzt: lernt einmal am Tag, beantwortet Duelle, löst Story-Szenen, stupst zurück.
actor SimulatedCoupleSync: CoupleSyncing {
    nonisolated let isSimulated = true
    static let partnerID = "sim-partner-mali"

    private let defaults: UserDefaults
    private let chapters: [StoryChapter]
    private let reactionDelay: TimeInterval
    private var world: CoupleSnapshot
    private let worldKey = "sim.world.v1"

    init(suiteName: String? = nil, chapters: [StoryChapter], reactionDelay: TimeInterval = 12) {
        let defaults = suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard
        self.defaults = defaults
        self.chapters = chapters
        self.reactionDelay = reactionDelay
        if let data = defaults.data(forKey: worldKey),
           let saved = try? JSONDecoder().decode(CoupleSnapshot.self, from: data) {
            world = saved
        } else {
            world = CoupleSnapshot(members: [Self.makePartner(now: .now)])
        }
    }

    private static func makePartner(now: Date, packID: String = legacyPackID) -> MemberSnapshot {
        let today = DayKey(now)
        // Etwas Vorgeschichte: an 5 der letzten 7 Tage gelernt.
        let days = [1, 2, 3, 5, 6].map { today.adding(days: -$0).rawValue }.sorted()
        return MemberSnapshot(memberID: partnerID, role: .b, displayName: "Mali", avatar: "lagoon.bun",
                              dailyGoalMinutes: 10, totalXP: 640, weekKey: WeekKey(now).rawValue, weekXP: 180,
                              streak: 3, lastActiveDay: days.last, activeDays: days, lessonsCompleted: 6,
                              handicapEnabled: false, updatedAt: now, packID: packID)
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(world) { defaults.set(data, forKey: worldKey) }
    }

    /// Sprachen, in denen ich lerne – Mali lernt dieselben.
    private var activePacks: [String] {
        let mine = world.members.filter { $0.memberID != Self.partnerID }.map(\.pack)
        return Array(Set(mine + [legacyPackID])).sorted()
    }

    private func partner(packID: String) -> MemberSnapshot {
        world.member(Self.partnerID, packID: packID) ?? Self.makePartner(now: .now, packID: packID)
    }

    // MARK: CoupleSyncing

    func status() async -> PairingStatus { .paired(role: .a) }

    func stableMemberID() async -> String? { nil }

    func createInvite(ownerName: String) async throws -> URL {
        URL(string: "https://www.icloud.com/share/simulierter-partner")!
    }

    func subscribe() async throws {}

    func leave() async throws {
        world = CoupleSnapshot(members: [Self.makePartner(now: .now)])
        persist()
    }

    func save(_ records: [SyncRecord]) async throws {
        for r in records { apply(r) }
        persist()
    }

    func fetchChanges() async throws -> [SyncChange] {
        simulate(now: .now)
        persist()
        var out: [SyncChange] = world.members.map { .upsert(.member($0)) }
        out += world.duels.map { .upsert(.duel($0)) }
        out += world.duelResults.map { .upsert(.duelResult($0)) }
        out += world.storyTurns.map { .upsert(.storyTurn($0)) }
        out += world.nudges.map { .upsert(.nudge($0)) }
        out += world.writings.map { .upsert(.writing($0)) }
        out += world.feedback.map { .upsert(.feedback($0)) }
        return out
    }

    // MARK: Debug-Auslöser

    func forcePartnerLearn() {
        learn(now: .now, force: true)
        persist()
    }

    func partnerChallenge(lessonIDs: [String], packVersion: String) {
        let duel = DuelRecord(duelID: UUID().uuidString, createdBy: Self.partnerID,
                              seed: UInt64.random(in: 1...UInt64.max), packVersion: packVersion,
                              lessonIDs: lessonIDs, createdAt: .now)
        world.upsert(duel: duel)
        let result = DuelResultRecord(duelID: duel.duelID, memberID: Self.partnerID, correct: Int.random(in: 6...9),
                                      total: 10, durationMs: Int.random(in: 45_000...80_000), answers: [],
                                      finishedAt: .now)
        world.upsert(result: result)
        sendNudge(kind: .duelInvite, message: "Mali fordert dich zum Duell heraus ⚡️", now: .now)
        persist()
    }

    func partnerNudge() {
        sendNudge(kind: .nudge, message: "Dein Duett-Partner hat schon gelernt 👀", now: .now)
        persist()
    }

    func partnerStoryTurn(myID: String) {
        playStory(now: .now.addingTimeInterval(reactionDelay + 1), force: true)
        persist()
    }

    // MARK: Simulation

    private func apply(_ r: SyncRecord) {
        switch r {
        case .member(let m): world.upsert(member: m)
        case .duel(let d): world.upsert(duel: d)
        case .duelResult(let x): world.upsert(result: x)
        case .storyTurn(let t): world.upsert(turn: t)
        case .nudge(let n): world.upsert(nudge: n)
        case .writing(let w): world.upsert(writing: w)
        case .feedback(let f): world.upsert(feedback: f)
        }
    }

    private func simulate(now: Date) {
        learn(now: now, force: false)
        answerDuels(now: now)
        playStory(now: now, force: false)
        replyToNudges(now: now)
        reviewWritings(now: now)
    }

    /// Mali korrigiert meine Texte (freundlich, ohne echte Sprachkorrektur).
    private func reviewWritings(now: Date) {
        for w in world.writings where w.authorID != Self.partnerID && world.feedback(for: w.id) == nil {
            guard now.timeIntervalSince(w.createdAt) > reactionDelay else { continue }
            world.upsert(feedback: WritingFeedbackRecord(writingID: w.id, reviewerID: Self.partnerID, stars: 4,
                                                         correctedText: w.text,
                                                         comment: "Schön geschrieben! Achte noch auf die Satzzeichen. 💛",
                                                         createdAt: now))
            world.upsert(nudge: NudgeRecord(id: UUID().uuidString, fromMemberID: Self.partnerID, toMemberID: w.authorID,
                                            kind: .cheer, message: "Mali hat deinen Text korrigiert ✅", createdAt: now))
        }
    }

    /// Lernt einmal am Tag ab einer „Lieblingsstunde“, die jeden Tag etwas anders ist.
    private func learn(now: Date, force: Bool) {
        for packID in activePacks { learn(now: now, force: force, packID: packID) }
    }

    private func learn(now: Date, force: Bool, packID: String) {
        var p = partner(packID: packID)
        let today = DayKey(now)
        var rng = SeededRandom(seed: SeededRandom.seed(from: today.rawValue))
        let hour = Calendar.duett.component(.hour, from: now)
        let favouriteHour = 7 + Int(rng.next() % 12)
        guard force || (!p.learned(on: today) && hour >= favouriteHour) else { return }
        let xp = 90 + Int(rng.next() % 110)
        let week = WeekKey(now).rawValue
        if p.weekKey != week {
            p.weekKey = week
            p.weekXP = 0
        }
        p.weekXP += xp
        p.totalXP += xp
        p.lessonsCompleted += 1
        if !p.learned(on: today) {
            p.activeDays = Array((p.activeDays + [today.rawValue]).suffix(60))
        }
        p.lastActiveDay = today.rawValue
        p.streak = Streaks.current(activeDays: p.activeDaySet, today: today)
        p.updatedAt = now
        world.upsert(member: p)
    }

    private func answerDuels(now: Date) {
        for duel in world.duels where duel.createdBy != Self.partnerID {
            let answered = world.duelResults.contains { $0.duelID == duel.duelID && $0.memberID == Self.partnerID }
            guard !answered, now.timeIntervalSince(duel.createdAt) > reactionDelay else { continue }
            var rng = SeededRandom(seed: duel.seed)
            let correct = 5 + Int(rng.next() % 6)
            world.upsert(result: DuelResultRecord(duelID: duel.duelID, memberID: Self.partnerID, correct: correct,
                                                  total: 10, durationMs: 40_000 + Int(rng.next() % 50_000),
                                                  answers: [], finishedAt: now))
            world.upsert(nudge: NudgeRecord(id: UUID().uuidString, fromMemberID: Self.partnerID,
                                            toMemberID: duel.createdBy, kind: .cheer,
                                            message: "Mali hat dein Duell gespielt: \(correct)/10", createdAt: now))
        }
    }

    /// Antwortet auf Szenen, deren letzter Zug von mir kam (meine ID steht im Zug selbst).
    private func playStory(now: Date, force: Bool) {
        let engine = StoryEngine(chapters: chapters)
        for chapter in engine.chapters {
            let turns = world.storyTurns.filter { $0.chapterID == chapter.id }
            guard let last = turns.max(by: { $0.completedAt < $1.completedAt }) else { continue }
            guard engine.whoseTurn(in: chapter, turns: world.storyTurns) == .b,
                  let next = chapter.scenes.first(where: { s in !turns.contains { $0.sceneID == s.id } }),
                  last.memberID != Self.partnerID,
                  force || now.timeIntervalSince(last.completedAt) > reactionDelay else { continue }
            var rng = SeededRandom(seed: SeededRandom.seed(from: next.id))
            let choice = next.choices.isEmpty ? nil : next.choices[Int(rng.next() % UInt64(next.choices.count))].id
            world.upsert(turn: StoryTurnRecord(chapterID: chapter.id, sceneID: next.id, memberID: Self.partnerID,
                                               choiceID: choice, completedAt: now, packID: last.packID))
            world.upsert(nudge: NudgeRecord(id: UUID().uuidString, fromMemberID: Self.partnerID, toMemberID: last.memberID,
                                            kind: .storyTurn, message: "Mali hat „\(next.title)“ gelöst – du bist dran!",
                                            createdAt: now))
        }
    }

    private func replyToNudges(now: Date) {
        guard let lastFromMe = world.nudges.first(where: { $0.fromMemberID != Self.partnerID && $0.kind == .nudge }),
              now.timeIntervalSince(lastFromMe.createdAt) > reactionDelay / 2 else { return }
        let replied = world.nudges.contains { $0.fromMemberID == Self.partnerID && $0.createdAt > lastFromMe.createdAt }
        guard !replied else { return }
        learn(now: now, force: true)
        world.upsert(nudge: NudgeRecord(id: UUID().uuidString, fromMemberID: Self.partnerID,
                                        toMemberID: lastFromMe.fromMemberID, kind: .cheer,
                                        message: "Okay, okay – ich lerne ja schon! 😄", createdAt: now))
    }

    private func sendNudge(kind: NudgeRecord.Kind, message: String, now: Date) {
        let me = world.members.first { $0.memberID != Self.partnerID }?.memberID ?? "me"
        world.upsert(nudge: NudgeRecord(id: UUID().uuidString, fromMemberID: Self.partnerID, toMemberID: me,
                                        kind: kind, message: message, createdAt: now))
    }
}
