import DuettCore
import SwiftUI

/// Pokal-Schrank und Erfolge.
struct TrophyView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    shelf
                    achievements(couple: false)
                    achievements(couple: true)
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Erfolge")
        }
    }

    private var shelf: some View {
        let trophies = model.progress.trophies
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Pokal-Schrank", symbol: "trophy.fill")
            if trophies.isEmpty {
                Text("Noch leer. Gewinnt Wochen-Duelle, Challenges und Story-Kapitel, um ihn zu füllen.")
                    .font(.duettBody).foregroundStyle(Theme.inkSoft)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 16) {
                        ForEach(trophies, id: \.trophyID) { t in
                            VStack(spacing: 6) {
                                TrophyIcon(kind: t.kind, size: 64)
                                Text(t.title).font(.duettCaption).foregroundStyle(Theme.ink).lineLimit(1)
                                Text(t.detail).font(.caption2).foregroundStyle(Theme.inkSoft).lineLimit(1)
                            }
                            .frame(width: 100)
                        }
                    }
                }
                // Regalbrett
                RoundedRectangle(cornerRadius: 4).fill(Theme.sunset.opacity(0.5)).frame(height: 8)
            }
        }
        .duettCard()
    }

    private func achievements(couple: Bool) -> some View {
        let earned = model.progress.earnedAchievementIDs
        let items = AchievementCatalog.all.filter { $0.isCouple == couple }
        return VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: couple ? "Als Paar" : "Persönlich", symbol: couple ? "heart.fill" : "person.fill")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 14) {
                ForEach(items) { a in
                    let has = earned.contains(a.id)
                    VStack(spacing: 6) {
                        Image(systemName: a.symbol)
                            .font(.system(size: 28))
                            .foregroundStyle(has ? AnyShapeStyle(Theme.sunsetGradient) : AnyShapeStyle(Theme.inkSoft.opacity(0.4)))
                            .frame(width: 60, height: 60)
                            .background((has ? Theme.sunset : Theme.sandDeep).opacity(0.18), in: Circle())
                        Text(a.title).font(.duettCaption).foregroundStyle(has ? Theme.ink : Theme.inkSoft)
                            .multilineTextAlignment(.center).lineLimit(2)
                        Text(a.detail).font(.caption2).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center).lineLimit(2)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(Text(has ? "erreicht" : "offen"))
                }
            }
        }
        .duettCard()
    }
}
