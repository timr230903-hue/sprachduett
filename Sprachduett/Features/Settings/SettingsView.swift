import DuettContent
import DuettCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("debug.developerMode") private var developerMode = false
    @State private var confirmLeave = false
    @State private var confirmReset = false
    @State private var versionTaps = 0

    var body: some View {
        @Bindable var profile = model.progress.profile
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 16) {
                        AvatarView(style: model.myAvatar, size: 64)
                        VStack(alignment: .leading) {
                            TextField("Name", text: $profile.name).font(.duettHeadline)
                            Text("Level \(model.progress.level.level) · \(model.progress.profile.totalXP) XP")
                                .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                        }
                    }
                    NavigationLink("Figur ändern") { AvatarPicker() }
                }

                Section("Sprache") {
                    HStack {
                        Text("Ich lerne")
                        Spacer()
                        LanguageButton()
                    }
                    Text("\(model.pack.manifest.languageName): Level \(model.progress.level.level), Serie \(model.progress.streak) Tage. Jede Sprache zählt für sich.")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }

                Section("Lernen") {
                    Stepper("Tagesziel: \(profile.dailyGoalMinutes) Min.", value: $profile.dailyGoalMinutes, in: 5...30, step: 5)
                    if model.pack.manifest.language == "th" {
                        Picker("Höflichkeitspartikel", selection: $profile.particleStyle) {
                            Text("ครับ khráp (m)").tag("male")
                            Text("ค่ะ khâ (w)").tag("female")
                        }
                    }
                    Toggle("Umschrift anzeigen", isOn: $profile.showRomanization)
                    Toggle("Handicap im Wochen-Duell", isOn: $profile.handicapEnabled)
                    Text("Wer bei den Gesamt-XP zurückliegt, bekommt im Wochen-Duell bis zu 50 % Bonus. Gilt, sobald einer von euch es einschaltet.")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }

                Section("Erinnerung") {
                    Toggle("Tägliche Erinnerung", isOn: $profile.reminderEnabled)
                    if profile.reminderEnabled {
                        DatePicker("Uhrzeit", selection: reminderBinding(profile), displayedComponents: .hourAndMinute)
                    }
                    Toggle("Haptik", isOn: $profile.hapticsEnabled)
                    Toggle("Sounds", isOn: $profile.soundsEnabled)
                }

                Section("Duett") {
                    pairingRow
                    if model.couple.isPaired, !model.couple.isSimulated {
                        Button("Duett auflösen", role: .destructive) { confirmLeave = true }
                    }
                    if let last = model.couple.lastSync {
                        Text("Zuletzt synchronisiert: \(last.formatted(date: .omitted, time: .shortened))")
                            .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    }
                }

                if developerMode || model.config.isUITest {
                    DeveloperSection(confirmReset: $confirmReset)
                }

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(appVersion).foregroundStyle(Theme.inkSoft)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        versionTaps += 1
                        if versionTaps >= 5 { developerMode = true }
                    }
                    Text("Sprachpaket \(model.pack.manifest.languageName) \(model.pack.manifest.version) – Inhalte sind noch nicht muttersprachlich geprüft.")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                } footer: {
                    Text("Fünfmal auf „Version“ tippen schaltet den Entwicklermodus frei.")
                }
            }
            .scrollContentBackground(.hidden)
            .screenBackground()
            .navigationTitle("Profil")
            .onChange(of: profile.reminderEnabled) { _, _ in persist() }
            .onChange(of: profile.dailyGoalMinutes) { _, _ in persist() }
            .onChange(of: profile.handicapEnabled) { _, _ in persist() }
            .onChange(of: profile.hapticsEnabled) { _, _ in persist() }
            .onChange(of: profile.soundsEnabled) { _, _ in persist() }
            .onDisappear { persist() }
            .confirmationDialog("Duett wirklich auflösen?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("Auflösen", role: .destructive) { Task { await model.couple.leave() } }
            } message: {
                Text("Gemeinsame Serien, Duelle und Story-Fortschritt werden für euch beide entfernt.")
            }
            .confirmationDialog("Alles zurücksetzen?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Zurücksetzen", role: .destructive) { model.progress.resetAll() }
            }
        }
    }

    @ViewBuilder
    private var pairingRow: some View {
        switch model.couple.pairing {
        case .paired:
            Label("Gekoppelt mit \(model.couple.partner?.displayName ?? "…")", systemImage: "heart.fill")
                .foregroundStyle(Theme.coral)
        case .invited:
            Label("Einladung offen", systemImage: "hourglass")
        case .unavailable(let reason):
            Label(reason, systemImage: "icloud.slash").foregroundStyle(Theme.danger)
        case .solo:
            Button("Partner einladen") { model.selectedTab = .duett }
        }
    }

    private func reminderBinding(_ profile: LearnerProfile) -> Binding<Date> {
        Binding {
            Calendar.duett.date(bySettingHour: profile.reminderHour, minute: profile.reminderMinute, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.duett.dateComponents([.hour, .minute], from: date)
            profile.reminderHour = c.hour ?? 19
            profile.reminderMinute = c.minute ?? 0
            persist()
        }
    }

    private func persist() {
        model.progress.save()
        model.applyFeedbackSettings()
        Task { await model.afterActivity() }
    }

    private var appVersion: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(v) (\(b))"
    }
}

struct AvatarPicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 16) {
                ForEach(AvatarStyle.all) { style in
                    Button {
                        model.progress.profile.avatar = style.id
                        model.progress.save()
                        Feedback.tap()
                    } label: {
                        AvatarView(style: style, size: 70)
                            .overlay(Circle().strokeBorder(model.myAvatar == style ? Theme.coral : .clear, lineWidth: 3))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
        }
        .screenBackground()
        .navigationTitle("Figur")
        .onDisappear { Task { await model.afterActivity() } }
    }
}

/// Debug-Werkzeuge: simulierter Partner und Testdaten.
struct DeveloperSection: View {
    @Environment(AppModel.self) private var model
    @Binding var confirmReset: Bool

    var body: some View {
        Section("Entwickler") {
            Toggle("Simulierter Partner „Mali“", isOn: Binding(
                get: { model.simulatedPartnerEnabled },
                set: { model.setSimulatedPartner($0) }))
                .accessibilityIdentifier("debug.simulatedPartner")
            if let sim = model.simulator {
                Button("Mali lernt jetzt") { run { await sim.forcePartnerLearn() } }
                Button("Mali stupst mich an") { run { await sim.partnerNudge() } }
                Button("Mali fordert mich heraus") {
                    let lessons = model.duelLessonIDs()
                    let version = model.pack.manifest.version
                    run { await sim.partnerChallenge(lessonIDs: lessons, packVersion: version) }
                }
                Button("Mali spielt Story-Szene") {
                    let me = model.couple.myID
                    run { await sim.partnerStoryTurn(myID: me) }
                }
            }
            Button("7 Lerntage in der Vergangenheit anlegen") {
                model.progress.seedHistory(days: 7)
                Task { await model.afterActivity() }
            }
            Button("Alle Lektionen freischalten") {
                for lesson in model.pack.pathLessons.prefix(model.pack.pathLessons.count - 1) {
                    _ = model.progress.completeLesson(lesson, answers: [], mistakes: 1, seconds: 0, newItemIDs: [],
                                                      coupleStreak: 0, pack: model.pack)
                }
            }
            Button("Lernstand zurücksetzen", role: .destructive) { confirmReset = true }
        }
    }

    private func run(_ action: @escaping @Sendable () async -> Void) {
        Task {
            await action()
            await model.afterActivity()
        }
    }
}
