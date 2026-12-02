@preconcurrency import CloudKit
import DuettContent
import DuettCore
import Foundation
import Observation
import SwiftData
import SwiftUI

/// Startoptionen (Tests, Debug).
struct LaunchConfig {
    var isUITest = false
    var isUnitTest = false
    var simulatedPartner = false
    var skipOnboarding = false
    var cloudKitEnabled = false

    static func current() -> LaunchConfig {
        let args = ProcessInfo.processInfo.arguments
        let env = ProcessInfo.processInfo.environment
        var c = LaunchConfig()
        c.isUITest = args.contains("-uitest")
        c.isUnitTest = env["XCTestConfigurationFilePath"] != nil && !c.isUITest
        c.simulatedPartner = args.contains("-simulatedPartner") || UserDefaults.standard.bool(forKey: "debug.simulatedPartner")
        c.skipOnboarding = args.contains("-skipOnboarding")
        let flag = Bundle.main.object(forInfoDictionaryKey: "SprachduettCloudKitEnabled") as? String
        c.cloudKitEnabled = flag == "YES" && !c.isUITest && !c.isUnitTest
        return c
    }
}

struct BannerMessage: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var message: String
    var symbol: String
}

enum AppTab: Hashable {
    case learn, duett, story, trophies, profile
}

/// Zentrale App-Logik: verbindet Content, lokalen Lernstand, Paar-Sync und Dienste.
@MainActor
@Observable
final class AppModel {
    static var current: AppModel?

    let config: LaunchConfig
    let pack: ContentPack
    let generator: ExerciseGenerator
    let storyEngine: StoryEngine
    let progress: ProgressStore
    let couple: CoupleStore
    let speech: SpeechService
    let recognizer: SpeechRecognizerService
    let notifications = NotificationService()

    var selectedTab: AppTab = .learn
    var banner: BannerMessage?
    var celebration: String?
    private(set) var simulatedPartnerEnabled: Bool

    init(config: LaunchConfig, container: ModelContainer, pack: ContentPack) {
        self.config = config
        self.pack = pack
        generator = ExerciseGenerator(pack: pack)
        storyEngine = StoryEngine(chapters: pack.chapters)
        let progressStore = ProgressStore(context: container.mainContext)
        progress = progressStore
        speech = SpeechService(locale: pack.manifest.locale,
                               audio: BundledAudioProvider(packFolder: ContentService.packFolder(pack)))
        recognizer = SpeechRecognizerService(localeIdentifier: pack.manifest.locale)
        simulatedPartnerEnabled = config.simulatedPartner
        let sync: (any CoupleSyncing)?
        if config.simulatedPartner {
            sync = SimulatedCoupleSync(defaults: config.isUITest ? Self.ephemeralDefaults : .standard,
                                       chapters: pack.chapters, reactionDelay: config.isUITest ? 2 : 12)
        } else if config.cloudKitEnabled {
            sync = CloudKitCoupleSync()
        } else {
            sync = nil
        }
        couple = CoupleStore(myID: progressStore.profile.memberID, sync: sync,
                             cacheName: config.isUITest || config.isUnitTest ? "couple-test.json" : "couple.json")
        notifications.isEnabled = !config.isUITest && !config.isUnitTest
        if config.skipOnboarding, !progress.profile.onboardingCompleted {
            progress.profile.name = "Tester"
            progress.profile.onboardingCompleted = true
            progress.save()
        }
        couple.onIncoming = { [weak self] nudge in self?.handleIncoming(nudge) }
        Self.current = self
    }

    private static let ephemeralDefaults: UserDefaults = {
        let d = UserDefaults(suiteName: "uitest-\(UUID().uuidString)") ?? .standard
        return d
    }()

    // MARK: Lebenszyklus

    func onLaunch() {
        notifications.configure()
        applyFeedbackSettings()
        couple.startPolling()
        Task { await afterActivity() }
    }

    func didBecomeActive() {
        couple.startPolling()
        Task { await afterActivity() }
    }

    func didEnterBackground() {
        couple.stopPolling()
        updateWidget()
    }

    func applyFeedbackSettings() {
        Feedback.hapticsEnabled = progress.profile.hapticsEnabled && !config.isUITest
        Feedback.soundsEnabled = progress.profile.soundsEnabled && !config.isUITest
    }

    /// Nach jeder Aktivität: eigenen Stand teilen, Paar-Ereignisse auswerten, Widget und Erinnerung aktualisieren.
    func afterActivity() async {
        if couple.myID != progress.profile.memberID {
            // stabile CloudKit-ID übernehmen
            progress.profile.memberID = couple.myID
            progress.save()
        }
        if couple.isPaired {
            await couple.publish(member: progress.memberSnapshot(role: couple.role, pack: pack))
        }
        await couple.refresh()
        evaluateCoupleEvents()
        updateWidget()
        notifications.scheduleDailyReminder(hour: progress.profile.reminderHour, minute: progress.profile.reminderMinute,
                                            enabled: progress.profile.reminderEnabled, learnedToday: progress.learnedToday,
                                            partnerName: couple.partner?.displayName)
    }

    func handleRemoteNotification() async -> Bool {
        let changed = await couple.refresh()
        evaluateCoupleEvents()
        updateWidget()
        return changed
    }

    func accept(share metadata: CKShare.Metadata) {
        Task {
            await couple.accept(metadata)
            await afterActivity()
            showBanner(title: String(localized: "Ihr seid ein Duett! 💞"),
                       message: String(localized: "Ab jetzt lernt ihr zusammen."), symbol: "heart.fill")
        }
    }

    // MARK: Abgeleitet

    var me: MemberSnapshot { progress.memberSnapshot(role: couple.role, pack: pack) }

    var summary: CoupleSummary {
        CoupleSummary(me: me, partner: couple.partner, today: progress.today, week: progress.week)
    }

    var myAvatar: AvatarStyle { AvatarStyle(id: progress.profile.avatar) }
    var partnerAvatar: AvatarStyle? { couple.partner.map { AvatarStyle(id: $0.avatar) } }

    var weeklyGoalUnlocked: Bool { progress.profile.everReachedWeeklyGoal || summary.coupleGoalReached }

    var speechExercisesAvailable: Bool { recognizer.isSupported && !config.isUITest }

    /// Lektionen, die beide freigeschaltet haben (für faire Duelle).
    func duelLessonIDs() -> [String] {
        let mine = progress.completedLessonIDs
        let pool = pack.allLessons.filter { mine.contains($0.id) }
        let partnerCount = couple.partner?.lessonsCompleted ?? pool.count
        let fair = pool.prefix(max(2, min(pool.count, partnerCount)))
        let ids = fair.map(\.id)
        return ids.isEmpty ? pack.allLessons.prefix(2).map(\.id) : ids
    }

    func chapterTitle(_ text: String) -> String {
        text.replacingOccurrences(of: "{A}", with: name(for: .a)).replacingOccurrences(of: "{B}", with: name(for: .b))
    }

    func name(for role: CoupleRole) -> String {
        if role == couple.role { return progress.profile.name.isEmpty ? String(localized: "Du") : progress.profile.name }
        return couple.partner?.displayName ?? String(localized: "Partner")
    }

    // MARK: Paar-Ereignisse

    private func handleIncoming(_ nudge: NudgeRecord) {
        let name = couple.partner?.displayName ?? String(localized: "Dein Partner")
        notifications.notify(nudge, partnerName: name)
        showBanner(title: name, message: nudge.message, symbol: nudge.kind == .duelInvite ? "bolt.fill" : "hand.wave.fill")
    }

    func showBanner(title: String, message: String, symbol: String) {
        banner = BannerMessage(title: title, message: message, symbol: symbol)
    }

    /// Wochen-Duell, Wochenziel, Duell-Siege und abgeschlossene Kapitel in Pokale umsetzen.
    func evaluateCoupleEvents() {
        guard let partner = couple.partner else { return }
        let s = summary
        // Wochenstand merken, damit die Woche nach dem Wechsel ausgewertet werden kann.
        let defaults = UserDefaults.standard
        let ledgerWeek = defaults.string(forKey: "weekly.week") ?? ""
        if !ledgerWeek.isEmpty, ledgerWeek != s.week.rawValue {
            let mine = defaults.integer(forKey: "weekly.me")
            let theirs = defaults.integer(forKey: "weekly.partner")
            let iWon: Bool? = mine == theirs ? nil : mine > theirs
            progress.settleWeek(previousWeek: WeekKey(rawValue: ledgerWeek), iWon: iWon, partnerName: partner.displayName)
            if iWon == true {
                celebration = String(localized: "Wochensieg! 🏆")
            }
        }
        defaults.set(s.week.rawValue, forKey: "weekly.week")
        defaults.set(s.myAdjustedWeekXP, forKey: "weekly.me")
        defaults.set(s.partnerAdjustedWeekXP, forKey: "weekly.partner")

        if s.coupleGoalReached, progress.trophy("goal-\(s.week.rawValue)") == nil {
            progress.profile.everReachedWeeklyGoal = true
            progress.addTrophy(id: "goal-\(s.week.rawValue)", kind: "goal", title: String(localized: "Wochenziel geschafft"),
                               detail: String(localized: "Gemeinsam \(s.coupleWeekXP) XP"))
            progress.save()
            showBanner(title: String(localized: "Gemeinsames Wochenziel! ⭐️"),
                       message: String(localized: "Ein Bonus-Kapitel der Story ist freigeschaltet."), symbol: "star.fill")
        }
        for duel in couple.finishedDuels {
            if case .finished(_, _, let iWon) = couple.snapshot.status(of: duel, me: couple.myID), iWon == true {
                progress.recordDuelWin(duelID: duel.duelID, partnerName: partner.displayName)
            }
        }
        for chapter in pack.chapters where storyEngine.isFinished(chapter, turns: couple.snapshot.storyTurns) {
            if progress.trophy("story-\(chapter.id)") == nil {
                progress.addTrophy(id: "story-\(chapter.id)", kind: "story", title: chapter.title,
                                   detail: String(localized: "Kapitel gemeinsam abgeschlossen"))
                progress.save()
            }
        }
        progress.evaluateAchievements(coupleStreak: s.coupleStreak, pack: pack)
    }

    func updateWidget() {
        let s = summary
        WidgetBridge.write(WidgetSnapshot(
            myName: progress.profile.name, myAvatar: progress.profile.avatar, myStreak: progress.streak,
            meLearnedToday: progress.learnedToday, partnerName: couple.partner?.displayName,
            partnerAvatar: couple.partner?.avatar, partnerStreak: couple.partner?.streak ?? 0,
            partnerLearnedToday: s.partnerLearnedToday, coupleStreak: s.coupleStreak,
            dayKey: progress.today.rawValue, updatedAt: .now))
    }

    // MARK: Aktionen

    func sendNudge() async {
        let name = progress.profile.name.isEmpty ? String(localized: "Dein Duett-Partner") : progress.profile.name
        let message = progress.learnedToday
            ? String(localized: "\(name) hat schon gelernt 👀 Jetzt du!")
            : String(localized: "\(name) denkt an dich – lernen wir heute zusammen? 💛")
        await couple.sendNudge(message: message)
        progress.recordNudge()
        Feedback.success()
        showBanner(title: String(localized: "Angestupst!"), message: String(localized: "Dein Partner bekommt eine Nachricht."),
                   symbol: "hand.point.right.fill")
    }

    func setSimulatedPartner(_ on: Bool) {
        UserDefaults.standard.set(on, forKey: "debug.simulatedPartner")
        simulatedPartnerEnabled = on
        if on {
            couple.use(SimulatedCoupleSync(chapters: pack.chapters))
        } else {
            couple.use(config.cloudKitEnabled ? CloudKitCoupleSync() : nil)
        }
        Task { await afterActivity() }
    }

    var simulator: SimulatedCoupleSync? { couple.sync as? SimulatedCoupleSync }
}
