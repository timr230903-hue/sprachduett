import DuettContent
import SwiftUI

/// Auswahl der Lernsprache. Jede Sprache hat einen eigenen Lernstand, der bei 0 beginnt.
struct LanguageList: View {
    @Binding var selection: String
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 12) {
            ForEach(model.index.packs) { entry in
                Button {
                    selection = entry.id
                    Feedback.tap()
                } label: {
                    HStack(spacing: 14) {
                        Text(entry.flag).font(.system(size: 36))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title).font(.duettHeadline).foregroundStyle(Theme.ink)
                            Text(subtitle(for: entry.id)).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                        }
                        Spacer()
                        if selection == entry.id {
                            Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Theme.coral)
                        }
                    }
                    .padding(14)
                    .background(selection == entry.id ? Theme.coral.opacity(0.12) : Theme.card,
                                in: RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Theme.smallCorner, style: .continuous)
                        .strokeBorder(selection == entry.id ? Theme.coral : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("language.\(entry.id)")
            }
        }
    }

    private func subtitle(for id: String) -> String {
        switch id {
        case "th-de": String(localized: "Thai-Schrift, Umschrift und fünf Töne")
        case "ru-de": String(localized: "Kyrillisch mit Umschrift")
        case "en-de": String(localized: "Alltagsenglisch für euch zwei")
        case "zh-de": String(localized: "Hanzi, Pinyin und vier Töne")
        default: ""
        }
    }
}

struct LanguagePickerSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selection = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Jede Sprache hat ihren eigenen Fortschritt: XP, Level, Serien und Erfolge beginnen bei 0 und werden nicht übertragen.")
                        .font(.duettBody).foregroundStyle(Theme.inkSoft)
                    LanguageList(selection: $selection)
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Sprache wählen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lernen") {
                        model.switchLanguage(to: selection)
                        dismiss()
                    }
                    .disabled(selection == model.pack.manifest.id)
                    .accessibilityIdentifier("language.confirm")
                }
            }
            .onAppear { selection = model.pack.manifest.id }
        }
    }
}

/// Flaggen-Knopf zum Öffnen der Sprachwahl.
struct LanguageButton: View {
    @Environment(AppModel.self) private var model
    @State private var showPicker = false

    var body: some View {
        Button { showPicker = true } label: {
            HStack(spacing: 6) {
                Text(model.languageFlag).font(.title3)
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).foregroundStyle(Theme.inkSoft)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Theme.card, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Sprache: \(model.pack.manifest.languageName)"))
        .accessibilityIdentifier("language.button")
        .sheet(isPresented: $showPicker) {
            LanguagePickerSheet().environment(model)
        }
    }
}
