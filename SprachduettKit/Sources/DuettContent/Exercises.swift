import Foundation

// MARK: - Übungsmodell

public enum PromptStyle: String, Sendable, Hashable, Codable {
    /// Deutsche Bedeutung wird gezeigt, Thai wird gesucht.
    case meaning
    /// Thai-Schrift (mit oder ohne Umschrift) wird gezeigt, Bedeutung wird gesucht.
    case script
    /// Nur Audio, Bedeutung oder Schrift wird gesucht.
    case audio
    /// Audio einer Silbe, der Ton wird gesucht.
    case tone
}

public struct ChoiceOption: Sendable, Hashable {
    public var title: String
    public var subtitle: String?
    public var tone: Tone?
    public var isThai: Bool

    public init(title: String, subtitle: String? = nil, tone: Tone? = nil, isThai: Bool = false) {
        self.title = title
        self.subtitle = subtitle
        self.tone = tone
        self.isThai = isThai
    }
}

public struct ChoiceQuestion: Sendable, Hashable {
    public var instruction: String
    public var style: PromptStyle
    public var promptText: String
    public var promptSubtitle: String?
    /// Thai-Text, der vorgelesen wird (Hören, Ton).
    public var speakText: String?
    public var audioID: String?
    public var options: [ChoiceOption]
    public var correctIndex: Int
    /// Für SRS und Auswertung.
    public var itemID: String?
    public var tone: Tone?
}

public struct WordOrderQuestion: Sendable, Hashable {
    public var meaning: String
    public var sentenceID: String
    /// Kacheln in gemischter Reihenfolge.
    public var tiles: [Token]
    /// Lösung als Texte (gleiche Texte sind austauschbar).
    public var solution: [Token]
    public var speakText: String
}

public struct ClozeQuestion: Sendable, Hashable {
    public var meaning: String
    public var sentenceID: String
    public var tokens: [Token]
    public var gapIndex: Int
    public var options: [Token]
    public var correctIndex: Int
    public var speakText: String
}

/// Freie Eingabe: Antwort tippen (Schrift oder Umschrift werden akzeptiert).
public struct TypingQuestion: Sendable, Hashable {
    public var instruction: String
    public var prompt: String
    public var promptSubtitle: String?
    /// Wird vorgelesen (Diktat).
    public var speakText: String?
    public var audioID: String?
    /// Akzeptierte Antworten (Schrift, Umschrift).
    public var answers: [String]
    /// Musterlösung zur Anzeige.
    public var solution: String
    public var solutionRomanization: String?
    public var itemID: String?
}

public struct DialogueQuestion: Sendable, Hashable {
    public var title: String
    public var setting: String
    /// Bisheriger Verlauf.
    public var context: [DialogueLine]
    public var options: [DialogueLine]
    public var correctIndex: Int
}

public enum ExercisePayload: Sendable, Hashable {
    case flashcard(LearnItem)
    case choice(ChoiceQuestion)
    case wordOrder(WordOrderQuestion)
    case cloze(ClozeQuestion)
    case speak(LearnItem)
    case typing(TypingQuestion)
    case dialogue(DialogueQuestion)
    case trace(ScriptCharacter)
}

public struct Exercise: Sendable, Hashable, Identifiable {
    public var id: String
    public var kind: ExerciseKind
    public var payload: ExercisePayload

    /// ID des gelernten Elements (Wort/Satz) für SRS, falls vorhanden.
    public var itemID: String? {
        switch payload {
        case .flashcard(let item), .speak(let item): item.id
        case .choice(let q): q.itemID
        case .wordOrder(let q): q.sentenceID
        case .cloze(let q): q.sentenceID
        case .typing(let q): q.itemID
        case .dialogue, .trace: nil
        }
    }

    /// Zählt für Punkte (Karteikarten und Nachzeichnen zum Kennenlernen nicht).
    public var isScored: Bool { kind != .flashcard && kind != .trace }
}

// MARK: - Generator

/// Baut Übungen deterministisch aus einem Content-Pack.
public struct ExerciseGenerator: Sendable {
    public let pack: ContentPack

    public init(pack: ContentPack) {
        self.pack = pack
    }

    /// Übungen für eine Lektion (Ziel: 3–5 Minuten, ca. 12–16 Schritte).
    public func lesson(_ lesson: Lesson, seed: UInt64, speechAvailable: Bool) -> [Exercise] {
        var rng = SeededRandom(seed: seed ^ SeededRandom.seed(from: lesson.id))
        let words = lesson.wordIDs.compactMap(pack.word)
        let sentences = lesson.sentenceIDs.compactMap(pack.sentence)
        let allowed = Set(lesson.exerciseTypes)
        var result: [Exercise] = []

        // Schrift-Kurs: Zeichen nachzeichnen und Laute zuordnen.
        if let ids = lesson.characterIDs, !ids.isEmpty {
            return scriptLesson(ids.compactMap(pack.character), allowed: allowed, rng: &rng)
        }

        // 1. Neue Wörter vorstellen.
        if allowed.contains(.flashcard) {
            for w in words { result.append(make(.flashcard, .flashcard(.word(w)), &rng)) }
        }

        // 2. Wortübungen im Wechsel.
        let wordKinds: [ExerciseKind] = [.multipleChoice, .listenSelect, .scriptRecognition, .toneDiscrimination]
            .filter { allowed.contains($0) }
            .filter { $0 != .toneDiscrimination || pack.manifest.hasTones }
            .filter { $0 != .scriptRecognition || pack.manifest.hasScript }
        var practice: [Exercise] = []
        if !wordKinds.isEmpty {
            for (i, w) in words.seededShuffle(&rng).enumerated() {
                let kind = wordKinds[i % wordKinds.count]
                if let ex = wordExercise(kind, word: w, reverse: i % 2 == 1, rng: &rng) {
                    practice.append(ex)
                }
            }
            // zweite Runde mit anderer Art für die Hälfte der Wörter
            for (i, w) in words.seededShuffle(&rng).prefix(max(2, words.count / 2)).enumerated() {
                let kind = wordKinds[(i + 1) % wordKinds.count]
                if let ex = wordExercise(kind, word: w, reverse: i % 2 == 0, rng: &rng) {
                    practice.append(ex)
                }
            }
        }

        // 2b. Selbst schreiben.
        if allowed.contains(.typeAnswer) {
            for w in words.seededShuffle(&rng).prefix(2) {
                practice.append(typeAnswer(w, rng: &rng))
            }
        }

        // 3. Satzübungen.
        if allowed.contains(.dictation), let s = sentences.last {
            practice.append(dictation(s, rng: &rng))
        }
        if allowed.contains(.translate), let s = sentences.first {
            practice.append(translate(s, rng: &rng))
        }
        for (i, s) in sentences.enumerated() {
            if allowed.contains(.wordOrder), i % 2 == 0 || !allowed.contains(.cloze),
               let ex = wordOrder(s, rng: &rng) {
                practice.append(ex)
            } else if allowed.contains(.cloze), let ex = cloze(s, rng: &rng) {
                practice.append(ex)
            }
        }
        result.append(contentsOf: practice.seededShuffle(&rng))

        // 3b. Dialog der Einheit in der letzten Lektion.
        if allowed.contains(.dialogue), let unit = pack.unit(ofLesson: lesson.id), unit.lessons.last?.id == lesson.id,
           let dialogue = unit.dialogue {
            result.append(contentsOf: dialogueExercises(dialogue, rng: &rng))
        }

        // 4. Zum Schluss einmal nachsprechen.
        if speechAvailable, allowed.contains(.speakRepeat) {
            if let s = sentences.first {
                result.append(make(.speakRepeat, .speak(.sentence(s)), &rng))
            } else if let w = words.first {
                result.append(make(.speakRepeat, .speak(.word(w)), &rng))
            }
        }
        return result
    }

    /// Abschlusstest einer Stufe: gemischte Fragen aus allen Lektionen der Stufe, inklusive Schreiben.
    public func checkpoint(level code: String, seed: UInt64, count: Int = 15) -> [Exercise] {
        var rng = SeededRandom(seed: seed ^ SeededRandom.seed(from: code))
        let lessons = pack.units.filter { $0.cefr == code }.flatMap(\.lessons)
        let words = lessons.flatMap(\.wordIDs).uniqued().compactMap(pack.word).seededShuffle(&rng)
        let sentences = lessons.flatMap(\.sentenceIDs).uniqued().compactMap(pack.sentence).seededShuffle(&rng)
        var out: [Exercise] = []
        var wi = 0
        var si = 0
        var step = 0
        let kinds: [ExerciseKind] = [.multipleChoice, .listenSelect, .typeAnswer, .multipleChoice, .wordOrder, .translate]
        while out.count < count, wi < words.count || si < sentences.count, step < count * 6 {
            let kind = kinds[step % kinds.count]
            step += 1
            if kind == .wordOrder || kind == .translate {
                guard si < sentences.count else { continue }
                let s = sentences[si]
                si += 1
                if kind == .translate {
                    out.append(translate(s, rng: &rng))
                } else if let ex = wordOrder(s, rng: &rng) {
                    out.append(ex)
                }
            } else {
                guard wi < words.count else { continue }
                let w = words[wi]
                wi += 1
                if kind == .typeAnswer {
                    out.append(typeAnswer(w, rng: &rng))
                } else if let ex = wordExercise(kind, word: w, reverse: out.count % 2 == 0, rng: &rng) {
                    out.append(ex)
                }
            }
        }
        return out
    }

    public struct PlacementItem: Sendable, Hashable {
        public var level: String
        public var exercise: Exercise
    }

    /// Einstufungstest: je Stufe (ohne A0) einige Fragen, von leicht nach schwer.
    public func placement(seed: UInt64, perLevel: Int = 5) -> [PlacementItem] {
        pack.levels.filter { $0.code != "A0" }.flatMap { level in
            checkpoint(level: level.code, seed: seed, count: perLevel).map { PlacementItem(level: level.code, exercise: $0) }
        }
    }

    /// Wiederholungs-Session aus fälligen Elementen.
    public func review(itemIDs: [String], seed: UInt64) -> [Exercise] {
        var rng = SeededRandom(seed: seed)
        var out: [Exercise] = []
        for (i, id) in itemIDs.enumerated() {
            switch pack.item(id) {
            case .word(let w):
                let kinds: [ExerciseKind] = pack.manifest.hasScript
                    ? [.multipleChoice, .listenSelect, .scriptRecognition, .typeAnswer]
                    : [.multipleChoice, .listenSelect, .typeAnswer]
                let kind = kinds[i % kinds.count]
                if kind == .typeAnswer {
                    out.append(typeAnswer(w, rng: &rng))
                } else if let ex = wordExercise(kind, word: w, reverse: i % 2 == 0, rng: &rng) {
                    out.append(ex)
                }
            case .sentence(let s):
                if i % 3 == 2 {
                    out.append(dictation(s, rng: &rng))
                } else if let ex = (i % 2 == 0 ? wordOrder(s, rng: &rng) : cloze(s, rng: &rng)) ?? wordOrder(s, rng: &rng) {
                    out.append(ex)
                }
            case nil:
                continue
            }
        }
        return out
    }

    /// Identische Duell-Fragen auf beiden Geräten: nur Auswahlfragen, ohne Audio-Pflicht.
    public func duel(lessonIDs: [String], seed: UInt64, count: Int = 10) -> [Exercise] {
        var rng = SeededRandom(seed: seed)
        let pool = lessonIDs.compactMap(pack.lesson).flatMap(\.wordIDs).uniqued().compactMap(pack.word)
        guard !pool.isEmpty else { return [] }
        var chosen = pool.seededShuffle(&rng)
        while chosen.count < count { chosen += pool.seededShuffle(&rng) }
        let kinds: [ExerciseKind] = pack.manifest.hasScript
            ? [.multipleChoice, .scriptRecognition, .multipleChoice, .listenSelect]
            : [.multipleChoice, .listenSelect]
        return chosen.prefix(count).enumerated().compactMap { i, w in
            wordExercise(kinds[i % kinds.count], word: w, reverse: i % 3 == 1, rng: &rng)
        }
    }

    /// Lockere Fragen für den Couch-Modus (ein Gerät, abwechselnd).
    public func couch(lessonIDs: [String], seed: UInt64, count: Int = 12) -> [Exercise] {
        var rng = SeededRandom(seed: seed)
        let lessons = lessonIDs.compactMap(pack.lesson)
        let words = lessons.flatMap(\.wordIDs).uniqued().compactMap(pack.word).seededShuffle(&rng)
        let sentences = lessons.flatMap(\.sentenceIDs).uniqued().compactMap(pack.sentence).seededShuffle(&rng)
        var out: [Exercise] = []
        var wi = 0
        var si = 0
        while out.count < count, wi < words.count || si < sentences.count {
            if out.count % 3 == 2, si < sentences.count {
                if let ex = wordOrder(sentences[si], rng: &rng) { out.append(ex) }
                si += 1
            } else if wi < words.count {
                if let ex = wordExercise(out.count % 2 == 0 ? .multipleChoice : .listenSelect,
                                         word: words[wi], reverse: out.count % 4 == 1, rng: &rng) {
                    out.append(ex)
                }
                wi += 1
            } else {
                si = sentences.count
            }
        }
        return out
    }

    // MARK: Einzelne Übungen

    public func wordExercise(_ kind: ExerciseKind, word w: Word, reverse: Bool, rng: inout SeededRandom) -> Exercise? {
        switch kind {
        case .multipleChoice:
            let distractors = distractorWords(for: w, count: 3, rng: &rng)
            guard distractors.count >= 2 else { return nil }
            if reverse {
                // Deutsch → Thai
                let opts = ([w] + distractors).seededShuffle(&rng)
                return choice(.multipleChoice, ChoiceQuestion(
                    instruction: "Wie sagt man das auf \(pack.manifest.languageName)?",
                    style: .meaning, promptText: w.meaning, promptSubtitle: nil, speakText: nil, audioID: nil,
                    options: opts.map { ChoiceOption(title: $0.script, subtitle: $0.romanization, isThai: true) },
                    correctIndex: opts.firstIndex(of: w) ?? 0, itemID: w.id, tone: nil), &rng)
            }
            let opts = ([w] + distractors).seededShuffle(&rng)
            return choice(.multipleChoice, ChoiceQuestion(
                instruction: "Was bedeutet das?",
                style: .script, promptText: w.script, promptSubtitle: w.romanization, speakText: w.script, audioID: w.audio,
                options: opts.map { ChoiceOption(title: $0.meaning) },
                correctIndex: opts.firstIndex(of: w) ?? 0, itemID: w.id, tone: nil), &rng)

        case .listenSelect:
            let distractors = distractorWords(for: w, count: 3, rng: &rng)
            guard distractors.count >= 2 else { return nil }
            let opts = ([w] + distractors).seededShuffle(&rng)
            let options = reverse
                ? opts.map { ChoiceOption(title: $0.script, subtitle: $0.romanization, isThai: true) }
                : opts.map { ChoiceOption(title: $0.meaning) }
            return choice(.listenSelect, ChoiceQuestion(
                instruction: reverse ? "Welches Wort hörst du?" : "Was hörst du?",
                style: .audio, promptText: "", promptSubtitle: nil, speakText: w.script, audioID: w.audio,
                options: options, correctIndex: opts.firstIndex(of: w) ?? 0, itemID: w.id, tone: nil), &rng)

        case .scriptRecognition:
            let distractors = distractorWords(for: w, count: 3, rng: &rng, preferSimilarScript: true)
            guard distractors.count >= 2 else { return nil }
            let opts = ([w] + distractors).seededShuffle(&rng)
            if reverse {
                // Umschrift → Schrift
                return choice(.scriptRecognition, ChoiceQuestion(
                    instruction: "Welche Schrift passt?",
                    style: .meaning, promptText: w.romanization, promptSubtitle: w.meaning, speakText: nil, audioID: nil,
                    options: opts.map { ChoiceOption(title: $0.script, isThai: true) },
                    correctIndex: opts.firstIndex(of: w) ?? 0, itemID: w.id, tone: nil), &rng)
            }
            // Schrift ohne Umschrift → Bedeutung
            return choice(.scriptRecognition, ChoiceQuestion(
                instruction: "Lies die Schrift: Was heißt das?",
                style: .script, promptText: w.script, promptSubtitle: nil, speakText: nil, audioID: nil,
                options: opts.map { ChoiceOption(title: $0.meaning, subtitle: nil) },
                correctIndex: opts.firstIndex(of: w) ?? 0, itemID: w.id, tone: nil), &rng)

        case .toneDiscrimination:
            return toneExercise(for: w, rng: &rng)

        case .flashcard:
            return make(.flashcard, .flashcard(.word(w)), &rng)
        case .speakRepeat:
            return make(.speakRepeat, .speak(.word(w)), &rng)
        case .typeAnswer:
            return typeAnswer(w, rng: &rng)
        case .wordOrder, .cloze, .dictation, .translate, .dialogue, .letterSound, .trace:
            return nil
        }
    }

    // MARK: Schreiben, Diktat, Dialog, Schrift

    public func typeAnswer(_ w: Word, rng: inout SeededRandom) -> Exercise {
        make(.typeAnswer, .typing(TypingQuestion(
            instruction: "Schreib das auf \(pack.manifest.languageName)", prompt: w.meaning, promptSubtitle: nil,
            speakText: nil, audioID: nil, answers: answers(script: w.script, romanization: w.romanization),
            solution: w.script, solutionRomanization: w.romanization, itemID: w.id)), &rng)
    }

    public func dictation(_ s: Sentence, rng: inout SeededRandom) -> Exercise {
        make(.dictation, .typing(TypingQuestion(
            instruction: "Hör zu und schreib auf, was du hörst", prompt: "", promptSubtitle: s.meaning,
            speakText: s.script, audioID: s.audio, answers: answers(script: s.script, romanization: s.romanization),
            solution: s.script, solutionRomanization: s.romanization, itemID: s.id)), &rng)
    }

    public func translate(_ s: Sentence, rng: inout SeededRandom) -> Exercise {
        make(.translate, .typing(TypingQuestion(
            instruction: "Übersetze den Satz", prompt: s.meaning, promptSubtitle: nil,
            speakText: nil, audioID: nil, answers: answers(script: s.script, romanization: s.romanization),
            solution: s.script, solutionRomanization: s.romanization, itemID: s.id)), &rng)
    }

    private func answers(script: String, romanization: String) -> [String] {
        [script, romanization].uniqued()
    }

    /// Der Lernende spricht die B-Zeilen: Auswahl der passenden nächsten Zeile.
    public func dialogueExercises(_ d: Dialogue, rng: inout SeededRandom) -> [Exercise] {
        var out: [Exercise] = []
        for (i, line) in d.lines.enumerated() where line.role == .b {
            let others = d.lines.filter { $0 != line && $0.role == .b }
            let fill = pack.sentences.seededShuffle(&rng).prefix(3).map {
                DialogueLine(role: .b, script: $0.script, romanization: $0.romanization, meaning: $0.meaning)
            }
            let distractors = (others.seededShuffle(&rng) + fill).filter { $0.script != line.script }.uniqued().prefix(2)
            let options = ([line] + distractors).seededShuffle(&rng)
            out.append(make(.dialogue, .dialogue(DialogueQuestion(
                title: d.title, setting: d.setting, context: Array(d.lines.prefix(i)), options: options,
                correctIndex: options.firstIndex(of: line) ?? 0)), &rng))
        }
        return out
    }

    func scriptLesson(_ chars: [ScriptCharacter], allowed: Set<ExerciseKind>, rng: inout SeededRandom) -> [Exercise] {
        var out: [Exercise] = []
        if allowed.contains(.trace) {
            for c in chars { out.append(make(.trace, .trace(c), &rng)) }
        }
        let pool = pack.characters
        var practice: [Exercise] = []
        for (i, c) in chars.enumerated() {
            let distractors = pool.filter { $0.id != c.id && $0.sound != c.sound && $0.character != c.character }
                .seededShuffle(&rng).prefix(3)
            let opts = ([c] + distractors).seededShuffle(&rng)
            let reverse = i % 2 == 1
            practice.append(make(.letterSound, .choice(ChoiceQuestion(
                instruction: reverse ? "Welches Zeichen passt zum Laut?" : "Wie klingt dieses Zeichen?",
                style: reverse ? .meaning : .script,
                promptText: reverse ? c.sound : c.character,
                promptSubtitle: reverse ? c.hint : nil,
                speakText: nil, audioID: nil,
                options: opts.map { reverse ? ChoiceOption(title: $0.character, isThai: true)
                                            : ChoiceOption(title: $0.sound, subtitle: $0.name) },
                correctIndex: opts.firstIndex(of: c) ?? 0, itemID: nil, tone: nil)), &rng))
            // zweite, umgekehrte Runde für jedes zweite Zeichen
            if i % 2 == 0 {
                let opts2 = ([c] + distractors).seededShuffle(&rng)
                practice.append(make(.letterSound, .choice(ChoiceQuestion(
                    instruction: "Welches Zeichen passt zum Laut?", style: .meaning, promptText: c.sound,
                    promptSubtitle: c.hint, speakText: nil, audioID: nil,
                    options: opts2.map { ChoiceOption(title: $0.character, isThai: true) },
                    correctIndex: opts2.firstIndex(of: c) ?? 0, itemID: nil, tone: nil)), &rng))
            }
        }
        out.append(contentsOf: practice.seededShuffle(&rng))
        return out
    }

    func toneExercise(for w: Word, rng: inout SeededRandom) -> Exercise? {
        let catalog = pack.toneCatalog?.tones ?? []
        let available = catalog.isEmpty ? Tone.thai : catalog.map(\.id)
        if w.tones.count == 1, let tone = w.tones.first, available.contains(tone) {
            let others = available.filter { $0 != tone }.seededShuffle(&rng).prefix(2)
            let tones = ([tone] + others).seededShuffle(&rng)
            let name: (Tone) -> String = { t in catalog.first { $0.id == t }?.name ?? t.germanName }
            return choice(.toneDiscrimination, ChoiceQuestion(
                instruction: "Welchen Ton hörst du?",
                style: .tone, promptText: w.script, promptSubtitle: w.meaning, speakText: w.script, audioID: w.audio,
                options: tones.map { ChoiceOption(title: name($0), tone: $0) },
                correctIndex: tones.firstIndex(of: tone) ?? 0, itemID: w.id, tone: tone), &rng)
        }
        // Mehrsilbig: Minimalpaar aus dem Ton-Katalog.
        guard let pairs = pack.toneCatalog?.minimalPairs, !pairs.isEmpty else { return nil }
        let set = pairs[Int(rng.next() % UInt64(pairs.count))]
        let items = set.items.seededShuffle(&rng)
        guard let target = items.first else { return nil }
        let opts = Array(items.prefix(4)).seededShuffle(&rng)
        return choice(.toneDiscrimination, ChoiceQuestion(
            instruction: "Welches Wort hörst du? Achte auf den Ton.",
            style: .tone, promptText: "", promptSubtitle: nil, speakText: target.script, audioID: nil,
            options: opts.map { ChoiceOption(title: $0.romanization, subtitle: $0.meaning, tone: $0.tone) },
            correctIndex: opts.firstIndex(of: target) ?? 0, itemID: nil, tone: target.tone), &rng)
    }

    public func wordOrder(_ s: Sentence, rng: inout SeededRandom) -> Exercise? {
        guard s.tokens.count >= 2 else { return nil }
        var tiles = s.tokens.seededShuffle(&rng)
        if tiles == s.tokens, tiles.count > 1 { tiles.swapAt(0, tiles.count - 1) }
        return make(.wordOrder, .wordOrder(WordOrderQuestion(
            meaning: s.meaning, sentenceID: s.id, tiles: tiles, solution: s.tokens, speakText: s.script)), &rng)
    }

    public func cloze(_ s: Sentence, rng: inout SeededRandom) -> Exercise? {
        guard s.tokens.count >= 2 else { return nil }
        // Lücke bevorzugt bei einem bedeutungstragenden Token (nicht Höflichkeitspartikel).
        let particles: Set<String> = ["ครับ", "ค่ะ", "คะ", "นะ", "จ้ะ"]
        let candidates = s.tokens.indices.filter { !particles.contains(s.tokens[$0].script) }
        let pool = candidates.isEmpty ? Array(s.tokens.indices) : candidates
        let gap = pool[Int(rng.next() % UInt64(pool.count))]
        let answer = s.tokens[gap]
        var distractors: [Token] = []
        let others = pack.words.filter { $0.script != answer.script }.seededShuffle(&rng)
        for w in others where distractors.count < 3 {
            let t = Token(script: w.script, romanization: w.romanization)
            if !s.tokens.contains(t) { distractors.append(t) }
        }
        let opts = ([answer] + distractors).seededShuffle(&rng)
        return make(.cloze, .cloze(ClozeQuestion(
            meaning: s.meaning, sentenceID: s.id, tokens: s.tokens, gapIndex: gap,
            options: opts, correctIndex: opts.firstIndex(of: answer) ?? 0, speakText: s.script)), &rng)
    }

    // MARK: Hilfen

    private func make(_ kind: ExerciseKind, _ payload: ExercisePayload, _ rng: inout SeededRandom) -> Exercise {
        Exercise(id: "\(kind.rawValue)-\(String(rng.next() % 1_000_000_000, radix: 36))", kind: kind, payload: payload)
    }

    private func choice(_ kind: ExerciseKind, _ q: ChoiceQuestion, _ rng: inout SeededRandom) -> Exercise {
        make(kind, .choice(q), &rng)
    }

    /// Ablenker: zuerst aus derselben Kategorie, dann aus dem ganzen Pack; eindeutige Bedeutung und Schrift.
    func distractorWords(for w: Word, count: Int, rng: inout SeededRandom, preferSimilarScript: Bool = false) -> [Word] {
        let sameCategory = pack.words.filter { $0.category == w.category && $0.id != w.id }.seededShuffle(&rng)
        let rest = pack.words.filter { $0.category != w.category && $0.id != w.id }.seededShuffle(&rng)
        var pool = sameCategory + rest
        if preferSimilarScript {
            let len = w.script.count
            pool.sort { abs($0.script.count - len) < abs($1.script.count - len) }
        }
        var out: [Word] = []
        var meanings: Set<String> = [w.meaning.lowercased()]
        var scripts: Set<String> = [w.script]
        for c in pool where out.count < count {
            let m = c.meaning.lowercased()
            if meanings.contains(m) || scripts.contains(c.script) { continue }
            meanings.insert(m)
            scripts.insert(c.script)
            out.append(c)
        }
        return out
    }
}
