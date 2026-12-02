import DuettContent
import DuettCore
import SwiftUI

/// Rahmen für alle Lern-Sessions: Fortschritt oben, Übung in der Mitte, Rückmeldung unten.
struct SessionView: View {
    @State var session: SessionViewModel
    /// Wird mit der fertigen Session aufgerufen und liefert das Ergebnis für die Zusammenfassung.
    var onFinish: (SessionViewModel) -> SessionOutcome?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var outcome: SessionOutcome?
    @State private var confirmExit = false

    var body: some View {
        VStack(spacing: 16) {
            header
            if session.phase == .finished {
                SessionSummaryView(kind: session.kind, outcome: outcome, correct: session.correctCount,
                                   total: session.scoredCount) { dismiss() }
            } else if let ex = session.current {
                exercise(ex)
                    .id(ex.id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .screenBackground()
        .safeAreaInset(edge: .bottom) {
            if case .feedback(let correct) = session.phase, let ex = session.current {
                FeedbackBar(correct: correct, solution: solution(for: ex)) {
                    withAnimation(.easeInOut(duration: 0.3)) { session.advance() }
                }
                .transition(.move(edge: .bottom))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: session.phase)
        .onChange(of: session.phase) { _, phase in
            if phase == .finished, outcome == nil {
                outcome = onFinish(session)
                if outcome?.leveledUp == true || outcome?.dailyGoalReached == true { Feedback.celebrate() }
            }
        }
        .confirmationDialog("Session beenden?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Beenden", role: .destructive) { dismiss() }
            Button("Weiterlernen", role: .cancel) {}
        } message: {
            Text("Dein Fortschritt in dieser Session geht verloren.")
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                if session.phase == .finished || session.index == 0 { dismiss() } else { confirmExit = true }
            } label: {
                Image(systemName: "xmark").font(.headline).foregroundStyle(Theme.inkSoft)
                    .frame(width: 36, height: 36)
                    .background(Theme.card, in: Circle())
            }
            .accessibilityLabel(Text("Schließen"))
            .accessibilityIdentifier("session.close")
            ProgressCapsule(value: session.progress)
            if let name = session.currentPlayerName {
                Text(name).font(.duettCaption).padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Theme.lagoon.opacity(0.18), in: Capsule())
                    .foregroundStyle(Theme.lagoon)
            }
        }
        .padding(.top, 8)
    }

    private var revealed: Bool {
        if case .feedback = session.phase { return true }
        return false
    }

    @ViewBuilder
    private func exercise(_ ex: Exercise) -> some View {
        let roman = model.progress.profile.showRomanization
        switch ex.payload {
        case .flashcard(let item):
            FlashcardView(item: item, showRomanization: true) { session.submit(correct: true) }
        case .choice(let q):
            ChoiceExerciseView(question: q, kind: ex.kind, showRomanization: roman, revealed: revealed) { session.submit(correct: $0) }
        case .wordOrder(let q):
            WordOrderView(question: q, showRomanization: roman, revealed: revealed) { session.submit(correct: $0) }
        case .cloze(let q):
            ClozeView(question: q, showRomanization: roman, revealed: revealed) { session.submit(correct: $0) }
        case .typing(let q):
            TypingExerciseView(question: q, kind: ex.kind, revealed: revealed) { session.submit(correct: $0) }
        case .dialogue(let q):
            DialogueExerciseView(question: q, showRomanization: roman, revealed: revealed) { session.submit(correct: $0) }
        case .trace(let c):
            TraceExerciseView(character: c) { session.submit(correct: true) }
        case .speak(let item):
            SpeakRepeatView(item: item, showRomanization: roman, onAnswer: { session.submit(correct: $0) },
                            onSkip: { session.skip() })
        }
    }

    private func solution(for ex: Exercise) -> String {
        switch ex.payload {
        case .choice(let q):
            let o = q.options[q.correctIndex]
            return [o.title, o.subtitle].compactMap { $0 }.joined(separator: " · ")
        case .wordOrder(let q):
            return q.solution.map(\.script).joined(separator: " ") + "\n" + q.solution.map(\.romanization).joined(separator: " ")
        case .cloze(let q):
            let t = q.options[q.correctIndex]
            return "\(t.script) · \(t.romanization)"
        case .speak(let item), .flashcard(let item):
            return "\(item.script) · \(item.romanization)"
        case .typing(let q):
            if let r = q.solutionRomanization, r.lowercased() != q.solution.lowercased() { return "\(q.solution) · \(r)" }
            return q.solution
        case .dialogue(let q):
            let l = q.options[q.correctIndex]
            return "\(l.script) · \(l.meaning)"
        case .trace(let c):
            return "\(c.character) · \(c.sound)"
        }
    }
}

struct FeedbackBar: View {
    var correct: Bool
    var solution: String
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: correct ? "checkmark.circle.fill" : "heart.circle.fill")
                    .font(.title)
                Text(correct ? "Richtig!" : "Fast! Richtig wäre:")
                    .font(.duettHeadline)
            }
            .foregroundStyle(correct ? Theme.success : Theme.coral)
            if !correct {
                Text(solution).font(.duettBody).foregroundStyle(Theme.ink)
            }
            Button("Weiter", action: onContinue)
                .buttonStyle(.duett(correct ? .success : .primary))
                .accessibilityIdentifier("feedback.continue")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((correct ? Theme.success : Theme.coral).opacity(0.12))
        .background(Theme.card)
    }
}

struct SessionSummaryView: View {
    var kind: SessionKind
    var outcome: SessionOutcome?
    var correct: Int
    var total: Int
    var onClose: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 22) {
                    AvatarView(style: model.myAvatar, size: 120, mood: .cheering, bounce: true)
                        .padding(.top, 24)
                    Text(headline).font(.duettTitle).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                    HStack(spacing: 12) {
                        summaryTile(symbol: "star.fill", value: "+\(outcome?.xpEarned ?? 0)", label: "XP", tint: Theme.sunset)
                        summaryTile(symbol: "target", value: "\(Int((total == 0 ? 1 : Double(correct) / Double(total)) * 100)) %",
                                    label: "Treffer", tint: Theme.lagoon)
                        summaryTile(symbol: "flame.fill", value: "\(outcome?.streak ?? model.progress.streak)",
                                    label: "Serie", tint: Theme.coral)
                    }
                    if let o = outcome, o.leveledUp {
                        Label("Level \(o.levelAfter) erreicht!", systemImage: "arrow.up.circle.fill")
                            .font(.duettHeadline).foregroundStyle(Theme.orchid)
                    }
                    if outcome?.dailyGoalReached == true {
                        Label("Tagesziel geschafft!", systemImage: "checkmark.seal.fill")
                            .font(.duettHeadline).foregroundStyle(Theme.success)
                    }
                    ForEach(outcome?.newAchievements ?? [], id: \.self) { title in
                        Label("Neuer Erfolg: \(title)", systemImage: "rosette")
                            .font(.duettBody).foregroundStyle(Theme.ink)
                            .padding(12).frame(maxWidth: .infinity).background(Theme.sunset.opacity(0.15), in: Capsule())
                    }
                    if case .duel = kind {
                        Text("Dein Ergebnis ist gespeichert. Sobald dein Partner gespielt hat, seht ihr den Vergleich.")
                            .font(.duettBody).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
                    }
                }
            }
            if (outcome?.leveledUp ?? false) || correct == total {
                ConfettiView()
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button("Fertig", action: onClose)
                .buttonStyle(.duett())
                .accessibilityIdentifier("summary.done")
        }
    }

    private var headline: String {
        switch kind {
        case .couch: String(localized: "Schöne Runde zu zweit! 🛋️")
        case .duel: String(localized: "Duell gespielt! ⚡️")
        case .review: String(localized: "Aufgefrischt! 🌿")
        case .lesson: correct == total ? String(localized: "Fehlerfrei! 🎉") : String(localized: "Lektion geschafft! 🌅")
        case .checkpoint(let level):
            Double(correct) / Double(max(1, total)) >= ProgressStore.passRate
                ? String(localized: "\(level) bestanden! 🏅") : String(localized: "Noch nicht ganz – \(Int(ProgressStore.passRate * 100)) % brauchst du.")
        case .placement: String(localized: "Einstufung abgeschlossen 🧭")
        }
    }

    private func summaryTile(symbol: String, value: String, label: LocalizedStringKey, tint: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint).font(.title2)
            Text(value).font(.duettHeadline).foregroundStyle(Theme.ink).monospacedDigit()
            Text(label).font(.duettCaption).foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .duettCard(padding: 14)
    }
}
