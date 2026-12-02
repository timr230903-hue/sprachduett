import DuettContent
import DuettCore
import SwiftUI

/// Das Herz der App: beide Figuren, Serien, Wochen-Duell, gemeinsames Ziel, Challenges.
struct DuettView: View {
    @Environment(AppModel.self) private var model
    @State private var activeSession: SessionViewModel?
    @State private var showCouchSetup = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if model.couple.partner != nil {
                        pairedContent
                    } else {
                        PairingCard()
                    }
                    couchCard
                }
                .padding(20)
            }
            .screenBackground()
            .navigationTitle("Duett")
            .refreshable { await model.afterActivity() }
            .fullScreenCover(item: $activeSession) { session in
                SessionView(session: session) { finished in model.finish(finished) }
                    .environment(model)
            }
            .sheet(isPresented: $showCouchSetup) {
                CouchSetupView { names in
                    showCouchSetup = false
                    let lessons = Array(model.progress.completedLessonIDs.isEmpty
                                        ? model.pack.pathLessons.prefix(3).map(\.id)
                                        : model.pack.pathLessons.filter { model.progress.completedLessonIDs.contains($0.id) }.map(\.id))
                    let ex = model.generator.couch(lessonIDs: lessons, seed: UInt64(Date.now.timeIntervalSince1970))
                    activeSession = SessionViewModel(kind: .couch(names: names), exercises: ex)
                }
                .environment(model)
                .presentationDetents([.medium])
            }
        }
    }

    @ViewBuilder
    private var pairedContent: some View {
        let s = model.summary
        let partner = model.couple.partner
        VStack(spacing: 16) {
            CoupleAvatars(me: model.myAvatar, partner: model.partnerAvatar, size: 92,
                          meMood: s.meLearnedToday ? .happy : .sleepy,
                          partnerMood: s.partnerLearnedToday ? .happy : .sleepy)
            HStack(alignment: .top) {
                memberColumn(name: model.progress.profile.name, streak: model.progress.streak, learned: s.meLearnedToday)
                VStack(spacing: 4) {
                    Image(systemName: "heart.fill").font(.title).foregroundStyle(Theme.coral)
                    Text("\(s.coupleStreak)").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(Theme.ink)
                    Text("Paar-Serie").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                .frame(maxWidth: .infinity)
                memberColumn(name: partner?.displayName ?? "", streak: partner?.streak ?? 0, learned: s.partnerLearnedToday)
            }
            if model.couple.isSimulated {
                Label("Simulierter Partner (Debug)", systemImage: "ladybug.fill")
                    .font(.duettCaption).foregroundStyle(Theme.orchid)
            }
        }
        .frame(maxWidth: .infinity)
        .duettCard()

        WeeklyDuelCard(summary: s, partnerName: partner?.displayName ?? "")

        CoupleGoalCard(summary: s)

        nudgeCard(partnerName: partner?.displayName ?? "", partnerLearned: s.partnerLearnedToday)

        NavigationLink { WritingHubView() } label: {
            HStack(spacing: 14) {
                Image(systemName: "pencil.and.scribble").font(.title).foregroundStyle(Theme.orchid)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Schreiben zu zweit").font(.duettHeadline).foregroundStyle(Theme.ink)
                    Text("Texte schreiben und euch gegenseitig korrigieren").font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.inkSoft)
            }
            .duettCard(padding: 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("duett.writing")

        DuelSection { duel in play(duel) }
    }

    private func memberColumn(name: String, streak: Int, learned: Bool) -> some View {
        VStack(spacing: 6) {
            Text(name).font(.duettHeadline).foregroundStyle(Theme.ink).lineLimit(1)
            Label("\(streak)", systemImage: "flame.fill").font(.duettBody).foregroundStyle(Theme.coral)
            Label(learned ? "heute ✓" : "heute offen", systemImage: learned ? "checkmark.circle.fill" : "moon.zzz.fill")
                .font(.duettCaption)
                .foregroundStyle(learned ? Theme.success : Theme.inkSoft)
        }
        .frame(maxWidth: .infinity)
    }

    private func nudgeCard(partnerName: String, partnerLearned: Bool) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "hand.point.right.fill").font(.title).foregroundStyle(Theme.sunset)
            VStack(alignment: .leading, spacing: 2) {
                Text("Anstupsen").font(.duettHeadline).foregroundStyle(Theme.ink)
                Text(partnerLearned ? "\(partnerName) war heute schon fleißig." : "Erinnere \(partnerName) liebevoll ans Lernen.")
                    .font(.duettCaption).foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            Button {
                Task { await model.sendNudge() }
            } label: {
                Text("👀 Stups").font(.duettHeadline).padding(.horizontal, 14).padding(.vertical, 10)
                    .background(Theme.sunset.opacity(0.2), in: Capsule()).foregroundStyle(Theme.ink)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("duett.nudge")
        }
        .duettCard(padding: 14)
    }

    private var couchCard: some View {
        Button { showCouchSetup = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "sofa.fill").font(.title).foregroundStyle(Theme.lagoon)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Couch-Modus").font(.duettHeadline).foregroundStyle(Theme.ink)
                    Text("Ein iPhone, zwei Köpfe, abwechselnde Fragen – ohne Wertung.")
                        .font(.duettCaption).foregroundStyle(Theme.inkSoft)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.inkSoft)
            }
            .duettCard(padding: 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("duett.couch")
    }

    private func play(_ duel: DuelRecord) {
        let ex = model.generator.duel(lessonIDs: duel.lessonIDs, seed: duel.seed)
        guard !ex.isEmpty else { return }
        activeSession = SessionViewModel(kind: .duel(duel), exercises: ex)
    }
}

// MARK: - Wochen-Duell

struct WeeklyDuelCard: View {
    var summary: CoupleSummary
    var partnerName: String
    @Environment(AppModel.self) private var model

    var body: some View {
        let mine = summary.myAdjustedWeekXP
        let theirs = summary.partnerAdjustedWeekXP
        let total = max(1, mine + theirs)
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Wochen-Duell", symbol: "trophy.fill")
            GeometryReader { geo in
                HStack(spacing: 4) {
                    Capsule().fill(Theme.coral.gradient)
                        .frame(width: max(24, geo.size.width * CGFloat(mine) / CGFloat(total) - 2))
                    Capsule().fill(Theme.lagoon.gradient)
                }
            }
            .frame(height: 18)
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: mine)
            HStack {
                Text("Du: \(mine) XP").font(.duettBody).foregroundStyle(Theme.coral)
                Spacer()
                Text("\(partnerName): \(theirs) XP").font(.duettBody).foregroundStyle(Theme.lagoon)
            }
            Text(statusText).font(.duettCaption).foregroundStyle(Theme.inkSoft)
            if summary.handicapActive {
                Label("Handicap aktiv: Wer zurückliegt, bekommt einen XP-Bonus.", systemImage: "scalemass.fill")
                    .font(.duettCaption).foregroundStyle(Theme.orchid)
            }
        }
        .duettCard()
    }

    private var statusText: String {
        let daysLeft = 7 - ((Calendar.duett.component(.weekday, from: .now) + 5) % 7) - 1
        switch summary.weeklyOutcome {
        case .tie?, nil: return String(localized: "Gleichstand – noch \(daysLeft) Tage bis Sonntag.")
        case .leading(let id, let by)?:
            return id == summary.me.memberID
                ? String(localized: "Du führst mit \(by) XP. Noch \(daysLeft) Tage!")
                : String(localized: "\(partnerName) führt mit \(by) XP. Hol auf!")
        }
    }
}

struct CoupleGoalCard: View {
    var summary: CoupleSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Gemeinsames Wochenziel", symbol: "star.circle.fill")
            ProgressCapsule(value: Double(summary.coupleWeekXP) / Double(max(1, summary.coupleWeekGoal)), tint: Theme.orchid, height: 14)
            HStack {
                Text("\(summary.coupleWeekXP) / \(summary.coupleWeekGoal) XP").font(.duettBody).foregroundStyle(Theme.ink)
                Spacer()
                Text(summary.coupleGoalReached ? "Geschafft! 🎉" : "Belohnung: Bonus-Kapitel")
                    .font(.duettCaption).foregroundStyle(summary.coupleGoalReached ? Theme.success : Theme.inkSoft)
            }
        }
        .duettCard()
    }
}

// MARK: - Duell-Challenges

struct DuelSection: View {
    var onPlay: (DuelRecord) -> Void
    @Environment(AppModel.self) private var model
    @State private var creating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Duell-Challenges", symbol: "bolt.fill")
            Text("10 identische Fragen. Ihr spielt nacheinander – wer mehr richtig hat (oder schneller ist), gewinnt.")
                .font(.duettCaption).foregroundStyle(Theme.inkSoft)
            Button {
                Task {
                    creating = true
                    let duel = await model.couple.createDuel(lessonIDs: model.duelLessonIDs(),
                                                             packVersion: model.pack.manifest.version)
                    creating = false
                    onPlay(duel)
                }
            } label: {
                Label(creating ? "Wird erstellt …" : "Neue Challenge starten", systemImage: "bolt.heart.fill")
            }
            .buttonStyle(.duett())
            .disabled(creating)
            .accessibilityIdentifier("duel.new")

            ForEach(model.couple.duels.prefix(8)) { duel in
                DuelRow(duel: duel, status: model.couple.snapshot.status(of: duel, me: model.couple.myID)) {
                    onPlay(duel)
                }
            }
        }
        .duettCard()
    }
}

struct DuelRow: View {
    var duel: DuelRecord
    var status: DuelStatus
    var onPlay: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            TrophyIcon(kind: "duel", size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(duel.createdBy == model.couple.myID ? "Deine Challenge" : "Challenge von \(model.couple.partner?.displayName ?? "")")
                    .font(.duettBody).foregroundStyle(Theme.ink)
                Text(duel.createdAt.formatted(.relative(presentation: .named))).font(.duettCaption).foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            switch status {
            case .waitingForMe:
                Button("Spielen", action: onPlay)
                    .font(.duettHeadline)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Theme.coral, in: Capsule()).foregroundStyle(.white)
                    .buttonStyle(.plain)
            case .waitingForPartner(let score):
                Text("\(score)/10 · wartet").font(.duettCaption).foregroundStyle(Theme.inkSoft)
            case .finished(let mine, let theirs, let won):
                VStack(alignment: .trailing) {
                    Text("\(mine) : \(theirs)").font(.duettHeadline).foregroundStyle(Theme.ink)
                    Text(won == true ? "Gewonnen 🏆" : won == false ? "Verloren" : "Unentschieden")
                        .font(.duettCaption).foregroundStyle(won == true ? Theme.success : Theme.inkSoft)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Couch-Modus

struct CouchSetupView: View {
    var onStart: ([String]) -> Void
    @Environment(AppModel.self) private var model
    @State private var first = ""
    @State private var second = ""

    var body: some View {
        VStack(spacing: 18) {
            Text("Couch-Modus").font(.duettTitle).foregroundStyle(Theme.ink)
            Text("Reicht das iPhone abwechselnd weiter. Es gibt keine Punkte – nur gemeinsames Lernen.")
                .font(.duettBody).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            TextField("Name 1", text: $first).textFieldStyle(.roundedBorder)
            TextField("Name 2", text: $second).textFieldStyle(.roundedBorder)
            Button("Los geht's") {
                onStart([first.isEmpty ? "1" : first, second.isEmpty ? "2" : second])
            }
            .buttonStyle(.duett())
            .accessibilityIdentifier("couch.start")
        }
        .padding(24)
        .onAppear {
            first = model.progress.profile.name
            second = model.couple.partner?.displayName ?? ""
        }
    }
}
