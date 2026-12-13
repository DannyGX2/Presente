import SwiftUI
import Combine

@main
struct PresenteApp: App {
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
