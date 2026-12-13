import AppIntents

/// Azione per Comandi Rapidi: restituisce Vero se Presente deve intervenire.
struct CheckAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Controlla app"
    static var description = IntentDescription("Restituisce Vero se Presente deve intervenire prima che tu usi l'app.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Nome app", default: "Instagram")
    var appName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Controlla \(\.$appName)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        let result = Store.shared.shouldIntercept(appName: appName)
        return .result(value: result)
    }
}

/// Azione per Comandi Rapidi: apre Presente con la schermata "Ti serve davvero?".
struct InterceptAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Intervieni su app"
    static var description = IntentDescription("Apre Presente e ti chiede se vuoi davvero usare l'app.")
    static var openAppWhenRun: Bool = true

    @Parameter(title: "Nome app", default: "Instagram")
    var appName: String

    static var parameterSummary: some ParameterSummary {
        Summary("Intervieni su \(\.$appName)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        Store.shared.requestIntercept(appName: appName)
        return .result()
    }
}

struct PresenteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckAppIntent(),
            phrases: ["Controlla un'app con \(.applicationName)"],
            shortTitle: "Controlla app",
            systemImageName: "hand.raised.fill"
        )
    }
}
