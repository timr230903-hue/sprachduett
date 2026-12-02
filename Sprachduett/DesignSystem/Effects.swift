import DuettContent
import SwiftUI

/// Konfetti für Siege und Meilensteine.
struct ConfettiView: View {
    var count = 60
    @State private var animate = false

    private struct Piece: Identifiable {
        let id: Int
        let x: CGFloat
        let delay: Double
        let color: Color
        let size: CGFloat
        let spin: Double
    }

    private let pieces: [Piece]

    init(count: Int = 60) {
        self.count = count
        let colors: [Color] = [Theme.coral, Theme.sunset, Theme.lagoon, Theme.orchid, Theme.deepBlue]
        var generator = SeededRandom(seed: 42)
        pieces = (0..<count).map { i in
            Piece(id: i,
                  x: CGFloat(generator.next() % 1000) / 1000,
                  delay: Double(generator.next() % 600) / 1000,
                  color: colors[i % colors.count],
                  size: CGFloat(6 + generator.next() % 8),
                  spin: Double(generator.next() % 720))
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(pieces) { p in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(p.color)
                        .frame(width: p.size, height: p.size * 1.6)
                        .rotationEffect(.degrees(animate ? p.spin : 0))
                        .position(x: p.x * geo.size.width, y: animate ? geo.size.height + 40 : -40)
                        .animation(.easeIn(duration: 2.4).delay(p.delay), value: animate)
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear { animate = true }
        .accessibilityHidden(true)
    }
}

/// Tonkurve: normierte Tonhöhe über die Zeit.
struct ToneContourView: View {
    var contour: [Double]
    var tint: Color = Theme.coral
    var lineWidth: CGFloat = 5
    var animated = true
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack {
            // fünf Hilfslinien für die Tonhöhen
            GeometryReader { geo in
                Path { p in
                    for i in 0...4 {
                        let y = geo.size.height * CGFloat(i) / 4
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: geo.size.width, y: y))
                    }
                }
                .stroke(Theme.inkSoft.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            ContourShape(contour: contour)
                .trim(from: 0, to: animated ? progress : 1)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        .onAppear {
            guard animated else { return }
            progress = 0
            withAnimation(.easeOut(duration: 0.8)) { progress = 1 }
        }
        .accessibilityHidden(true)
    }
}

struct ContourShape: Shape {
    var contour: [Double]

    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard contour.count > 1 else { return p }
        let points = contour.enumerated().map { i, v in
            CGPoint(x: rect.minX + rect.width * CGFloat(i) / CGFloat(contour.count - 1),
                    y: rect.maxY - rect.height * CGFloat(v))
        }
        p.move(to: points[0])
        for i in 1..<points.count {
            let prev = points[i - 1]
            let cur = points[i]
            let mid = CGPoint(x: (prev.x + cur.x) / 2, y: (prev.y + cur.y) / 2)
            p.addQuadCurve(to: mid, control: prev)
            if i == points.count - 1 { p.addQuadCurve(to: cur, control: mid) }
        }
        return p
    }
}

extension Tone {
    /// Standard-Kurve, falls das Pack keine liefert.
    var defaultContour: [Double] {
        switch self {
        case .mid: [0.5, 0.5, 0.49, 0.48, 0.47]
        case .low: [0.38, 0.32, 0.27, 0.23, 0.2]
        case .falling: [0.62, 0.8, 0.72, 0.45, 0.18]
        case .high: [0.62, 0.66, 0.72, 0.8, 0.86]
        case .rising: [0.36, 0.28, 0.3, 0.52, 0.82]
        case .level: [0.85, 0.85, 0.85, 0.85, 0.85]
        case .dipping: [0.4, 0.22, 0.12, 0.25, 0.5]
        case .neutral: [0.45, 0.42, 0.4, 0.38, 0.36]
        }
    }

    var tint: Color {
        switch self {
        case .mid: Theme.lagoon
        case .low: Theme.deepBlue
        case .falling: Theme.coral
        case .high: Theme.sunset
        case .rising: Theme.orchid
        case .level: Theme.sunset
        case .dipping: Theme.deepBlue
        case .neutral: Theme.inkSoft
        }
    }
}

/// Kleine Pokal-Figur für den Schrank.
struct TrophyIcon: View {
    var kind: String
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.18))
            Image(systemName: symbol)
                .font(.system(size: size * 0.5, weight: .semibold))
                .foregroundStyle(color.gradient)
        }
        .frame(width: size, height: size)
    }

    private var symbol: String {
        switch kind {
        case "weekly": "trophy.fill"
        case "duel": "bolt.heart.fill"
        case "story": "book.closed.fill"
        case "goal": "star.circle.fill"
        default: "rosette"
        }
    }

    private var color: Color {
        switch kind {
        case "weekly": Theme.sunset
        case "duel": Theme.coral
        case "story": Theme.lagoon
        case "goal": Theme.orchid
        default: Theme.deepBlue
        }
    }
}
