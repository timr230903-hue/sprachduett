import Foundation

/// Hilfen für Paiboon-Umschrift: Töne aus Diakritika ableiten, Vergleiche ohne Tonzeichen.
public enum Romanization {
    /// Silben einer Umschrift (getrennt durch Bindestrich oder Leerzeichen), ohne Satzzeichen.
    public static func syllables(of text: String) -> [String] {
        text.split(whereSeparator: { $0 == "-" || $0 == " " })
            .map { String($0).trimmingCharacters(in: .punctuationCharacters) }
            .filter { s in s.unicodeScalars.contains { CharacterSet.letters.contains($0) } }
    }

    /// Ton je Silbe: ohne Zeichen = mittel, `à` tief, `â` fallend, `á` hoch, `ǎ` steigend.
    /// Mit `system: "mandarin"` (Pinyin): `ā` 1., `á` 2., `ǎ` 3., `à` 4. Ton, ohne Zeichen neutral.
    public static func tones(of text: String, system: String? = nil) -> [Tone] {
        if system == "mandarin" { return syllables(of: text).map(mandarinTone(ofSyllable:)) }
        return syllables(of: text).map(tone(ofSyllable:))
    }

    public static func mandarinTone(ofSyllable syllable: String) -> Tone {
        for s in syllable.decomposedStringWithCanonicalMapping.unicodeScalars {
            switch s.value {
            case 0x0304: return .level
            case 0x0301: return .rising
            case 0x030C: return .dipping
            case 0x0300: return .falling
            default: continue
            }
        }
        return .neutral
    }

    public static func tone(ofSyllable syllable: String) -> Tone {
        let scalars = syllable.decomposedStringWithCanonicalMapping.unicodeScalars
        for s in scalars {
            switch s.value {
            case 0x0300: return .low
            case 0x0302: return .falling
            case 0x0301: return .high
            case 0x030C: return .rising
            default: continue
            }
        }
        return .mid
    }

    /// Kleinbuchstaben ohne Tonzeichen, für tolerante Vergleiche.
    public static func plain(_ text: String) -> String {
        let marks: Set<UInt32> = [0x0300, 0x0301, 0x0302, 0x0304, 0x030C]
        let scalars = text.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.filter { !marks.contains($0.value) }
        return String(String.UnicodeScalarView(scalars)).precomposedStringWithCanonicalMapping
    }
}

/// Deterministischer Zufallsgenerator (SplitMix64). Gleicher Seed → gleiche Fragen auf beiden Geräten.
public struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Stabiler Seed aus einem Text (FNV-1a), z. B. aus einer Lektions-ID.
    public static func seed(from text: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        return hash
    }
}

extension Array {
    /// Reihenfolge-stabiles Mischen mit eigenem Generator.
    public func seededShuffle(_ rng: inout SeededRandom) -> [Element] {
        var copy = self
        guard copy.count > 1 else { return copy }
        for i in stride(from: copy.count - 1, to: 0, by: -1) {
            let j = Int(rng.next() % UInt64(i + 1))
            copy.swapAt(i, j)
        }
        return copy
    }
}

extension Array where Element: Hashable {
    /// Entfernt Duplikate, behält die erste Reihenfolge.
    public func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
