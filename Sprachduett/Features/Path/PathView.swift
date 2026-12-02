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
                    ForEach(model.pack.units) { unit in
                        UnitSection(unit: unit) { lesson in start(lesson) }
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

// MARK: - Einheit mit Lektionsknoten

struct UnitSection: View {
    let unit: DuettContent.Unit
    var onStart: (Lesson) -> Void
    @Environment(AppModel.self) private var model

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
                Text("\(unit.lessons.filter { done.contains($0.id) }.count)/\(unit.lessons.count)")
                    .font(.duettCaption).foregroundStyle(tint)
            }
            .duettCard(padding: 14)

            ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { i, lesson in
                LessonNode(lesson: lesson, tint: tint, isDone: done.contains(lesson.id),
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
    let isUnlocked: Bool
    let isCurrent: Bool
    let offset: CGFloat
    var onTap: () -> Void
    @State private var pulse = false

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
                    Image(systemName: isDone ? "checkmark" : isUnlocked ? "star.fill" : "lock.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(isUnlocked ? .white : Theme.inkSoft)
                }
                Text(lesson.title).font(.duettCaption).foregroundStyle(isUnlocked ? Theme.ink : Theme.inkSoft)
                Text("\(lesson.minutes) Min.").font(.caption2).foregroundStyle(Theme.inkSoft)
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
