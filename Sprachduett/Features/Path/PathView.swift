import DuettContent
import DuettCore
import SwiftUI

/// Lernpfad: Einheiten mit Lektionsknoten, Kopf mit Serie/XP, Auffrischen und Partner-Status.
struct PathView: View {
    @Environment(AppModel.self) private var model
    @State private var activeSession: SessionViewModel?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header
                    partnerCard
                    reviewCard
                    placementCard
                    ForEach(model.pack.levels) { level in
                        LevelSection(level: level, onStart: start, onCheckpoint: startCheckpoint)
                    }
                    Text("Inhalte: Version \(model.pack.manifest.version) · noch nicht muttersprachlich geprüft")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft).padding(.bottom, 24)
                }
                .padding(.horizontal, 20)
            }
            .screenBackground()
            .navigationTitle("Lernen")
            .toolbar(.hidden, for: .navigationBar)
            .fullScreenCover(item: $activeSession) { session in
                SessionView(session: session) { finished in model.finish(finished) }
                    .environment(model)
            }
        }
    }

    private var header: some View {
        let level = model.progress.level
        return VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(greeting).font(.duettTitle).foregroundStyle(Theme.ink)
                    Text(level.title).font(.duettBody).foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                AvatarView(style: model.myAvatar, size: 56, mood: model.progress.learnedToday ? .happy : .sleepy)
            }
            HStack(spacing: 10) {
                StatPill(symbol: "flame.fill", value: "\(model.progress.streak)", tint: Theme.coral)
                    .accessibilityLabel(Text("Serie: \(model.progress.streak) Tage"))
                StatPill(symbol: "heart.fill", value: "\(model.summary.coupleStreak)", tint: Theme.orchid)
                    .accessibilityLabel(Text("Paar-Serie: \(model.summary.coupleStreak) Tage"))
                StatPill(symbol: "star.fill", value: "\(model.progress.profile.totalXP)", tint: Theme.sunset)
                Spacer()
                LanguageButton()
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Level \(level.level)").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    Spacer()
                    Text("Heute \(model.progress.todaySeconds / 60)/\(model.progress.profile.dailyGoalMinutes) Min.")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                ProgressCapsule(value: level.progress, tint: Theme.sunset)
                ProgressCapsule(value: model.progress.dailyGoalProgress, tint: Theme.lagoon, height: 8)
            }
        }
        .padding(.top, 12)
    }

    private var greeting: String {
        let name = model.progress.profile.name
        let hour = Calendar.duett.component(.hour, from: .now)
        let base = hour < 11 ? String(localized: "Guten Morgen") : hour < 18 ? String(localized: "Hallo") : String(localized: "Guten Abend")
        return name.isEmpty ? base : "\(base), \(name)"
    }

    @ViewBuilder
    private var partnerCard: some View {
        if let partner = model.couple.partner {
            Button { model.selectedTab = .duett } label: {
                HStack(spacing: 14) {
                    CoupleAvatars(me: model.myAvatar, partner: model.partnerAvatar, size: 44,
                                  partnerMood: model.summary.partnerLearnedToday ? .happy : .sleepy)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.summary.partnerLearnedToday ? "\(partner.displayName) hat heute gelernt ✓"
                                                                : "\(partner.displayName) war heute noch nicht da")
                            .font(.duettHeadline).foregroundStyle(Theme.ink)
                        Text("Paar-Serie: \(model.summary.coupleStreak) Tage").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Theme.inkSoft)
                }
                .duettCard(padding: 14)
            }
            .buttonStyle(.plain)
        } else {
            Button { model.selectedTab = .duett } label: {
                HStack(spacing: 14) {
                    Image(systemName: "person.2.badge.plus").font(.title2).foregroundStyle(Theme.coral)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Partner einladen").font(.duettHeadline).foregroundStyle(Theme.ink)
                        Text("Zusammen macht's mehr Spaß").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Theme.inkSoft)
                }
                .duettCard(padding: 14)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var reviewCard: some View {
        let due = model.progress.dueCount
        if due > 0 {
            Button { startReview() } label: {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill").font(.system(size: 36))
                        .foregroundStyle(Theme.lagoon)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auffrischen").font(.duettHeadline).foregroundStyle(Theme.ink)
                        Text("\(due) Karten sind fällig").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    }
                    Spacer()
                    Text("Start").font(.duettHeadline).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Theme.lagoon, in: Capsule())
                }
                .duettCard(padding: 14)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("path.review")
        }
    }

    private func start(_ lesson: Lesson) {
        let exercises = model.generator.lesson(lesson, seed: UInt64(Date.now.timeIntervalSince1970),
                                               speechAvailable: model.speechExercisesAvailable)
        activeSession = SessionViewModel(kind: .lesson(lesson), exercises: exercises)
    }

    @ViewBuilder
    private var placementCard: some View {
        let started = !model.progress.completedLessonIDs.isEmpty
        if !started {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "Wo startest du?", symbol: "location.north.circle.fill")
                Text("Ganz neu? Dann beginne mit Lektion 1 – oder zuerst mit der Schrift. Schon Vorkenntnisse? Der Einstufungstest schaltet frei, was du schon kannst.")
                    .font(.duettBody).foregroundStyle(Theme.inkSoft)
                Button("Einstufungstest machen", action: startPlacement)
                    .buttonStyle(.duett(.secondary))
                    .accessibilityIdentifier("path.placement")
            }
            .duettCard()
        }
    }

    private func startCheckpoint(_ level: CourseLevel) {
        let ex = model.generator.checkpoint(level: level.code, seed: UInt64(Date.now.timeIntervalSince1970))
        guard !ex.isEmpty else { return }
        activeSession = SessionViewModel(kind: .checkpoint(level: level.code), exercises: ex)
    }

    private func startPlacement() {
        let items = model.generator.placement(seed: UInt64(Date.now.timeIntervalSince1970))
        guard !items.isEmpty else { return }
        activeSession = SessionViewModel(kind: .placement(levels: items.map(\.level)), exercises: items.map(\.exercise))
    }

    private func startReview() {
        let ids = model.progress.dueItemIDs(limit: 12)
        let exercises = model.generator.review(itemIDs: ids, seed: UInt64(Date.now.timeIntervalSince1970))
        guard !exercises.isEmpty else { return }
        activeSession = SessionViewModel(kind: .review, exercises: exercises)
    }
}

extension SessionViewModel: Identifiable {
    nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}

extension AppModel {
    /// Speichert das Ergebnis einer Session und gibt es für die Zusammenfassung zurück.
    func finish(_ session: SessionViewModel) -> SessionOutcome? {
        let coupleStreak = summary.coupleStreak
        var outcome: SessionOutcome?
        switch session.kind {
        case .lesson(let lesson):
            outcome = progress.completeLesson(lesson, answers: session.answers, mistakes: session.mistakes,
                                              seconds: session.elapsedSeconds, newItemIDs: session.introducedItemIDs,
                                              coupleStreak: coupleStreak, pack: pack)
        case .review:
            outcome = progress.completeReview(answers: session.answers, seconds: session.elapsedSeconds,
                                              coupleStreak: coupleStreak, pack: pack)
        case .duel(let duel):
            let before = progress.level.level
            progress.recordDuel(correct: session.correctCount, won: nil)
            let result = DuelResultRecord(duelID: duel.duelID, memberID: couple.myID, correct: session.correctCount,
                                          total: session.scoredCount, durationMs: session.elapsedMs,
                                          answers: session.duelAnswers, finishedAt: .now)
            Task { await couple.submit(result: result) }
            outcome = SessionOutcome(xpEarned: session.correctCount * XPRules.duelCorrect, correct: session.correctCount,
                                     total: session.scoredCount, levelBefore: before, levelAfter: progress.level.level,
                                     streak: progress.streak, newAchievements: [], dailyGoalReached: false)
        case .checkpoint(let code):
            let before = progress.level.level
            guard let level = pack.levels.first(where: { $0.code == code }) else { return nil }
            let passed = progress.completeCheckpoint(level, correct: session.correctCount, total: session.scoredCount,
                                                     seconds: session.elapsedSeconds)
            if passed { celebration = String(localized: "\(code) geschafft! 🏅") }
            outcome = SessionOutcome(xpEarned: session.correctCount * XPRules.correctAnswer + (passed ? 50 : 0),
                                     correct: session.correctCount, total: session.scoredCount, levelBefore: before,
                                     levelAfter: progress.level.level, streak: progress.streak, newAchievements: [],
                                     dailyGoalReached: false)
        case .placement(let levels):
            var results: [String: (correct: Int, total: Int)] = [:]
            for (ex, level) in zip(session.queue, levels) {
                guard let ok = session.outcomes[ex.id] else { continue }
                var r = results[level] ?? (0, 0)
                r.total += 1
                if ok { r.correct += 1 }
                results[level] = r
            }
            let passed = progress.applyPlacement(results: results, pack: pack)
            showBanner(title: String(localized: "Einstufung"),
                       message: passed.isEmpty ? String(localized: "Du startest ganz am Anfang – perfekt!")
                                               : String(localized: "Freigeschaltet bis einschließlich \(passed.last ?? "")."),
                       symbol: "location.north.circle.fill")
            outcome = SessionOutcome(xpEarned: 0, correct: session.correctCount, total: session.scoredCount,
                                     levelBefore: progress.level.level, levelAfter: progress.level.level,
                                     streak: progress.streak, newAchievements: [], dailyGoalReached: false)
        case .couch:
            let before = progress.level.level
            progress.recordCouchRound()
            outcome = SessionOutcome(xpEarned: XPRules.couchRound, correct: session.correctCount, total: session.scoredCount,
                                     levelBefore: before, levelAfter: progress.level.level, streak: progress.streak,
                                     newAchievements: [], dailyGoalReached: false)
        }
        Task { await afterActivity() }
        return outcome
    }
}

// MARK: - Stufe

struct LevelSection: View {
    let level: CourseLevel
    var onStart: (Lesson) -> Void
    var onCheckpoint: (CourseLevel) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let done = model.progress.completedLessonIDs
        let finished = level.lessons.filter { done.contains($0.id) }.count
        VStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(level.code).font(.system(.title2, design: .rounded).weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(Theme.duskGradient, in: Capsule())
                    Text(level.title).font(.duettHeadline).foregroundStyle(Theme.ink)
                    Spacer()
                    if model.progress.passedCheckpoint(level) {
                        Image(systemName: "rosette").foregroundStyle(Theme.sunset).font(.title2)
                    }
                }
                Text(level.goal).font(.duettBody).foregroundStyle(Theme.inkSoft)
                ProgressCapsule(value: Double(finished) / Double(max(1, level.lessons.count)), tint: Theme.lagoon, height: 8)
            }
            .padding(.top, 12)
            ForEach(level.units) { unit in
                UnitSection(unit: unit, onStart: onStart)
            }
            if level.code != "A0" {
                CheckpointNode(level: level) { onCheckpoint(level) }
            }
        }
    }
}

struct CheckpointNode: View {
    let level: CourseLevel
    var onTap: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let available = model.progress.checkpointAvailable(level)
        let passed = model.progress.passedCheckpoint(level)
        Button(action: onTap) {
            HStack(spacing: 14) {
                Image(systemName: passed ? "checkmark.seal.fill" : available ? "flag.checkered" : "lock.fill")
                    .font(.title).foregroundStyle(passed ? Theme.success : available ? Theme.sunset : Theme.inkSoft)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Abschlusstest \(level.code)").font(.duettHeadline).foregroundStyle(Theme.ink)
                    Text(passed ? "Bestanden – die nächste Stufe ist offen."
                         : available ? "15 Fragen, 80 % zum Bestehen. Du schaffst das!"
                                     : "Schließe erst alle Lektionen dieser Stufe ab.")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                Spacer()
            }
            .duettCard(padding: 14)
        }
        .buttonStyle(.plain)
        .disabled(!available)
        .accessibilityIdentifier("checkpoint.\(level.code)")
    }
}

// MARK: - Einheit mit Lektionsknoten

struct UnitSection: View {
    let unit: DuettContent.Unit
    var onStart: (Lesson) -> Void
    @Environment(AppModel.self) private var model
    @State private var showTip = false

    var body: some View {
        let tint = Theme.unitColor(unit.color)
        let done = model.progress.completedLessonIDs
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                Image(systemName: unit.icon)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(tint.gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Einheit \(unit.order)").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    Text(unit.title).font(.duettHeadline).foregroundStyle(Theme.ink)
                    Text(unit.subtitle).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                VStack(spacing: 6) {
                    Text("\(unit.lessons.filter { done.contains($0.id) }.count)/\(unit.lessons.count)")
                        .font(.duettCaption).foregroundStyle(tint)
                    if unit.tip != nil {
                        Button { showTip = true } label: {
                            Label("Tipps", systemImage: "lightbulb.fill").font(.duettCaption)
                                .padding(.horizontal, 8).padding(.vertical, 4)
                                .background(Theme.sunset.opacity(0.18), in: Capsule())
                                .foregroundStyle(Theme.ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("tip.\(unit.id)")
                    }
                }
            }
            .duettCard(padding: 14)
            .sheet(isPresented: $showTip) { TipSheet(unit: unit).environment(model) }

            ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { i, lesson in
                LessonNode(lesson: lesson, tint: tint, isDone: done.contains(lesson.id),
                           strength: model.progress.strength(of: lesson),
                           isUnlocked: model.progress.isUnlocked(lesson, in: model.pack),
                           isCurrent: model.progress.nextLesson(in: model.pack)?.id == lesson.id,
                           offset: CGFloat([0, 50, 70, 40, -10, -50, -30][i % 7])) {
                    onStart(lesson)
                }
            }
        }
    }
}

struct LessonNode: View {
    let lesson: Lesson
    let tint: Color
    let isDone: Bool
    var strength: Double?
    let isUnlocked: Bool
    let isCurrent: Bool
    let offset: CGFloat
    var onTap: () -> Void
    @State private var pulse = false

    /// Verblasst: viele Karten der Lektion sind fällig.
    private var fading: Bool { isDone && (strength ?? 1) < 0.6 }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                ZStack {
                    if isCurrent {
                        Circle().stroke(tint.opacity(0.35), lineWidth: 6)
                            .frame(width: 92, height: 92)
                            .scaleEffect(pulse ? 1.08 : 0.95)
                    }
                    Circle()
                        .fill(isUnlocked ? AnyShapeStyle(tint.gradient) : AnyShapeStyle(Theme.sandDeep))
                        .frame(width: 74, height: 74)
                        .shadow(color: tint.opacity(isUnlocked ? 0.35 : 0), radius: 8, y: 5)
                    Image(systemName: isDone ? (fading ? "arrow.counterclockwise" : "checkmark")
                                             : isUnlocked ? "star.fill" : "lock.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(isUnlocked ? .white : Theme.inkSoft)
                    if let strength, isDone {
                        Circle()
                            .trim(from: 0, to: strength)
                            .stroke(Theme.sunset, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 84, height: 84)
                    }
                }
                .saturation(fading ? 0.4 : 1)
                Text(lesson.title).font(.duettCaption).foregroundStyle(isUnlocked ? Theme.ink : Theme.inkSoft)
                Text(fading ? "Auffrischen!" : "\(lesson.minutes) Min.").font(.caption2)
                    .foregroundStyle(fading ? Theme.coral : Theme.inkSoft)
            }
        }
        .buttonStyle(.plain)
        .disabled(!isUnlocked)
        .offset(x: offset)
        .accessibilityIdentifier("lesson.\(lesson.id)")
        .accessibilityLabel(Text("\(lesson.title), \(isDone ? "abgeschlossen" : isUnlocked ? "offen" : "gesperrt")"))
        .onAppear {
            guard isCurrent else { return }
            withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

// MARK: - Tipps

struct TipSheet: View {
    let unit: DuettContent.Unit
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let goal = unit.goal {
                        Label(goal, systemImage: "target").font(.duettBody).foregroundStyle(Theme.lagoon)
                    }
                    if let tip = unit.tip {
                        Text(tip.title).font(.duettTitle).foregroundStyle(Theme.ink)
                        Text(tip.body).font(.duettBody).foregroundStyle(Theme.ink).lineSpacing(4)
                        ForEach(Array(tip.examples.enumerated()), id: \.offset) { _, ex in
                            Button { model.speech.speak(ex.script) } label: {
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: "speaker.wave.2.fill").foregroundStyle(Theme.lagoon)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ex.script).font(Theme.thai(22)).foregroundStyle(Theme.ink)
                                        if ex.romanization.lowercased() != ex.script.lowercased() {
                                            Text(ex.romanization).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                                        }
                                        Text(ex.meaning).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                                    }
                                    Spacer()
                                }
                                .duettCard(padding: 14)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if let dialogue = unit.dialogue {
                        Text("Dialog: \(dialogue.title)").font(.duettHeadline).foregroundStyle(Theme.ink).padding(.top, 8)
                        Text(dialogue.setting).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                        ForEach(Array(dialogue.lines.enumerated()), id: \.offset) { _, line in
                            HStack(alignment: .top) {
                                Text(line.role.rawValue).font(.duettCaption.weight(.bold))
                                    .foregroundStyle(line.role == .a ? Theme.lagoon : Theme.coral)
                                    .frame(width: 18)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(line.script).font(Theme.thai(17)).foregroundStyle(Theme.ink)
                                    Text(line.meaning).font(.caption).foregroundStyle(Theme.inkSoft)
                                }
                            }
                            .onTapGesture { model.speech.speak(line.script) }
                        }
                    }
                }
                .padding(24)
            }
            .screenBackground()
            .navigationTitle(unit.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
    }
}
