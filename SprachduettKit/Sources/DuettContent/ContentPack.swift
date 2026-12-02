import Foundation

/// Ein geladenes, unveränderliches Content-Pack mit Nachschlage-Tabellen.
public struct ContentPack: Sendable {
    public static let supportedSchemaVersion = 1

    public let manifest: PackManifest
    public let words: [Word]
    public let sentences: [Sentence]
    public let units: [Unit]
    public let chapters: [StoryChapter]
    public let toneCatalog: ToneCatalog?
    public let characters: [ScriptCharacter]
    public let writingPrompts: [WritingPrompt]

    private let wordIndex: [String: Word]
    private let sentenceIndex: [String: Sentence]
    private let lessonIndex: [String: Lesson]
    private let unitOfLesson: [String: String]

    public init(manifest: PackManifest, words: [Word], sentences: [Sentence], units: [Unit],
                chapters: [StoryChapter], toneCatalog: ToneCatalog?, characters: [ScriptCharacter],
                writingPrompts: [WritingPrompt] = []) {
        self.writingPrompts = writingPrompts
        self.manifest = manifest
        self.words = words
        self.sentences = sentences
        self.units = units.sorted { $0.order < $1.order }
        self.chapters = chapters.sorted { $0.order < $1.order }
        self.toneCatalog = toneCatalog
        self.characters = characters
        self.wordIndex = Dictionary(words.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.sentenceIndex = Dictionary(sentences.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var lessons: [String: Lesson] = [:]
        var owners: [String: String] = [:]
        for unit in units {
            for lesson in unit.lessons {
                lessons[lesson.id] = lesson
                owners[lesson.id] = unit.id
            }
        }
        self.lessonIndex = lessons
        self.unitOfLesson = owners
    }

    public func word(_ id: String) -> Word? { wordIndex[id] }
    public func sentence(_ id: String) -> Sentence? { sentenceIndex[id] }
    public func lesson(_ id: String) -> Lesson? { lessonIndex[id] }
    public func unit(_ id: String) -> Unit? { units.first { $0.id == id } }
    public func unit(ofLesson id: String) -> Unit? { unitOfLesson[id].flatMap { unit($0) } }
    public func chapter(_ id: String) -> StoryChapter? { chapters.first { $0.id == id } }
    public func character(_ id: String) -> ScriptCharacter? { characters.first { $0.id == id } }

    /// Kurs nach Stufen. A0 (Schrift & Aussprache) ist ein eigener Bereich, der Hauptpfad beginnt bei A1.
    public var levels: [CourseLevel] {
        CourseLevel.order.compactMap { code in
            let u = units.filter { $0.cefr == code }
            return u.isEmpty ? nil : CourseLevel(code: code, units: u)
        }
    }

    /// Lektionen des Hauptpfads (ohne Schrift-Kurs) in Reihenfolge.
    public var pathLessons: [Lesson] { units.filter { !$0.isScriptCourse }.flatMap(\.lessons) }
    public var scriptLessons: [Lesson] { units.filter(\.isScriptCourse).flatMap(\.lessons) }

    public func level(ofLesson id: String) -> String? { unit(ofLesson: id)?.cefr }

    /// Alle Lektionen in Pfad-Reihenfolge.
    public var allLessons: [Lesson] { units.flatMap(\.lessons) }

    /// Lernbare Einheit (Wort oder Satz) über die ID.
    public func item(_ id: String) -> LearnItem? {
        if let w = wordIndex[id] { return .word(w) }
        if let s = sentenceIndex[id] { return .sentence(s) }
        return nil
    }
}

/// Wort oder Satz, gemeinsam für Karten, SRS und Übungen.
public enum LearnItem: Sendable, Hashable, Identifiable {
    case word(Word)
    case sentence(Sentence)

    public var id: String {
        switch self {
        case .word(let w): w.id
        case .sentence(let s): s.id
        }
    }
    public var script: String {
        switch self {
        case .word(let w): w.script
        case .sentence(let s): s.script
        }
    }
    public var romanization: String {
        switch self {
        case .word(let w): w.romanization
        case .sentence(let s): s.romanization
        }
    }
    public var meaning: String {
        switch self {
        case .word(let w): w.meaning
        case .sentence(let s): s.meaning
        }
    }
    public var tones: [Tone] {
        switch self {
        case .word(let w): w.tones
        case .sentence: []
        }
    }
    public var audio: String? {
        switch self {
        case .word(let w): w.audio
        case .sentence(let s): s.audio
        }
    }
    public var note: String? {
        switch self {
        case .word(let w): w.note
        case .sentence(let s): s.note
        }
    }
}

// MARK: - Laden

public enum ContentError: Error, Equatable, CustomStringConvertible {
    case missingFile(String)
    case unsupportedSchema(Int)
    case unknownPack(String)

    public var description: String {
        switch self {
        case .missingFile(let f): "Content-Datei fehlt: \(f)"
        case .unsupportedSchema(let v): "Content-Schema \(v) wird nicht unterstützt"
        case .unknownPack(let id): "Unbekanntes Content-Pack: \(id)"
        }
    }
}

public enum ContentLoader {
    /// Lädt den Index aus dem Content-Wurzelordner (`…/Content`).
    public static func index(at root: URL) throws -> ContentIndex {
        try decode(ContentIndex.self, root.appendingPathComponent("index.json"))
    }

    /// Lädt ein Pack über seine ID (Default: `defaultPack` aus dem Index).
    public static func load(root: URL, packID: String? = nil) throws -> ContentPack {
        let idx = try index(at: root)
        let id = packID ?? idx.defaultPack
        guard let entry = idx.packs.first(where: { $0.id == id }) else { throw ContentError.unknownPack(id) }
        return try loadPack(at: root.appendingPathComponent(entry.path, isDirectory: true))
    }

    public static func loadPack(at folder: URL) throws -> ContentPack {
        let manifest = try decode(PackManifest.self, folder.appendingPathComponent("manifest.json"))
        guard manifest.schemaVersion <= ContentPack.supportedSchemaVersion else {
            throw ContentError.unsupportedSchema(manifest.schemaVersion)
        }
        let f = manifest.files
        let words = try decode(WordsFile.self, folder.appendingPathComponent(f.words)).words
        let sentences = try decode(SentencesFile.self, folder.appendingPathComponent(f.sentences)).sentences
        let units = try decode(UnitsFile.self, folder.appendingPathComponent(f.units)).units
        let chapters = try decode(StoryFile.self, folder.appendingPathComponent(f.story)).chapters
        var tones: ToneCatalog?
        if let t = f.tones {
            let file = try decode(TonesFile.self, folder.appendingPathComponent(t))
            tones = ToneCatalog(tones: file.tones, minimalPairs: file.minimalPairs)
        }
        var chars: [ScriptCharacter] = []
        if let s = f.script {
            chars = try decode(ScriptFile.self, folder.appendingPathComponent(s)).characters
        }
        var prompts: [WritingPrompt] = []
        if let w = f.writing {
            prompts = try decode(WritingFile.self, folder.appendingPathComponent(w)).prompts
        }
        return ContentPack(manifest: manifest, words: words, sentences: sentences, units: units,
                           chapters: chapters, toneCatalog: tones, characters: chars, writingPrompts: prompts)
    }

    static func decode<T: Decodable>(_ type: T.Type, _ url: URL) throws -> T {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw ContentError.missingFile(url.lastPathComponent)
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(T.self, from: data)
    }
}

/// GER-Stufe mit ihren Einheiten.
public struct CourseLevel: Sendable, Hashable, Identifiable {
    public static let order = ["A0", "A1", "A2", "B1", "B2", "C1"]

    public var code: String
    public var units: [Unit]
    public var id: String { code }

    public var title: String {
        switch code {
        case "A0": "Schrift & Aussprache"
        case "A1": "A1 · Einstieg"
        case "A2": "A2 · Grundlagen"
        case "B1": "B1 · Mittelstufe"
        case "B2": "B2 · Fließend werden"
        default: "C1 · Fortgeschritten"
        }
    }

    public var goal: String {
        switch code {
        case "A0": "Ich kann die Schrift lesen und die Laute aussprechen."
        case "A1": "Ich kann mich vorstellen und einfache Alltagssätze verstehen und sagen."
        case "A2": "Ich kann über Vergangenes und Pläne sprechen, einkaufen, mich verabreden."
        case "B1": "Ich kann erzählen, meine Meinung sagen und längere Texte verstehen."
        case "B2": "Ich kann mich spontan und fließend unterhalten."
        default: "Ich kann mich in fast allen Situationen sicher ausdrücken."
        }
    }

    public var lessons: [Lesson] { units.flatMap(\.lessons) }

    /// ID des Abschlusstests einer Stufe (wird wie eine Lektion gespeichert).
    public var checkpointID: String { "checkpoint-\(code)" }

    public static func checkpointID(_ code: String) -> String { "checkpoint-\(code)" }
}
