import SwiftUI

/// Eigene Avatar-Figuren: runde „Bohnen“-Figuren in warmen Farben mit Accessoire.
/// ID-Format: "<farbe>.<accessoire>", z. B. "coral.flower".
struct AvatarStyle: Hashable, Identifiable, Sendable {
    enum Accessory: String, CaseIterable, Sendable {
        case flower, bun, cap, glasses, headband, bow
    }

    var color: String
    var accessory: Accessory
    var id: String { "\(color).\(accessory.rawValue)" }

    init(color: String, accessory: Accessory) {
        self.color = color
        self.accessory = accessory
    }

    init(id: String) {
        let parts = id.split(separator: ".").map(String.init)
        color = parts.first ?? "coral"
        accessory = Accessory(rawValue: parts.dropFirst().first ?? "") ?? .flower
    }

    static let colors = ["coral", "lagoon", "sunset", "orchid", "deepblue"]
    static let all: [AvatarStyle] = colors.flatMap { c in Accessory.allCases.map { AvatarStyle(color: c, accessory: $0) } }
    static let defaultMe = AvatarStyle(color: "coral", accessory: .flower)
    static let defaultPartner = AvatarStyle(color: "lagoon", accessory: .cap)

    var tint: Color { Theme.unitColor(color) }
}

struct AvatarView: View {
    var style: AvatarStyle
    var size: CGFloat = 64
    var mood: Mood = .happy
    var bounce = false

    enum Mood { case happy, sleepy, cheering }

    @State private var phase = false

    var body: some View {
        ZStack {
            Circle()
                .fill(style.tint.opacity(0.18))
            figure(size: size)
        }
        .frame(width: size, height: size)
        .offset(y: bounce && phase ? -size * 0.06 : 0)
        .onAppear {
            guard bounce else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { phase = true }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func figure(size: CGFloat) -> some View {
        let s = size
        ZStack {
            // Körper
            Capsule()
                .fill(style.tint.gradient)
                .frame(width: s * 0.62, height: s * 0.72)
                .offset(y: s * 0.1)
            // Wangen
            HStack(spacing: s * 0.2) {
                Circle().fill(Color.white.opacity(0.35))
                Circle().fill(Color.white.opacity(0.35))
            }
            .frame(width: s * 0.42, height: s * 0.08)
            .offset(y: s * 0.06)
            // Augen
            HStack(spacing: s * 0.14) {
                eye(s)
                eye(s)
            }
            .offset(y: -s * 0.04)
            // Mund
            mouth(s)
                .offset(y: s * 0.12)
            accessory(s)
            if mood == .cheering {
                HStack(spacing: s * 0.66) {
                    Capsule().fill(style.tint).frame(width: s * 0.1, height: s * 0.26).rotationEffect(.degrees(-30))
                    Capsule().fill(style.tint).frame(width: s * 0.1, height: s * 0.26).rotationEffect(.degrees(30))
                }
                .offset(y: -s * 0.05)
            }
        }
    }

    private func eye(_ s: CGFloat) -> some View {
        Group {
            if mood == .sleepy {
                Capsule().fill(Theme.deepBlue).frame(width: s * 0.09, height: s * 0.025)
            } else {
                Circle().fill(Theme.deepBlue).frame(width: s * 0.075, height: s * 0.075)
            }
        }
    }

    private func mouth(_ s: CGFloat) -> some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: 0))
            p.addQuadCurve(to: CGPoint(x: s * 0.14, y: 0), control: CGPoint(x: s * 0.07, y: s * (mood == .sleepy ? 0.02 : 0.08)))
        }
        .stroke(Theme.deepBlue, style: StrokeStyle(lineWidth: max(1.5, s * 0.025), lineCap: .round))
        .frame(width: s * 0.14, height: s * 0.08)
    }

    @ViewBuilder
    private func accessory(_ s: CGFloat) -> some View {
        switch style.accessory {
        case .flower:
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    Circle().fill(Theme.sunset)
                        .frame(width: s * 0.1, height: s * 0.1)
                        .offset(y: -s * 0.06)
                        .rotationEffect(.degrees(Double(i) * 72))
                }
                Circle().fill(Color.white).frame(width: s * 0.07, height: s * 0.07)
            }
            .offset(x: s * 0.2, y: -s * 0.28)
        case .bun:
            Circle().fill(Theme.deepBlue.opacity(0.85))
                .frame(width: s * 0.22, height: s * 0.22)
                .offset(y: -s * 0.34)
        case .cap:
            ZStack {
                Capsule().fill(Theme.deepBlue).frame(width: s * 0.5, height: s * 0.16)
                Capsule().fill(Theme.deepBlue).frame(width: s * 0.3, height: s * 0.06).offset(x: s * 0.2, y: s * 0.06)
            }
            .offset(y: -s * 0.26)
        case .glasses:
            HStack(spacing: s * 0.04) {
                Circle().stroke(Theme.deepBlue, lineWidth: max(1.5, s * 0.025)).frame(width: s * 0.16, height: s * 0.16)
                Circle().stroke(Theme.deepBlue, lineWidth: max(1.5, s * 0.025)).frame(width: s * 0.16, height: s * 0.16)
            }
            .offset(y: -s * 0.04)
        case .headband:
            Capsule().fill(Theme.sunset)
                .frame(width: s * 0.56, height: s * 0.07)
                .offset(y: -s * 0.18)
        case .bow:
            HStack(spacing: 0) {
                Triangle().fill(Theme.coral).frame(width: s * 0.12, height: s * 0.12).rotationEffect(.degrees(-90))
                Circle().fill(Theme.coral).frame(width: s * 0.06)
                Triangle().fill(Theme.coral).frame(width: s * 0.12, height: s * 0.12).rotationEffect(.degrees(90))
            }
            .offset(x: -s * 0.16, y: -s * 0.28)
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

/// Zwei Figuren nebeneinander, mit Herz dazwischen.
struct CoupleAvatars: View {
    var me: AvatarStyle
    var partner: AvatarStyle?
    var size: CGFloat = 72
    var meMood: AvatarView.Mood = .happy
    var partnerMood: AvatarView.Mood = .happy

    var body: some View {
        HStack(spacing: -size * 0.12) {
            AvatarView(style: me, size: size, mood: meMood, bounce: true)
            Image(systemName: "heart.fill")
                .font(.system(size: size * 0.28))
                .foregroundStyle(Theme.coral)
                .zIndex(1)
                .symbolEffect(.pulse, options: .repeating)
            if let partner {
                AvatarView(style: partner, size: size, mood: partnerMood, bounce: true)
            } else {
                ZStack {
                    Circle().strokeBorder(Theme.inkSoft.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                    Image(systemName: "person.badge.plus").foregroundStyle(Theme.inkSoft)
                }
                .frame(width: size, height: size)
            }
        }
    }
}

/// Logo: zwei Sprechblasen, die ein Herz bilden (wie das App-Icon).
struct DuettLogo: View {
    var size: CGFloat = 120

    var body: some View {
        ZStack {
            HeartHalf(side: .left).fill(Color(red: 1, green: 0.96, blue: 0.93))
            HeartHalf(side: .right).fill(Theme.sunset)
            HStack(spacing: size * 0.06) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(Theme.coral).frame(width: size * 0.045) }
            }
            .offset(x: -size * 0.15, y: -size * 0.06)
            HStack(spacing: size * 0.06) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(Color.white).frame(width: size * 0.045) }
            }
            .offset(x: size * 0.15, y: -size * 0.06)
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.deepBlue.opacity(0.2), radius: 10, y: 6)
    }
}

struct HeartHalf: Shape {
    enum Side { case left, right }
    var side: Side

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let r = w * 0.2
        let cy = h * 0.4
        let cx = side == .left ? w * 0.35 : w * 0.65
        let tip = CGPoint(x: w * 0.5, y: h * 0.86)
        var p = Path()
        p.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        let outer = CGPoint(x: side == .left ? cx - r * 0.92 : cx + r * 0.92, y: cy + r * 0.38)
        p.move(to: outer)
        p.addLine(to: tip)
        p.addLine(to: CGPoint(x: w * 0.5, y: cy + r * 0.2))
        p.addLine(to: CGPoint(x: cx, y: cy))
        p.closeSubpath()
        return p
    }
}
