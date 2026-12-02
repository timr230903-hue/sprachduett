import DuettContent
import DuettCore
import SwiftUI

/// Schreiben zu zweit: Aufgabe wählen, Text schreiben, der Partner korrigiert (wie eine kleine Community-Korrektur).
struct WritingHubView: View {
    @Environment(AppModel.self) private var model
    @State private var composing: WritingPrompt?
    @State private var reviewing: WritingRecord?

    var body: some View {
        let mine = model.couple.writings.filter { $0.authorID == model.couple.myID }
        let theirs = model.couple.writings.filter { $0.authorID != model.couple.myID }
        List {
            Section {
                Text("Schreib kurze Texte in \(model.pack.manifest.languageName). Dein Partner verbessert sie, und du korrigierst seine. So übt ihr Schreiben – und lernt aus den Fehlern des anderen.")
                    .font(.duettBody).foregroundStyle(Theme.inkSoft)
            }
            Section("Aufgaben") {
                ForEach(model.pack.writingPrompts) { prompt in
                    Button { composing = prompt } label: {
                        HStack(spacing: 12) {
                            Text(prompt.level).font(.duettCaption.weight(.bold)).foregroundStyle(.white)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Theme.lagoon, in: Capsule())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(prompt.title).font(.duettHeadline).foregroundStyle(Theme.ink)
                                Text(prompt.prompt).font(.duettCaption).foregroundStyle(Theme.inkSoft).lineLimit(2)
                            }
                        }
                    }
                    .accessibilityIdentifier("writing.prompt.\(prompt.id)")
                }
            }
            if !theirs.isEmpty {
                Section("Zum Korrigieren") {
                    ForEach(theirs) { w in
                        Button { reviewing = w } label: {
                            WritingRow(writing: w, prompt: prompt(w), feedback: model.couple.snapshot.feedback(for: w.id))
                        }
                    }
                }
            }
            Section("Deine Texte") {
                if mine.isEmpty {
                    Text("Noch keine Texte. Wähle oben eine Aufgabe.").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                ForEach(mine) { w in
                    NavigationLink {
                        WritingDetailView(writing: w, prompt: prompt(w), feedback: model.couple.snapshot.feedback(for: w.id))
                    } label: {
                        WritingRow(writing: w, prompt: prompt(w), feedback: model.couple.snapshot.feedback(for: w.id))
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Schreiben zu zweit")
        .refreshable { await model.afterActivity() }
        .sheet(item: $composing) { p in ComposeWritingView(prompt: p).environment(model) }
        .sheet(item: $reviewing) { w in ReviewWritingView(writing: w, prompt: prompt(w)).environment(model) }
    }

    private func prompt(_ w: WritingRecord) -> WritingPrompt? {
        model.pack.writingPrompts.first { $0.id == w.promptID }
    }
}

struct WritingRow: View {
    let writing: WritingRecord
    let prompt: WritingPrompt?
    let feedback: WritingFeedbackRecord?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(prompt?.title ?? "Text").font(.duettHeadline).foregroundStyle(Theme.ink)
                Spacer()
                if let feedback {
                    Text(String(repeating: "★", count: feedback.stars)).foregroundStyle(Theme.sunset)
                } else {
                    Text("wartet auf Korrektur").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
            }
            Text(writing.text).font(.duettBody).foregroundStyle(Theme.inkSoft).lineLimit(2)
        }
    }
}

struct WritingDetailView: View {
    let writing: WritingRecord
    let prompt: WritingPrompt?
    let feedback: WritingFeedbackRecord?
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(prompt?.prompt ?? "").font(.duettBody).foregroundStyle(Theme.inkSoft)
                SectionHeader(title: "Dein Text", symbol: "pencil")
                Text(writing.text).font(Theme.thai(20, weight: .regular)).foregroundStyle(Theme.ink).duettCard()
                if let feedback {
                    SectionHeader(title: "Korrektur", symbol: "checkmark.bubble.fill")
                    Text(String(repeating: "★", count: feedback.stars) + String(repeating: "☆", count: max(0, 5 - feedback.stars)))
                        .font(.title2).foregroundStyle(Theme.sunset)
                    if feedback.correctedText != writing.text {
                        Text(feedback.correctedText).font(Theme.thai(20, weight: .regular)).foregroundStyle(Theme.success).duettCard()
                        Button { model.speech.speak(feedback.correctedText) } label: {
                            Label("Korrigierte Version anhören", systemImage: "speaker.wave.2.fill")
                        }
                    }
                    if !feedback.comment.isEmpty {
                        Text("„\(feedback.comment)“").font(.duettBody).italic().foregroundStyle(Theme.ink)
                    }
                } else {
                    Label("Dein Partner hat den Text noch nicht korrigiert.", systemImage: "hourglass")
                        .font(.duettBody).foregroundStyle(Theme.inkSoft)
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle(prompt?.title ?? "Text")
    }
}

struct ComposeWritingView: View {
    let prompt: WritingPrompt
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text(prompt.prompt).font(.duettBody).foregroundStyle(Theme.ink)
                if !prompt.hints.isEmpty {
                    Text("Ideen: " + prompt.hints.joined(separator: " · ")).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                TextEditor(text: $text)
                    .font(Theme.thai(20, weight: .regular))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner))
                    .accessibilityIdentifier("writing.editor")
                Text("Tipp: Stell die Tastatur auf \(model.pack.manifest.languageName) um (Globus-Taste).")
                    .font(.duettCaption).foregroundStyle(Theme.inkSoft)
            }
            .padding(20)
            .screenBackground()
            .navigationTitle(prompt.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Senden") {
                        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        Task {
                            await model.couple.submitWriting(promptID: prompt.id, text: t)
                            model.progress.addXP(XPRules.storyScene, seconds: 180)
                            model.progress.save()
                            Feedback.success()
                            await model.afterActivity()
                        }
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).count < 3)
                    .accessibilityIdentifier("writing.send")
                }
            }
        }
    }
}

struct ReviewWritingView: View {
    let writing: WritingRecord
    let prompt: WritingPrompt?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var corrected = ""
    @State private var comment = ""
    @State private var stars = 4

    var body: some View {
        NavigationStack {
            Form {
                Section("Aufgabe") { Text(prompt?.prompt ?? "").font(.duettBody) }
                Section("Text von \(model.couple.partner?.displayName ?? "")") {
                    Text(writing.text).font(Theme.thai(19, weight: .regular))
                }
                Section("Deine Korrektur") {
                    TextEditor(text: $corrected).font(Theme.thai(19, weight: .regular)).frame(minHeight: 120)
                    Stepper("Sterne: " + String(repeating: "★", count: stars), value: $stars, in: 1...5)
                    TextField("Kommentar (z. B. was schon toll ist)", text: $comment, axis: .vertical)
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Korrigieren")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Senden") {
                        Task {
                            await model.couple.submitFeedback(for: writing, stars: stars, correctedText: corrected,
                                                              comment: comment)
                            model.progress.addXP(XPRules.storyScene, seconds: 120)
                            model.progress.save()
                            Feedback.success()
                        }
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let existing = model.couple.snapshot.feedback(for: writing.id) {
                    corrected = existing.correctedText
                    comment = existing.comment
                    stars = existing.stars
                } else {
                    corrected = writing.text
                }
            }
        }
    }
}
