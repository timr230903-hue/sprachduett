import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Group {
            if model.progress.profile.onboardingCompleted {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .overlay(alignment: .top) {
            if let banner = model.banner {
                BannerView(banner: banner)
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: banner.id) {
                        try? await Task.sleep(nanoseconds: 3_500_000_000)
                        withAnimation { model.banner = nil }
                    }
                    .onTapGesture { withAnimation { model.banner = nil } }
            }
        }
        .overlay {
            if let text = model.celebration {
                CelebrationOverlay(text: text) { model.celebration = nil }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: model.banner)
    }
}

struct MainTabView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView(selection: $model.selectedTab) {
            PathView()
                .tabItem { Label("Lernen", systemImage: "map.fill") }
                .tag(AppTab.learn)
            DuettView()
                .tabItem { Label("Duett", systemImage: "heart.circle.fill") }
                .tag(AppTab.duett)
            StoryMapView()
                .tabItem { Label("Story", systemImage: "book.fill") }
                .tag(AppTab.story)
            TrophyView()
                .tabItem { Label("Erfolge", systemImage: "trophy.fill") }
                .tag(AppTab.trophies)
            SettingsView()
                .tabItem { Label("Profil", systemImage: "person.crop.circle") }
                .tag(AppTab.profile)
        }
    }
}

struct BannerView: View {
    var banner: BannerMessage

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: banner.symbol)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Theme.sunsetGradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title).font(.duettHeadline).foregroundStyle(Theme.ink)
                Text(banner.message).font(.duettBody).foregroundStyle(Theme.inkSoft).lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        .accessibilityElement(children: .combine)
    }
}

struct CelebrationOverlay: View {
    var text: String
    var onDone: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 18) {
                TrophyIcon(kind: "weekly", size: 110)
                Text(text).font(.duettTitle).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                CoupleAvatars(me: model.myAvatar, partner: model.partnerAvatar, size: 64, meMood: .cheering)
                Button("Juhu!", action: onDone).buttonStyle(.duett())
            }
            .padding(28)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .padding(32)
            ConfettiView(count: 90)
        }
        .onAppear { Feedback.celebrate() }
    }
}
