import DuettContent
import DuettCore
import SwiftUI

// MARK: - Eintippen, Diktat, Übersetzen

struct TypingExerciseView: View {
    let question: TypingQuestion
    let kind: ExerciseKind
    var revealed: Bool
    var onAnswer: (Bool) -> Void
    @Environment(AppModel.self) private var model
    @State private var input = ""
    @State private var result: AnswerCheck.Result?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(question.instruction).font(.duettHeadline).foregroundStyle(Theme.ink)
            VStack(spacing: 10) {
                if let speak = question.speakText {
                    Image(systemName: "ear.fill").font(.system(size: 44)).foregroundStyle(Theme.lagoon)
                    HStack {
                        SpeakButton(text: speak, audio: question.audioID, itemID: question.itemID)
                        SpeakButton(text: speak, audio: question.audioID, itemID: question.itemID, slow: true)
                    }
                }
                if !question.prompt.isEmpty {
                    Text(question.prompt)
                        .font(.system(size: 26, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                }
                if let sub = question.promptSubtitle, revealed || question.speakText == nil {
                    Text(sub).font(.duettBody).foregroundStyle(Theme.inkSoft)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 130)
            .duettCard()

            TextField(placeholder, text: $input, axis: .vertical)
                .font(Theme.thai(22, weight: .medium))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .lineLimit(1...4)
                .padding(16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner))
                .overlay(RoundedRectangle(cornerRadius: Theme.smallCorner).strokeBorder(borderColor, lineWidth: 2))
                .focused($focused)
                .disabled(revealed)
                .submitLabel(.done)
                .onSubmit(check)
                .accessibilityIdentifier("typing.field")
            Text(hint).font(.duettCaption).foregroundStyle(Theme.inkSoft)
            if result == .almost {
                Label("Fast perfekt – kleiner Tippfehler.", systemImage: "pencil.and.outline")
                    .font(.duettCaption).foregroundStyle(Theme.sunset)
            }
            Spacer(minLength: 0)
            if !revealed {
                Button("Prüfen", action: check)
                    .buttonStyle(.duett())
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("typing.check")
            }
        }
        .onAppear {
            focused = true
            if let speak = question.speakText { model.speech.speak(speak, audioName: question.audioID, itemID: question.itemID) }
        }
    }

    private var placeholder: String {
        model.pack.manifest.language == "en" ? String(localized: "Antwort eingeben")
                                              : String(localized: "In Schrift oder Umschrift eingeben")
    }

    private var hint: String {
        switch model.pack.manifest.language {
        case "th": String(localized: "Thai-Schrift oder Umschrift – Tonzeichen sind beim Tippen freiwillig.")
        case "zh": String(localized: "Hanzi oder Pinyin – Tonzeichen und Leerzeichen sind freiwillig.")
        case "ru": String(localized: "Kyrillisch oder Umschrift (z. B. spasibo).")
        default: String(localized: "Groß-/Kleinschreibung und Satzzeichen sind egal.")
        }
    }

    private var borderColor: Color {
        switch result {
        case .correct?, .almost?: Theme.success
        case .wrong?: Theme.danger
        case nil: Theme.sandDeep
        }
    }

    private func check() {
        guard result == nil, !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let r = AnswerCheck.check(input, answers: question.answers)
        result = r
        focused = false
        if r == .wrong { Feedback.error() } else { Feedback.success() }
        onAnswer(r != .wrong)
    }
}

// MARK: - Dialog

struct DialogueExerciseView: View {
    let question: DialogueQuestion
    var showRomanization: Bool
    var revealed: Bool
    var onAnswer: (Bool) -> Void
    @Environment(AppModel.self) private var model
    @State private var selected: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(question.title).font(.duettHeadline).foregroundStyle(Theme.ink)
                Text(question.setting).font(.duettCaption).foregroundStyle(Theme.inkSoft)
            }
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Array(question.context.suffix(4).enumerated()), id: \.offset) { _, line in
                        bubble(line)
                    }
                }
            }
            .frame(maxHeight: 260)
            Text("Was antwortest du?").font(.duettHeadline).foregroundStyle(Theme.coral)
            ForEach(Array(question.options.enumerated()), id: \.offset) { i, line in
                Button {
                    guard selected == nil, !revealed else { return }
                    selected = i
                    let ok = i == question.correctIndex
                    if ok { Feedback.success() } else { Feedback.error() }
                    model.speech.speak(line.script)
                    onAnswer(ok)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.script).font(Theme.thai(20)).foregroundStyle(Theme.ink)
                        if showRomanization, line.romanization.lowercased() != line.script.lowercased() {
                            Text(line.romanization).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                        }
                        if revealed { Text(line.meaning).font(.duettCaption).foregroundStyle(Theme.inkSoft) }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(state(i).fill, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(state(i).stroke, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("option.\(i)")
            }
            Spacer(minLength: 0)
        }
    }

    private func state(_ i: Int) -> OptionState {
        guard revealed else { return selected == i ? .selected : .idle }
        if i == question.correctIndex { return .correct }
        return selected == i ? .wrong : .idle
    }

    private func bubble(_ line: DialogueLine) -> some View {
        let isPartner = line.role == .a
        return HStack {
            if !isPartner { Spacer(minLength: 40) }
            VStack(alignment: .leading, spacing: 2) {
                Text(line.script).font(Theme.thai(18)).foregroundStyle(Theme.ink)
                if showRomanization, line.romanization.lowercased() != line.script.lowercased() {
                    Text(line.romanization).font(.caption).foregroundStyle(Theme.inkSoft)
                }
                Text(line.meaning).font(.caption).foregroundStyle(Theme.inkSoft)
            }
            .padding(12)
            .background((isPartner ? Theme.lagoon : Theme.coral).opacity(0.14), in: RoundedRectangle(cornerRadius: 16))
            .onTapGesture { model.speech.speak(line.script) }
            if isPartner { Spacer(minLength: 40) }
        }
    }
}

// MARK: - Nachzeichnen

struct TraceExerciseView: View {
    let character: ScriptCharacter
    var onDone: () -> Void
    @Environment(AppModel.self) private var model
    @State private var strokes: [[CGPoint]] = []
    @State private var current: [CGPoint] = []

    var body: some View {
        VStack(spacing: 18) {
            Text("Zeichne nach").font(.duettCaption).foregroundStyle(Theme.inkSoft).textCase(.uppercase)
            VStack(spacing: 4) {
                Text(character.name).font(.duettHeadline).foregroundStyle(Theme.ink)
                Text("Laut: \(character.sound)").font(.duettBody).foregroundStyle(Theme.coral)
                Text(character.hint).font(.duettCaption).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            }
            ZStack {
                RoundedRectangle(cornerRadius: Theme.corner).fill(Theme.card)
                Text(character.character)
                    .font(.system(size: 190, weight: .regular))
                    .foregroundStyle(Theme.inkSoft.opacity(0.18))
                    .minimumScaleFactor(0.3)
                Canvas { context, _ in
                    for stroke in strokes + [current] where stroke.count > 1 {
                        var path = Path()
                        path.addLines(stroke)
                        context.stroke(path, with: .color(Theme.coral),
                                       style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                    }
                }
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { current.append($0.location) }
                    .onEnded { _ in
                        strokes.append(current)
                        current = []
                    })
            }
            .frame(height: 280)
            .accessibilityLabel(Text("Zeichenfläche für \(character.character)"))
            HStack(spacing: 12) {
                Button("Löschen") { strokes = [] }
                    .buttonStyle(.duett(.quiet))
                SpeakButton(text: character.character)
            }
            Spacer(minLength: 0)
            Button("Weiter", action: onDone)
                .buttonStyle(.duett())
                .accessibilityIdentifier("trace.next")
        }
    }
}
