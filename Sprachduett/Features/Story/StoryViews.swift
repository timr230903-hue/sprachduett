import DuettContent
import DuettCore
import SwiftUI

/// Story-Modus (Koop): Kapitel einer Reise durch Thailand, Szenen abwechselnd.
struct StoryMapView: View {
    @Environment(AppModel.self) private var model
    @State private var playing: PlayingScene?

    struct PlayingScene: Identifiable {
        let chapter: StoryChapter
        let scene: StoryScene
        var id: String { scene.id }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    intro
                    ForEach(model.pack.chapters) { chapter in
                        ChapterCard(chapter: chapter) { scene in
                            playing = PlayingScene(chapter: chapter, scene: scene)
                        }
                    }
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Eure Reise")
            .refreshable { await model.afterActivity() }
            .sheet(item: $playing) { p in
                StorySceneView(chapter: p.chapter, scene: p.scene)
                    .environment(model)
            }
        }
    }

    /// Reiseroute aus den Kapitel-Orten, z. B. „Bangkok → Chiang Mai → Ko Lanta“.
    private var route: String {
        var places: [String] = []
        for c in model.pack.chapters where places.last != c.location { places.append(c.location) }
        return places.joined(separator: " → ")
    }

    private var intro: some View {
        HStack(spacing: 14) {
            CoupleAvatars(me: model.myAvatar, partner: model.partnerAvatar, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(route).font(.duettHeadline).foregroundStyle(Theme.ink)
                Text(model.couple.partner == nil
                     ? "Ohne Partner spielst du beide Rollen. Gemeinsam macht's mehr Spaß!"
                     : "Ihr löst die Szenen abwechselnd. Eure Entscheidungen verändern die Geschichte.")
                    .font(.duettCaption).foregroundStyle(Theme.inkSoft)
            }
        }
        .duettCard(padding: 14)
    }
}

struct ChapterCard: View {
    let chapter: StoryChapter
    var onPlay: (StoryScene) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let turns = model.couple.storyTurns
        let state = model.storyEngine.state(of: chapter, turns: turns, weeklyGoalReached: model.summary.coupleGoalReached,
                                            everReachedWeeklyGoal: model.progress.profile.everReachedWeeklyGoal)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text(chapter.emoji).font(.system(size: 40))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kapitel \(chapter.order) · \(chapter.location)").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    Text(chapter.title).font(.duettHeadline).foregroundStyle(Theme.ink)
                }
                Spacer()
                if case .finished = state {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.success).font(.title2)
                }
            }
            Text(chapter.intro).font(.duettBody).foregroundStyle(Theme.inkSoft)
            sceneDots(turns: turns)
            switch state {
            case .locked(let reason):
                Label(reason, systemImage: "lock.fill").font(.duettCaption).foregroundStyle(Theme.inkSoft)
            case .finished:
                Text("Gemeinsam geschafft 💞").font(.duettCaption).foregroundStyle(Theme.success)
            case .inProgress(let next, _):
                if canPlay(next) {
                    Button {
                        onPlay(next)
                    } label: {
                        Label("„\(next.title)“ spielen", systemImage: "play.fill")
                    }
                    .buttonStyle(.duett())
                    .accessibilityIdentifier("story.play.\(chapter.id)")
                } else {
                    Label("\(model.name(for: next.role)) ist dran mit „\(next.title)“", systemImage: "hourglass")
                        .font(.duettBody).foregroundStyle(Theme.lagoon)
                }
            }
        }
        .duettCard()
        .opacity(isLocked(state) ? 0.6 : 1)
    }

    private func isLocked(_ state: StoryEngine.ChapterState) -> Bool {
        if case .locked = state { return true }
        return false
    }

    /// Mit Partner nur die eigene Rolle; solo beide Rollen.
    private func canPlay(_ scene: StoryScene) -> Bool {
        model.couple.partner == nil || scene.role == model.couple.role
    }

    private func sceneDots(turns: [StoryTurnRecord]) -> some View {
        let done = Set(turns.filter { $0.chapterID == chapter.id }.map(\.sceneID))
        return HStack(spacing: 6) {
            ForEach(chapter.scenes) { scene in
                Circle()
                    .fill(done.contains(scene.id) ? (scene.role == .a ? Theme.coral : Theme.lagoon) : Theme.sandDeep)
                    .frame(width: 12, height: 12)
            }
        }
        .accessibilityLabel(Text("\(done.count) von \(chapter.scenes.count) Szenen gelöst"))
    }
}

struct StorySceneView: View {
    let chapter: StoryChapter
    let scene: StoryScene
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Int?
    @State private var solved = false
    @State private var choice: StoryChoice?
    @State private var finished = false

    var body: some View {
        let flags = model.storyEngine.flags(turns: model.couple.storyTurns)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("\(chapter.emoji) \(chapter.title)").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                    Spacer()
                    Text("\(model.name(for: scene.role)) ist dran").font(.duettCaption)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background((scene.role == .a ? Theme.coral : Theme.lagoon).opacity(0.18), in: Capsule())
                }
                Text(scene.title).font(.duettTitle).foregroundStyle(Theme.ink)
                Text(model.chapterTitle(model.storyEngine.narration(for: scene, flags: flags)))
                    .font(.system(.title3, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(4)
                Divider()
                Text(model.chapterTitle(scene.task.prompt)).font(.duettHeadline).foregroundStyle(Theme.coral)
                ForEach(Array(scene.task.options.enumerated()), id: \.offset) { i, option in
                    optionButton(i, option)
                }
                if solved, !scene.choices.isEmpty {
                    Text("Wie geht es weiter?").font(.duettHeadline).foregroundStyle(Theme.ink).padding(.top, 8)
                    ForEach(scene.choices) { c in
                        Button {
                            choice = c
                            Feedback.tap()
                        } label: {
                            HStack {
                                Text(model.chapterTitle(c.text)).font(.duettBody).foregroundStyle(Theme.ink)
                                Spacer()
                                if choice == c { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.coral) }
                            }
                            .padding(14)
                            .background(choice == c ? Theme.coral.opacity(0.12) : Theme.card, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
                if finished, let outro = scene.outro {
                    Text(model.chapterTitle(outro)).font(.system(.body, design: .serif)).italic().foregroundStyle(Theme.inkSoft)
                }
            }
            .padding(24)
        }
        .screenBackground()
        .safeAreaInset(edge: .bottom) {
            Group {
                if finished {
                    Button("Zurück zur Karte") { dismiss() }.buttonStyle(.duett())
                } else if solved {
                    Button("Szene abschließen") { complete() }
                        .buttonStyle(.duett())
                        .disabled(!scene.choices.isEmpty && choice == nil)
                        .accessibilityIdentifier("story.complete")
                }
            }
            .padding(20)
        }
    }

    private func optionButton(_ i: Int, _ option: StoryOption) -> some View {
        let revealed = picked != nil
        let state: OptionState = !revealed ? .idle : option.correct ? .correct : (picked == i ? .wrong : .idle)
        return Button {
            guard !solved else { return }
            picked = i
            model.speech.speak(option.script)
            if option.correct {
                solved = true
                Feedback.success()
            } else {
                Feedback.error()
                Task {
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    picked = nil
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(option.script).font(Theme.thai(22)).foregroundStyle(Theme.ink)
                if model.progress.profile.showRomanization {
                    Text(option.romanization).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                if revealed && (option.correct || picked == i) {
                    Text(option.meaning).font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(state.fill, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(state.stroke, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("story.option.\(i)")
    }

    private func complete() {
        Task {
            await model.couple.completeStoryScene(chapterID: chapter.id, sceneID: scene.id, choiceID: choice?.id,
                                                  sceneTitle: scene.title)
            model.progress.recordStoryScene()
            withAnimation { finished = true }
            Feedback.celebrate()
            await model.afterActivity()
        }
    }
}
