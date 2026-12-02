import DuettContent
import DuettCore
import SwiftUI

// MARK: - Vokabelkarte

struct FlashcardView: View {
    let item: LearnItem
    var showRomanization: Bool
    var onDone: () -> Void
    @Environment(AppModel.self) private var model
    @State private var flipped = false

    var body: some View {
        VStack(spacing: 24) {
            Text("Neues Wort").font(.duettCaption).foregroundStyle(Theme.inkSoft).textCase(.uppercase)
            Button {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { flipped.toggle() }
                Feedback.tap()
            } label: {
                ZStack {
                    VStack(spacing: 14) {
                        ThaiText(script: item.script, romanization: item.romanization, size: 46, showRomanization: showRomanization)
                        if model.pack.manifest.hasTones { ToneChips(tones: item.tones) }
                        Text("Tippen zum Umdrehen").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    }
                    .opacity(flipped ? 0 : 1)
                    VStack(spacing: 12) {
                        Text(item.meaning).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                        Text(item.script).font(Theme.thai(24)).foregroundStyle(Theme.inkSoft)
                        if let note = item.note {
                            Text(note).font(.duettBody).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
                        }
                    }
                    .opacity(flipped ? 1 : 0)
                    .rotation3DEffect(.degrees(180), axis: (0, 1, 0))
                }
                .frame(maxWidth: .infinity, minHeight: 280)
                .duettCard(padding: 24)
                .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (0, 1, 0))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(flipped ? item.meaning : item.romanization))
            .accessibilityHint(Text("Umdrehen"))
            HStack(spacing: 12) {
                SpeakButton(text: item.script, audio: item.audio, itemID: item.id)
                SpeakButton(text: item.script, audio: item.audio, itemID: item.id, slow: true)
            }
            Spacer()
            Button("Weiter", action: onDone)
                .buttonStyle(.duett())
                .accessibilityIdentifier("flashcard.next")
        }
        .onAppear { model.speech.speak(item.script, audioName: item.audio, itemID: item.id) }
    }
}

struct ToneChips: View {
    var tones: [Tone]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(tones.enumerated()), id: \.offset) { _, tone in
                ToneContourView(contour: tone.defaultContour, tint: tone.tint, lineWidth: 3, animated: false)
                    .frame(width: 26, height: 16)
                    .padding(6)
                    .background(tone.tint.opacity(0.12), in: Capsule())
                    .accessibilityLabel(Text(tone.germanName))
            }
        }
    }
}

struct SpeakButton: View {
    var text: String
    var audio: String?
    var itemID: String?
    var slow = false
    @Environment(AppModel.self) private var model

    var body: some View {
        Button {
            model.speech.speak(text, audioName: audio, itemID: itemID, slow: slow)
            Feedback.tap()
        } label: {
            Label(slow ? "Langsam" : "Anhören", systemImage: slow ? "tortoise.fill" : "speaker.wave.2.fill")
                .font(.duettHeadline)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(Theme.lagoon.opacity(0.15), in: Capsule())
                .foregroundStyle(Theme.lagoon)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Auswahlfragen (Multiple Choice, Hören, Schrift, Töne)

struct ChoiceExerciseView: View {
    let question: ChoiceQuestion
    let kind: ExerciseKind
    var showRomanization: Bool
    var revealed: Bool
    var onAnswer: (Bool) -> Void
    @Environment(AppModel.self) private var model
    @State private var selected: Int?

    var body: some View {
        VStack(spacing: 20) {
            Text(question.instruction)
                .font(.duettHeadline).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            prompt
                .frame(maxWidth: .infinity, minHeight: 150)
                .duettCard()
            VStack(spacing: 12) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { i, option in
                    optionButton(i, option)
                }
            }
            Spacer(minLength: 0)
        }
        .onAppear {
            if let text = question.speakText, question.style == .audio || question.style == .tone {
                model.speech.speak(text, audioName: question.audioID, itemID: question.itemID)
            }
        }
    }

    @ViewBuilder
    private var prompt: some View {
        switch question.style {
        case .meaning:
            VStack(spacing: 6) {
                Text(question.promptText).font(.system(size: 30, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                if let sub = question.promptSubtitle {
                    Text(sub).font(.duettBody).foregroundStyle(Theme.inkSoft)
                }
            }
        case .script:
            VStack(spacing: 10) {
                ThaiText(script: question.promptText, romanization: question.promptSubtitle, size: 44,
                         showRomanization: showRomanization)
                if let text = question.speakText {
                    SpeakButton(text: text, audio: question.audioID, itemID: question.itemID)
                }
            }
        case .audio:
            VStack(spacing: 14) {
                Image(systemName: "waveform.circle.fill").font(.system(size: 64)).foregroundStyle(Theme.lagoon)
                HStack {
                    SpeakButton(text: question.speakText ?? "", audio: question.audioID, itemID: question.itemID)
                    SpeakButton(text: question.speakText ?? "", audio: question.audioID, itemID: question.itemID, slow: true)
                }
            }
        case .tone:
            VStack(spacing: 12) {
                if !question.promptText.isEmpty {
                    Text(question.promptText).font(Theme.thai(40)).foregroundStyle(Theme.ink)
                }
                if revealed, let tone = question.tone {
                    ToneContourView(contour: contour(for: tone), tint: tone.tint)
                        .frame(width: 160, height: 60)
                    Text(tone.germanName).font(.duettCaption).foregroundStyle(tone.tint)
                }
                SpeakButton(text: question.speakText ?? "", audio: question.audioID, itemID: question.itemID)
            }
        }
    }

    private func contour(for tone: Tone) -> [Double] {
        model.pack.toneCatalog?.tones.first(where: { $0.id == tone })?.contour ?? tone.defaultContour
    }

    private func optionButton(_ i: Int, _ option: ChoiceOption) -> some View {
        let isCorrect = i == question.correctIndex
        let state: OptionState = !revealed ? (selected == i ? .selected : .idle)
            : isCorrect ? .correct : (selected == i ? .wrong : .idle)
        return Button {
            guard !revealed, selected == nil else { return }
            selected = i
            if isCorrect { Feedback.success() } else { Feedback.error() }
            onAnswer(isCorrect)
        } label: {
            HStack(spacing: 12) {
                if let tone = option.tone {
                    ToneContourView(contour: tone.defaultContour, tint: tone.tint, lineWidth: 3, animated: false)
                        .frame(width: 36, height: 22)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(option.isThai ? Theme.thai(24) : .duettHeadline)
                        .foregroundStyle(Theme.ink)
                    if let sub = option.subtitle, showRomanization || !option.isThai {
                        Text(sub).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    }
                }
                Spacer()
                if state == .correct { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.success) }
                if state == .wrong { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.danger) }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(state.fill, in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous).strokeBorder(state.stroke, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("option.\(i)")
    }
}

enum OptionState {
    case idle, selected, correct, wrong

    var fill: Color {
        switch self {
        case .idle: Theme.card
        case .selected: Theme.sunset.opacity(0.15)
        case .correct: Theme.success.opacity(0.15)
        case .wrong: Theme.danger.opacity(0.12)
        }
    }

    var stroke: Color {
        switch self {
        case .idle: Theme.sandDeep
        case .selected: Theme.sunset
        case .correct: Theme.success
        case .wrong: Theme.danger
        }
    }
}

// MARK: - Satzbau

struct WordOrderView: View {
    let question: WordOrderQuestion
    var showRomanization: Bool
    var revealed: Bool
    var onAnswer: (Bool) -> Void
    @State private var picked: [Int] = []

    var body: some View {
        VStack(spacing: 20) {
            Text("Bilde den Satz").font(.duettHeadline).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(question.meaning)
                .font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            FlowLayout(spacing: 8) {
                ForEach(picked, id: \.self) { i in
                    tile(i, inAnswer: true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner))
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.sandDeep).frame(height: 2).padding(.horizontal, 12) }
            FlowLayout(spacing: 8) {
                ForEach(question.tiles.indices, id: \.self) { i in
                    tile(i, inAnswer: false).opacity(picked.contains(i) ? 0.25 : 1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            Spacer(minLength: 0)
            if !revealed {
                Button("Prüfen") {
                    let built = picked.map { question.tiles[$0].script }
                    let ok = built == question.solution.map(\.script)
                    if ok { Feedback.success() } else { Feedback.error() }
                    onAnswer(ok)
                }
                .buttonStyle(.duett())
                .disabled(picked.count != question.tiles.count)
                .accessibilityIdentifier("wordorder.check")
            }
        }
    }

    private func tile(_ i: Int, inAnswer: Bool) -> some View {
        let token = question.tiles[i]
        return Button {
            guard !revealed else { return }
            Feedback.tap()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                if inAnswer { picked.removeAll { $0 == i } } else if !picked.contains(i) { picked.append(i) }
            }
        } label: {
            VStack(spacing: 2) {
                Text(token.script).font(Theme.thai(22)).foregroundStyle(Theme.ink)
                if showRomanization {
                    Text(token.romanization).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.sandDeep, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .disabled(!inAnswer && picked.contains(i))
        .accessibilityIdentifier(inAnswer ? "answer.tile.\(i)" : "tile.\(i)")
    }
}

/// Einfaches Fließlayout für Wortkacheln.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Lückentext

struct ClozeView: View {
    let question: ClozeQuestion
    var showRomanization: Bool
    var revealed: Bool
    var onAnswer: (Bool) -> Void
    @State private var selected: Int?

    var body: some View {
        VStack(spacing: 20) {
            Text("Fülle die Lücke").font(.duettHeadline).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 14) {
                FlowLayout(spacing: 6) {
                    ForEach(Array(question.tokens.enumerated()), id: \.offset) { i, token in
                        if i == question.gapIndex {
                            gap
                        } else {
                            VStack(spacing: 2) {
                                Text(token.script).font(Theme.thai(26)).foregroundStyle(Theme.ink)
                                if showRomanization {
                                    Text(token.romanization).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                                }
                            }
                        }
                    }
                }
                Text(question.meaning).font(.duettBody).foregroundStyle(Theme.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .duettCard()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { i, token in
                    Button {
                        guard selected == nil, !revealed else { return }
                        selected = i
                        let ok = i == question.correctIndex
                        if ok { Feedback.success() } else { Feedback.error() }
                        onAnswer(ok)
                    } label: {
                        VStack(spacing: 2) {
                            Text(token.script).font(Theme.thai(22)).foregroundStyle(Theme.ink)
                            if showRomanization {
                                Text(token.romanization).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .background(fill(i), in: RoundedRectangle(cornerRadius: Theme.smallCorner))
                        .overlay(RoundedRectangle(cornerRadius: Theme.smallCorner).strokeBorder(stroke(i), lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("option.\(i)")
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var gap: some View {
        let shown = revealed ? question.options[question.correctIndex] : selected.map { question.options[$0] }
        return Text(shown?.script ?? "＿＿")
            .font(Theme.thai(26))
            .foregroundStyle(revealed ? Theme.success : Theme.coral)
            .padding(.horizontal, 10)
            .background(Theme.sunset.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
    }

    private func fill(_ i: Int) -> Color {
        guard revealed else { return selected == i ? Theme.sunset.opacity(0.15) : Theme.card }
        if i == question.correctIndex { return Theme.success.opacity(0.15) }
        return selected == i ? Theme.danger.opacity(0.12) : Theme.card
    }

    private func stroke(_ i: Int) -> Color {
        guard revealed else { return selected == i ? Theme.sunset : Theme.sandDeep }
        if i == question.correctIndex { return Theme.success }
        return selected == i ? Theme.danger : Theme.sandDeep
    }
}

// MARK: - Nachsprechen

struct SpeakRepeatView: View {
    let item: LearnItem
    var showRomanization: Bool
    var onAnswer: (Bool) -> Void
    var onSkip: () -> Void
    @Environment(AppModel.self) private var model
    @State private var score: Double?

    var body: some View {
        let recognizer = model.recognizer
        VStack(spacing: 22) {
            Text("Sprich nach").font(.duettHeadline).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 12) {
                ThaiText(script: item.script, romanization: item.romanization, size: 36, showRomanization: showRomanization)
                Text(item.meaning).font(.duettBody).foregroundStyle(Theme.inkSoft)
                SpeakButton(text: item.script, audio: item.audio, itemID: item.id)
            }
            .frame(maxWidth: .infinity)
            .duettCard()

            switch recognizer.state {
            case .listening:
                VStack(spacing: 10) {
                    Circle().fill(Theme.coral.opacity(0.25))
                        .frame(width: 90 + CGFloat(recognizer.level) * 60, height: 90 + CGFloat(recognizer.level) * 60)
                        .overlay(Image(systemName: "mic.fill").font(.system(size: 36)).foregroundStyle(Theme.coral))
                        .animation(.easeOut(duration: 0.1), value: recognizer.level)
                    Text(recognizer.transcript.isEmpty ? String(localized: "Ich höre zu …") : recognizer.transcript)
                        .font(Theme.thai(20)).foregroundStyle(Theme.inkSoft)
                    Button("Fertig") { recognizer.finish() }.buttonStyle(.duett(.quiet))
                }
            case .finished(let text):
                VStack(spacing: 8) {
                    Text(text.isEmpty ? String(localized: "Nichts verstanden") : text).font(Theme.thai(22))
                    if let score {
                        Text(score >= 0.6 ? "Super ausgesprochen!" : "Fast – hör noch einmal genau hin.")
                            .font(.duettHeadline).foregroundStyle(score >= 0.6 ? Theme.success : Theme.coral)
                    }
                }
            case .unavailable(let reason):
                Text(reason).font(.duettBody).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            case .idle:
                Button {
                    Task { await recognizer.start() }
                } label: {
                    Image(systemName: "mic.circle.fill").font(.system(size: 84)).foregroundStyle(Theme.coral.gradient)
                }
                .accessibilityLabel(Text("Aufnahme starten"))
            }
            Spacer(minLength: 0)
            Button("Überspringen") {
                recognizer.reset()
                onSkip()
            }
            .buttonStyle(.duett(.quiet))
        }
        .onChange(of: recognizer.state) { _, state in
            if case .finished(let text) = state {
                let s = SpeechScoring.similarity(text, item.script)
                score = s
                let ok = s >= 0.6
                if ok { Feedback.success() } else { Feedback.error() }
                onAnswer(ok)
            }
        }
        .onAppear { recognizer.reset() }
        .onDisappear { recognizer.reset() }
    }
}
