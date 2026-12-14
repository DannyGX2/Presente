import SwiftUI
import Combine
import UIKit
import UserNotifications

/// Riceve i tocchi sulle notifiche (anche sui pulsanti) e li passa allo Store.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifier.registerCategories()
        return true
    }

    // Notifica arrivata mentre Presente è aperta: mostra subito la schermata.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let info = notification.request.content.userInfo
        let kind = info["kind"] as? String ?? ""
        let app = info["app"] as? String ?? ""
        if kind == "expired" || kind == "pause" {
            DispatchQueue.main.async {
                Store.shared.handleNotification(kind: kind, app: app, action: UNNotificationDefaultActionIdentifier)
            }
            completionHandler([])
        } else {
            completionHandler([.banner, .sound])
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let kind = info["kind"] as? String ?? ""
        let app = info["app"] as? String ?? ""
        let action = response.actionIdentifier
        DispatchQueue.main.async {
            Store.shared.handleNotification(kind: kind, app: app, action: action)
            completionHandler()
        }
    }
}

@main
struct PresenteApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = Store.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .onOpenURL { store.handle(url: $0) }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { store.tick() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    private let timer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
            SessionsView()
                .tabItem { Label("Sessioni", systemImage: "calendar.badge.clock") }
            LeagueView()
                .tabItem { Label("Lega", systemImage: "trophy.fill") }
            StatsView()
                .tabItem { Label("Statistiche", systemImage: "chart.bar.fill") }
            SettingsView()
                .tabItem { Label("Profilo", systemImage: "person.crop.circle") }
        }
        .tint(Theme.blue)
        .fullScreenCover(item: $store.intercept) { request in
            InterceptView(request: request)
                .environmentObject(store)
        }
        .sheet(isPresented: Binding(get: { !store.state.onboarded }, set: { _ in })) {
            OnboardingView()
                .environmentObject(store)
                .interactiveDismissDisabled()
        }
        .onReceive(timer) { _ in store.tick() }
    }
}
