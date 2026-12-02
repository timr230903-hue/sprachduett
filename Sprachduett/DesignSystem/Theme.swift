import SwiftUI

/// Farbwelt „thailändischer Sonnenuntergang“: Koralle, Sonnengold, Lagune, Tiefblau auf warmem Sand.
enum Theme {
    static let coral = Color("Coral")
    static let deepBlue = Color("DeepBlue")
    static let sunset = Color("Sunset")
    static let lagoon = Color("Lagoon")
    static let orchid = Color("Orchid")
    static let sand = Color("Sand")
    static let sandDeep = Color("SandDeep")
    static let card = Color("Card")
    static let ink = Color("Ink")
    static let inkSoft = Color("InkSoft")
    static let success = Color("Success")
    static let danger = Color("Danger")

    static let sunsetGradient = LinearGradient(colors: [coral, sunset], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let duskGradient = LinearGradient(colors: [coral, deepBlue], startPoint: .top, endPoint: .bottom)
    static let lagoonGradient = LinearGradient(colors: [lagoon, deepBlue], startPoint: .topLeading, endPoint: .bottomTrailing)

    static let corner: CGFloat = 24
    static let smallCorner: CGFloat = 16

    /// Farbe einer Einheit aus dem Content-Pack.
    static func unitColor(_ name: String) -> Color {
        switch name {
        case "coral": coral
        case "lagoon": lagoon
        case "sunset": sunset
        case "orchid": orchid
        case "deepblue": deepBlue
        default: coral
        }
    }

    static func thai(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension Font {
    static let duettTitle = Font.system(.largeTitle, design: .rounded).weight(.bold)
    static let duettHeadline = Font.system(.title3, design: .rounded).weight(.semibold)
    static let duettBody = Font.system(.body, design: .rounded)
    static let duettCaption = Font.system(.caption, design: .rounded).weight(.medium)
}

// MARK: - Bausteine

struct CardBackground: ViewModifier {
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .shadow(color: Theme.deepBlue.opacity(0.08), radius: 14, y: 6)
    }
}

extension View {
    func duettCard(padding: CGFloat = 18) -> some View { modifier(CardBackground(padding: padding)) }

    func screenBackground() -> some View {
        background(Theme.sand.ignoresSafeArea())
    }
}

struct DuettButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, quiet, success, danger }
    var kind: Kind = .primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.duettHeadline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                if kind == .secondary {
                    RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.coral, lineWidth: 2)
                }
            }
            .opacity(isEnabled ? 1 : 0.45)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }

    private var foreground: Color {
        switch kind {
        case .primary, .success, .danger: .white
        case .secondary: Theme.coral
        case .quiet: Theme.ink
        }
    }

    private var background: AnyShapeStyle {
        switch kind {
        case .primary: AnyShapeStyle(Theme.sunsetGradient)
        case .secondary: AnyShapeStyle(Theme.card)
        case .quiet: AnyShapeStyle(Theme.sandDeep)
        case .success: AnyShapeStyle(Theme.success)
        case .danger: AnyShapeStyle(Theme.danger)
        }
    }
}

extension ButtonStyle where Self == DuettButtonStyle {
    static func duett(_ kind: DuettButtonStyle.Kind = .primary) -> DuettButtonStyle { DuettButtonStyle(kind: kind) }
}

struct ProgressCapsule: View {
    var value: Double
    var tint: Color = Theme.coral
    var height: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.sandDeep)
                Capsule().fill(tint)
                    .frame(width: max(height, geo.size.width * min(1, max(0, value))))
                    .animation(.spring(response: 0.5, dampingFraction: 0.8), value: value)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue(Text("\(Int(value * 100)) Prozent"))
    }
}

struct StatPill: View {
    var symbol: String
    var value: String
    var tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(value).font(.duettHeadline).foregroundStyle(Theme.ink).monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.card, in: Capsule())
    }
}

struct SectionHeader: View {
    var title: LocalizedStringKey
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let symbol { Image(systemName: symbol).foregroundStyle(Theme.coral) }
            Text(title).font(.duettHeadline).foregroundStyle(Theme.ink)
            Spacer()
        }
    }
}

/// Thai-Text mit optionaler Umschrift.
struct ThaiText: View {
    var script: String
    var romanization: String?
    var size: CGFloat = 34
    var showRomanization = true

    var body: some View {
        VStack(spacing: 4) {
            Text(script)
                .font(Theme.thai(size))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
            if showRomanization, let romanization, !romanization.isEmpty,
               romanization.lowercased() != script.lowercased() {
                Text(romanization)
                    .font(.system(size: max(14, size * 0.45), weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
            }
        }
    }
}
