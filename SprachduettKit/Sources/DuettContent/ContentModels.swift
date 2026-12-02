import Foundation

// MARK: - Index & Manifest

/// `Content/index.json`: Liste aller Content-Packs im Bundle.
public struct ContentIndex: Codable, Sendable, Hashable {
    public struct Entry: Codable, Sendable, Hashable, Identifiable {
        public var id: String
        public var path: String
        public var title: String
        public var flag: String
    }
    public var schemaVersion: Int
    public var defaultPack: String
    public var packs: [Entry]
}

/// `Content/<lang>/manifest.json`.
public struct PackManifest: Codable, Sendable, Hashable {
    public struct Files: Codable, Sendable, Hashable {
        public var words: String
        public var sentences: String
        public var units: String
        public var story: String
        public var tones: String?
        public var script: String?
        public var writing: String?
    }
    public var id: String
    public var schemaVersion: Int
    public var version: String
    public var language: String
    public var languageName: String
    public var locale: String
    public var sourceLanguage: String
    public var romanization: String
    /// "thai" (Paiboon) oder "mandarin" (Pinyin). Nil = thai.
    public var toneSystem: String?
    public var hasTones: Bool
    public var hasScript: Bool
    public var scriptName: String?
    public var files: Files
    public var reviewed: Bool
}

// MARK: - Wörter & Sätze

public enum Tone: String, Codable, Sendable, CaseIterable, Hashable {
    // Thai (5 Töne)
    case mid, low, falling, high, rising
    // Mandarin: 1. Ton level, 2. rising, 3. dipping, 4. falling, neutral
    case level, dipping, neutral

    /// Die fünf Thai-Töne.
    public static let thai: [Tone] = [.mid, .low, .falling, .high, .rising]
    /// Die Mandarin-Töne (1–4 und neutral).
    public static let mandarin: [Tone] = [.level, .rising, .dipping, .falling, .neutral]

    /// Deutscher Name (Fallback, wenn das Pack keinen liefert).
    public var germanName: String {
        switch self {
        case .mid: "Mittelton"
        case .low: "Tiefer Ton"
        case .falling: "Fallender Ton"
        case .high: "Hoher Ton"
        case .rising: "Steigender Ton"
        case .level: "Hoher, ebener Ton"
        case .dipping: "Fallend-steigender Ton"
        case .neutral: "Neutraler Ton"
        }
    }
}

public struct Word: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var script: String
    public var romanization: String
    public var tones: [Tone]
    public var meaning: String
    public var category: String
    public var note: String?
    public var audio: String?
    public var reviewed: Bool

    public init(id: String, script: String, romanization: String, tones: [Tone], meaning: String,
                category: String, note: String? = nil, audio: String? = nil, reviewed: Bool = false) {
        self.id = id
        self.script = script
        self.romanization = romanization
        self.tones = tones
        self.meaning = meaning
        self.category = category
        self.note = note
        self.audio = audio
        self.reviewed = reviewed
    }
}

public struct Token: Codable, Sendable, Hashable {
    public var script: String
    public var romanization: String

    public init(script: String, romanization: String) {
        self.script = script
        self.romanization = romanization
    }
}

public struct Sentence: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var script: String
    public var romanization: String
    public var meaning: String
    public var tokens: [Token]
    public var wordIDs: [String]
    public var note: String?
    public var audio: String?
    public var reviewed: Bool

    public init(id: String, script: String, romanization: String, meaning: String, tokens: [Token],
                wordIDs: [String] = [], note: String? = nil, audio: String? = nil, reviewed: Bool = false) {
        self.id = id
        self.script = script
        self.romanization = romanization
        self.meaning = meaning
        self.tokens = tokens
        self.wordIDs = wordIDs
        self.note = note
        self.audio = audio
        self.reviewed = reviewed
    }
}

// MARK: - Einheiten & Lektionen

public enum ExerciseKind: String, Codable, Sendable, CaseIterable, Hashable {
    case flashcard
    case multipleChoice
    case listenSelect
    case wordOrder
    case scriptRecognition
    case toneDiscrimination
    case cloze
    case speakRepeat
    /// Bedeutung sehen, Antwort selbst tippen.
    case typeAnswer
    /// Satz hören und aufschreiben.
    case dictation
    /// Ganzen Satz Deutsch → Zielsprache tippen.
    case translate
    /// Dialog: die passende nächste Zeile wählen.
    case dialogue
    /// Buchstabe/Zeichen ↔ Laut.
    case letterSound
    /// Zeichen nachzeichnen.
    case trace

    public var germanName: String {
        switch self {
        case .flashcard: "Vokabelkarte"
        case .multipleChoice: "Auswahl"
        case .listenSelect: "Hören & Wählen"
        case .wordOrder: "Satzbau"
        case .scriptRecognition: "Schrift erkennen"
        case .toneDiscrimination: "Töne unterscheiden"
        case .cloze: "Lückentext"
        case .speakRepeat: "Nachsprechen"
        case .typeAnswer: "Eintippen"
        case .dictation: "Diktat"
        case .translate: "Übersetzen"
        case .dialogue: "Dialog"
        case .letterSound: "Buchstaben & Laute"
        case .trace: "Nachzeichnen"
        }
    }
}

public struct Lesson: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var title: String
    public var minutes: Int
    public var wordIDs: [String]
    public var sentenceIDs: [String]
    public var exerciseTypes: [ExerciseKind]
    /// Schrift-Kurs: Zeichen dieser Lektion (IDs aus script.json).
    public var characterIDs: [String]?
}

/// Kurze Grammatik- oder Aussprache-Erklärung zu einer Einheit.
public struct Tip: Codable, Sendable, Hashable {
    public struct Example: Codable, Sendable, Hashable {
        public var script: String
        public var romanization: String
        public var meaning: String
    }
    public var title: String
    public var body: String
    public var examples: [Example]
}

public struct DialogueLine: Codable, Sendable, Hashable {
    public var role: StoryRole
    public var script: String
    public var romanization: String
    public var meaning: String
}

public struct Dialogue: Codable, Sendable, Hashable {
    public var title: String
    public var setting: String
    public var lines: [DialogueLine]
}

/// Schreibaufgabe, die der Partner korrigiert.
public struct WritingPrompt: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var level: String
    public var title: String
    public var prompt: String
    public var hints: [String]
}

public struct Unit: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var order: Int
    public var title: String
    public var subtitle: String
    public var icon: String
    public var color: String
    public var lessons: [Lesson]
    /// GER-Stufe: A0 (Schrift & Aussprache), A1, A2, B1, B2, C1. Nil = A1.
    public var level: String?
    /// Lernziel („Ich kann …“).
    public var goal: String?
    public var tip: Tip?
    public var dialogue: Dialogue?

    public var cefr: String { level ?? "A1" }
    public var isScriptCourse: Bool { cefr == "A0" }
}

// MARK: - Töne & Schrift

public struct ToneInfo: Codable, Sendable, Hashable, Identifiable {
    public var id: Tone
    public var name: String
    public var nativeName: String
    public var mark: String
    public var description: String
    /// Normierte Tonhöhe (0 = tief, 1 = hoch) über die Silbendauer.
    public var contour: [Double]
    public var exampleWordIDs: [String]
}

public struct MinimalPair: Codable, Sendable, Hashable, Identifiable {
    public struct Item: Codable, Sendable, Hashable {
        public var script: String
        public var romanization: String
        public var tone: Tone
        public var meaning: String
    }
    public var id: String
    public var items: [Item]
}

public struct ToneCatalog: Codable, Sendable, Hashable {
    public var tones: [ToneInfo]
    public var minimalPairs: [MinimalPair]
}

public struct ScriptCharacter: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var character: String
    public var name: String
    public var kind: String          // consonant | vowel | toneMark
    public var consonantClass: String?
    public var sound: String
    public var hint: String
}

// MARK: - Story

public enum StoryRole: String, Codable, Sendable, Hashable {
    case a = "A"
    case b = "B"

    public var other: StoryRole { self == .a ? .b : .a }
}

public struct StoryOption: Codable, Sendable, Hashable {
    public var script: String
    public var romanization: String
    public var meaning: String
    public var correct: Bool
}

public struct StoryTask: Codable, Sendable, Hashable {
    public var prompt: String
    public var options: [StoryOption]
}

public struct StoryChoice: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var text: String
    public var flag: String
}

public struct StoryVariant: Codable, Sendable, Hashable {
    public var flag: String
    public var narration: String
}

public struct StoryScene: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var role: StoryRole
    public var title: String
    public var narration: String
    public var variants: [StoryVariant]
    public var task: StoryTask
    public var choices: [StoryChoice]
    public var outro: String?
}

public struct StoryUnlock: Codable, Sendable, Hashable {
    public enum Kind: String, Codable, Sendable {
        case start
        case afterChapter
        case weeklyGoal
    }
    public var type: Kind
    public var chapterID: String?
}

public struct StoryChapter: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var order: Int
    public var title: String
    public var location: String
    public var emoji: String
    public var intro: String
    public var unlock: StoryUnlock
    public var scenes: [StoryScene]
    public var reviewed: Bool
}

// MARK: - Datei-Hüllen

struct WordsFile: Codable { var schemaVersion: Int; var words: [Word] }
struct SentencesFile: Codable { var schemaVersion: Int; var sentences: [Sentence] }
struct UnitsFile: Codable { var schemaVersion: Int; var units: [Unit] }
struct StoryFile: Codable { var schemaVersion: Int; var chapters: [StoryChapter] }
struct ScriptFile: Codable { var schemaVersion: Int; var characters: [ScriptCharacter] }
struct WritingFile: Codable { var schemaVersion: Int; var prompts: [WritingPrompt] }
struct TonesFile: Codable { var schemaVersion: Int; var tones: [ToneInfo]; var minimalPairs: [MinimalPair] }
