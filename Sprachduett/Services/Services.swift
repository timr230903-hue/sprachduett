import AudioToolbox
import DuettContent
import DuettCore
import Foundation
import UIKit
@preconcurrency import UserNotifications
import WidgetKit

// MARK: - Content

enum ContentService {
    /// `Content`-Ordner im App-Bundle (Ordnerreferenz aus project.yml).
    static var bundleRoot: URL? {
        Bundle.main.url(forResource: "Content", withExtension: nil)
    }

    static func loadDefaultPack() -> ContentPack? {
        guard let root = bundleRoot else { return nil }
        do {
            return try ContentLoader.load(root: root)
        } catch {
            print("Content-Pack konnte nicht geladen werden: \(error)")
            return nil
        }
    }

    static func packFolder(_ pack: ContentPack) -> URL? {
        guard let root = bundleRoot, let index = try? ContentLoader.index(at: root),
              let entry = index.packs.first(where: { $0.id == pack.manifest.id }) else { return nil }
        return root.appendingPathComponent(entry.path, isDirectory: true)
    }
}

// MARK: - Haptik & Sound

@MainActor
enum Feedback {
    static var hapticsEnabled = true
    static var soundsEnabled = true

    static func success() {
        if hapticsEnabled { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        if soundsEnabled { AudioServicesPlaySystemSound(1057) }
    }

    static func error() {
        if hapticsEnabled { UINotificationFeedbackGenerator().notificationOccurred(.error) }
        if soundsEnabled { AudioServicesPlaySystemSound(1053) }
    }

    static func tap() {
        if hapticsEnabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    }

    static func celebrate() {
        if hapticsEnabled { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
        if soundsEnabled { AudioServicesPlaySystemSound(1025) }
    }
}

// MARK: - Benachrichtigungen

@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let reminderID = "daily-reminder"
    private let center = UNUserNotificationCenter.current()
    var isEnabled = true

    func configure() {
        center.delegate = self
    }

    func requestAuthorization() async -> Bool {
        guard isEnabled else { return false }
        return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Tägliche Erinnerung zur Wunschzeit. Wird nach dem Lernen auf morgen verschoben.
    func scheduleDailyReminder(hour: Int, minute: Int, enabled: Bool, learnedToday: Bool, partnerName: String?,
                               languageName: String) {
        guard isEnabled else { return }
        center.removePendingNotificationRequests(withIdentifiers: [Self.reminderID])
        guard enabled else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Zeit für dein Duett 🌅")
        if let partnerName {
            content.body = String(localized: "Ein paar Minuten \(languageName) – und die Paar-Serie mit \(partnerName) bleibt am Leben.")
        } else {
            content.body = String(localized: "Fünf Minuten \(languageName) halten deine Serie am Leben.")
        }
        content.sound = .default
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let trigger: UNNotificationTrigger
        if learnedToday {
            // heute schon gelernt → erst morgen erinnern
            let tomorrow = Calendar.duett.date(byAdding: .day, value: 1, to: .now) ?? .now
            var c = Calendar.duett.dateComponents([.year, .month, .day], from: tomorrow)
            c.hour = hour
            c.minute = minute
            trigger = UNCalendarNotificationTrigger(dateMatching: c, repeats: false)
        } else {
            trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        }
        center.add(UNNotificationRequest(identifier: Self.reminderID, content: content, trigger: trigger))
    }

    /// Lokale Benachrichtigung für Paar-Ereignisse (Stupser, Duell, Story).
    func notify(_ nudge: NudgeRecord, partnerName: String) {
        guard isEnabled else { return }
        let content = UNMutableNotificationContent()
        switch nudge.kind {
        case .nudge: content.title = String(localized: "\(partnerName) stupst dich an 👀")
        case .cheer: content.title = String(localized: "\(partnerName) 💛")
        case .duelInvite: content.title = String(localized: "Duell-Challenge ⚡️")
        case .storyTurn: content.title = String(localized: "Du bist dran in eurer Geschichte 📖")
        }
        content.body = nudge.message
        content.sound = .default
        content.threadIdentifier = "couple"
        center.add(UNNotificationRequest(identifier: "nudge-\(nudge.id)", content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

// MARK: - Widget-Brücke

enum WidgetBridge {
    static var appGroup: String {
        Bundle.main.object(forInfoDictionaryKey: "SprachduettAppGroup") as? String ?? "group.de.timroot.sprachduett"
    }

    static func write(_ snapshot: WidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: appGroup),
              let data = try? JSONEncoder().encode(snapshot) else { return }
        if let old = defaults.data(forKey: WidgetSnapshot.storageKey),
           let previous = try? JSONDecoder().decode(WidgetSnapshot.self, from: old) {
            var a = previous
            var b = snapshot
            a.updatedAt = .distantPast
            b.updatedAt = .distantPast
            if a == b { return }
        }
        defaults.set(data, forKey: WidgetSnapshot.storageKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
