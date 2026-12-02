import DuettCore
import SwiftUI
import WidgetKit

/// Home-Screen-Widget: beide Serien und wer heute schon gelernt hat.
struct DuettEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct DuettProvider: TimelineProvider {
    private var appGroup: String {
        Bundle.main.object(forInfoDictionaryKey: "SprachduettAppGroup") as? String ?? "group.de.timroot.sprachduett"
    }

    func placeholder(in context: Context) -> DuettEntry {
        DuettEntry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (DuettEntry) -> Void) {
        completion(DuettEntry(date: .now, snapshot: context.isPreview ? .placeholder : load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DuettEntry>) -> Void) {
        let now = Date.now
        let entry = DuettEntry(date: now, snapshot: load().normalized(for: DayKey(now)))
        // Um Mitternacht neu rechnen (neuer Tag = „heute offen“).
        let midnight = Calendar.duett.startOfDay(for: now.addingTimeInterval(86_400))
        let next = DuettEntry(date: midnight, snapshot: load().normalized(for: DayKey(midnight)))
        completion(Timeline(entries: [entry, next], policy: .after(midnight.addingTimeInterval(60))))
    }

    private func load() -> WidgetSnapshot {
        guard let defaults = UserDefaults(suiteName: appGroup),
              let data = defaults.data(forKey: WidgetSnapshot.storageKey),
              let snap = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return WidgetSnapshot(myName: "Du", myAvatar: "coral.flower", myStreak: 0, meLearnedToday: false,
                                  partnerName: nil, partnerAvatar: nil, partnerStreak: 0, partnerLearnedToday: false,
                                  coupleStreak: 0, dayKey: DayKey(.now).rawValue, updatedAt: .now)
        }
        return snap
    }
}

struct DuettWidgetView: View {
    var entry: DuettEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let s = entry.snapshot
        Group {
            switch family {
            case .systemSmall: small(s)
            case .accessoryRectangular: rectangular(s)
            case .accessoryCircular: circular(s)
            default: medium(s)
            }
        }
        .containerBackground(for: .widget) {
            LinearGradient(colors: [Color("Sand"), Color("Card")], startPoint: .top, endPoint: .bottom)
        }
    }

    private func small(_ s: WidgetSnapshot) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: "heart.fill").foregroundStyle(Color("Coral"))
                Text("\(s.coupleStreak)").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(Color("Ink"))
            }
            Text("\(s.languageFlag ?? "") \(s.partnerName == nil ? "Deine Serie" : "Paar-Serie")")
                .font(.caption2).foregroundStyle(Color("InkSoft"))
            HStack(spacing: 10) {
                person(name: s.myName, learned: s.meLearnedToday, streak: s.myStreak, tint: Color("Coral"))
                if let partner = s.partnerName {
                    person(name: partner, learned: s.partnerLearnedToday, streak: s.partnerStreak, tint: Color("Lagoon"))
                }
            }
        }
    }

    private func medium(_ s: WidgetSnapshot) -> some View {
        HStack(spacing: 16) {
            VStack(spacing: 4) {
                Image(systemName: "heart.fill").font(.title).foregroundStyle(Color("Coral"))
                Text("\(s.coupleStreak)").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(Color("Ink"))
                Text("\(s.languageFlag ?? "") Paar-Serie").font(.caption).foregroundStyle(Color("InkSoft"))
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                row(name: s.myName, learned: s.meLearnedToday, streak: s.myStreak, tint: Color("Coral"))
                if let partner = s.partnerName {
                    row(name: partner, learned: s.partnerLearnedToday, streak: s.partnerStreak, tint: Color("Lagoon"))
                } else {
                    Text("Lade deinen Partner ein 💞").font(.caption).foregroundStyle(Color("InkSoft"))
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func rectangular(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label("Paar-Serie \(s.coupleStreak)", systemImage: "heart.fill").font(.headline)
            Text("\(s.myName) \(s.meLearnedToday ? "✓" : "–")  \(s.partnerName ?? "") \(s.partnerName == nil ? "" : (s.partnerLearnedToday ? "✓" : "–"))")
                .font(.caption)
        }
    }

    private func circular(_ s: WidgetSnapshot) -> some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: "heart.fill")
                Text("\(s.coupleStreak)").font(.headline)
            }
        }
    }

    private func person(name: String, learned: Bool, streak: Int, tint: Color) -> some View {
        VStack(spacing: 2) {
            Image(systemName: learned ? "checkmark.circle.fill" : "moon.zzz.fill")
                .foregroundStyle(learned ? tint : Color("InkSoft"))
            Text(name).font(.caption2).lineLimit(1).foregroundStyle(Color("Ink"))
        }
    }

    private func row(name: String, learned: Bool, streak: Int, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: learned ? "checkmark.circle.fill" : "moon.zzz.fill")
                .foregroundStyle(learned ? tint : Color("InkSoft"))
            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Color("Ink")).lineLimit(1)
            Spacer(minLength: 4)
            Label("\(streak)", systemImage: "flame.fill").font(.caption).foregroundStyle(tint)
        }
    }
}

struct DuettWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DuettWidget", provider: DuettProvider()) { entry in
            DuettWidgetView(entry: entry)
        }
        .configurationDisplayName("Sprachduett")
        .description("Eure Serien und wer heute schon gelernt hat.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

@main
struct DuettWidgetBundle: WidgetBundle {
    var body: some Widget {
        DuettWidget()
    }
}
