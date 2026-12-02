import DuettCore
import SwiftUI

@MainActor
@Observable
final class OnboardingViewModel {
    enum Step: Int, CaseIterable { case welcome, language, name, avatar, goal, partner }

    var language = "th-de"

    var step: Step = .welcome
    var name = ""
    var avatar = AvatarStyle.defaultMe
    var particleStyle = "male"
    var dailyGoal = 10
    var reminderEnabled = true
    var reminderTime = Calendar.duett.date(bySettingHour: 19, minute: 0, second: 0, of: .now) ?? .now

    var canContinue: Bool {
        switch step {
        case .name: !name.trimmingCharacters(in: .whitespaces).isEmpty
        default: true
        }
    }

    func next() {
        if let n = Step(rawValue: step.rawValue + 1) { step = n }
    }

    func back() {
        if let p = Step(rawValue: step.rawValue - 1) { step = p }
    }

    func apply(to model: AppModel) {
        let p = model.progress.profile
        p.name = name.trimmingCharacters(in: .whitespaces)
        p.avatar = avatar.id
        p.particleStyle = particleStyle
        p.dailyGoalMinutes = dailyGoal
        p.reminderEnabled = reminderEnabled
        let c = Calendar.duett.dateComponents([.hour, .minute], from: reminderTime)
        p.reminderHour = c.hour ?? 19
        p.reminderMinute = c.minute ?? 0
        model.progress.save()
    }
}

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var vm = OnboardingViewModel()

    var body: some View {
        VStack(spacing: 0) {
            if vm.step != .welcome {
                HStack {
                    Button { withAnimation { vm.back() } } label: {
                        Image(systemName: "chevron.left").font(.headline).foregroundStyle(Theme.inkSoft)
                    }
                    ProgressCapsule(value: Double(vm.step.rawValue) / Double(OnboardingViewModel.Step.allCases.count - 1))
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
            }
            Group {
                switch vm.step {
                case .welcome: welcome
                case .language: languageStep
                case .name: nameStep
                case .avatar: avatarStep
                case .goal: goalStep
                case .partner: partnerStep
                }
            }
            .padding(24)
            .frame(maxHeight: .infinity)
            .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)).combined(with: .opacity))
            .id(vm.step)
        }
        .screenBackground()
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: vm.step)
    }

    private var welcome: some View {
        VStack(spacing: 24) {
            Spacer()
            DuettLogo(size: 150)
            Text("Sprachduett").font(.duettTitle).foregroundStyle(Theme.ink)
            Text("Sprachen lernen – zu zweit.\nMal im Wettkampf, mal ganz gemütlich.")
                .font(.duettBody).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            CoupleAvatars(me: .defaultMe, partner: .defaultPartner, size: 80)
            Spacer()
            Button("Los geht's") { vm.next() }
                .buttonStyle(.duett())
                .accessibilityIdentifier("onboarding.start")
        }
    }

    private var languageStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Welche Sprache lernt ihr?").font(.duettTitle).foregroundStyle(Theme.ink)
            Text("Du kannst später jederzeit wechseln. Jede Sprache hat ihren eigenen Fortschritt.")
                .font(.duettBody).foregroundStyle(Theme.inkSoft)
            ScrollView { LanguageList(selection: $vm.language) }
            Button("Weiter") {
                model.switchLanguage(to: vm.language)
                vm.next()
            }
            .buttonStyle(.duett())
            .accessibilityIdentifier("onboarding.next")
        }
        .onAppear { vm.language = model.pack.manifest.id }
    }

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Wie heißt du?").font(.duettTitle).foregroundStyle(Theme.ink)
            Text("So sieht dich dein Partner im Duett.").font(.duettBody).foregroundStyle(Theme.inkSoft)
            TextField("Dein Name", text: $vm.name)
                .font(.duettHeadline)
                .textInputAutocapitalization(.words)
                .padding(16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.smallCorner))
                .accessibilityIdentifier("onboarding.name")
            if vm.language == "th-de" {
                Text("Wie sprichst du Thai höflich?").font(.duettHeadline).foregroundStyle(Theme.ink).padding(.top, 8)
                Picker("Höflichkeitspartikel", selection: $vm.particleStyle) {
                    Text("ครับ khráp (männlich)").tag("male")
                    Text("ค่ะ khâ (weiblich)").tag("female")
                }
                .pickerStyle(.segmented)
            }
            Spacer()
            Button("Weiter") { vm.next() }
                .buttonStyle(.duett())
                .disabled(!vm.canContinue)
                .accessibilityIdentifier("onboarding.next")
        }
    }

    private var avatarStep: some View {
        VStack(spacing: 20) {
            Text("Wähle deine Figur").font(.duettTitle).foregroundStyle(Theme.ink)
            AvatarView(style: vm.avatar, size: 130, bounce: true)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 14) {
                    ForEach(AvatarStyle.all) { style in
                        Button {
                            vm.avatar = style
                            Feedback.tap()
                        } label: {
                            AvatarView(style: style, size: 64)
                                .overlay(Circle().strokeBorder(vm.avatar == style ? Theme.coral : .clear, lineWidth: 3))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Button("Weiter") { vm.next() }
                .buttonStyle(.duett())
                .accessibilityIdentifier("onboarding.next")
        }
    }

    private var goalStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Dein Tagesziel").font(.duettTitle).foregroundStyle(Theme.ink)
            Text("Ein paar Minuten täglich reichen – Hauptsache, ihr bleibt dran.")
                .font(.duettBody).foregroundStyle(Theme.inkSoft)
            ForEach([5, 10, 15, 20], id: \.self) { minutes in
                Button {
                    vm.dailyGoal = minutes
                    Feedback.tap()
                } label: {
                    HStack {
                        Text("\(minutes) Minuten").font(.duettHeadline)
                        Spacer()
                        Text(goalLabel(minutes)).font(.duettBody).foregroundStyle(Theme.inkSoft)
                    }
                    .padding(16)
                    .foregroundStyle(Theme.ink)
                    .background(vm.dailyGoal == minutes ? Theme.coral.opacity(0.15) : Theme.card,
                                in: RoundedRectangle(cornerRadius: Theme.smallCorner))
                    .overlay(RoundedRectangle(cornerRadius: Theme.smallCorner)
                        .strokeBorder(vm.dailyGoal == minutes ? Theme.coral : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
            }
            Toggle("Tägliche Erinnerung", isOn: $vm.reminderEnabled).font(.duettHeadline).tint(Theme.coral)
            if vm.reminderEnabled {
                DatePicker("Uhrzeit", selection: $vm.reminderTime, displayedComponents: .hourAndMinute)
                    .font(.duettBody)
            }
            Spacer()
            Button("Weiter") { vm.next() }
                .buttonStyle(.duett())
                .accessibilityIdentifier("onboarding.next")
        }
    }

    private func goalLabel(_ minutes: Int) -> String {
        switch minutes {
        case 5: String(localized: "Locker")
        case 10: String(localized: "Normal")
        case 15: String(localized: "Ehrgeizig")
        default: String(localized: "Intensiv")
        }
    }

    private var partnerStep: some View {
        VStack(spacing: 22) {
            Text("Lade deinen Partner ein").font(.duettTitle).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            CoupleAvatars(me: vm.avatar, partner: nil, size: 90)
            Text("Ihr braucht beide die App. Du schickst einen Einladungslink per Nachricht – dein Partner tippt darauf und ihr seid gekoppelt.")
                .font(.duettBody).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            Spacer()
            Button("Jetzt einladen") { finish(openInvite: true) }
                .buttonStyle(.duett())
                .accessibilityIdentifier("onboarding.invite")
            Button("Später") { finish(openInvite: false) }
                .buttonStyle(.duett(.quiet))
                .accessibilityIdentifier("onboarding.later")
        }
    }

    private func finish(openInvite: Bool) {
        vm.apply(to: model)
        model.progress.profile.onboardingCompleted = true
        model.progress.save()
        model.selectedTab = openInvite ? .duett : .learn
        Task {
            _ = await model.notifications.requestAuthorization()
            await model.afterActivity()
        }
    }
}
