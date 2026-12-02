@preconcurrency import CloudKit
import SwiftData
import SwiftUI
import UIKit

@main
struct SprachduettApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: AppModel?
    private let container: ModelContainer
    private let config = LaunchConfig.current()

    init() {
        container = PersistenceSchema.makeContainer(inMemory: config.isUITest)
        if config.isUITest {
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let model {
                    RootView()
                        .environment(model)
                } else if let pack = ContentService.loadDefaultPack() {
                    LaunchView()
                        .onAppear {
                            let m = AppModel(config: config, container: container, pack: pack)
                            model = m
                            m.onLaunch()
                        }
                } else {
                    ContentUnavailableView("Inhalte fehlen", systemImage: "exclamationmark.triangle",
                                           description: Text("Das Sprachpaket konnte nicht geladen werden."))
                }
            }
            .modelContainer(container)
            .tint(Theme.coral)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: model?.didBecomeActive()
            case .background: model?.didEnterBackground()
            default: break
            }
        }
    }
}

struct LaunchView: View {
    var body: some View {
        ZStack {
            Theme.sand.ignoresSafeArea()
            DuettLogo(size: 120)
        }
    }
}

// MARK: - UIKit-Anbindung: Push und CloudKit-Einladungen

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        if LaunchConfig.current().cloudKitEnabled {
            application.registerForRemoteNotifications()
        }
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }

    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async
        -> UIBackgroundFetchResult {
        guard CKNotification(fromRemoteNotificationDictionary: userInfo) != nil else { return .noData }
        guard let model = AppModel.current else { return .noData }
        let changed = await model.handleRemoteNotification()
        return changed ? .newData : .noData
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Push-Registrierung fehlgeschlagen: \(error.localizedDescription)")
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        AppModel.current?.accept(share: cloudKitShareMetadata)
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let metadata = connectionOptions.cloudKitShareMetadata {
            // App wurde über den Einladungslink gestartet: warten, bis das Modell existiert.
            Task { @MainActor in
                for _ in 0..<50 {
                    if let model = AppModel.current {
                        model.accept(share: metadata)
                        return
                    }
                    try? await Task.sleep(nanoseconds: 100_000_000)
                }
            }
        }
    }
}
