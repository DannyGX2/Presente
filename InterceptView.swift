import SwiftUI

/// La schermata che compare quando apri un'app collegata.
struct InterceptView: View {
    @EnvironmentObject var store: Store
    @Environment(\.openURL) private var openURL
    let request: InterceptRequest

    enum Phase { case breathing, choice, done }

    @State private var phase: Phase = .breathing
    @State private var doneMessage = ""
    @State private var countdown = 5
    @State private var expand = false
    @State private var confirmBreak = false
    @State private var confirmContinue = false

    private var app: TrackedApp? { store.app(named: request.appName) }
    private var opens: Int { store.opensToday(request.appName) }
    private var limit: Int { app?.dailyLimit ?? 10 }
    private var topEmoji: String {
        switch request.kind {
        case .expired: return "⏰"
        case .pauseEnded: return "⏸"
        case .praise: return "🏆"
        case .open: return app?.emoji ?? "📱"
        }
    }

    var body: some View {
        ZStack {
            Theme.header.ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                Text(topEmoji).font(.system(size: 72))
                content
                Spacer()
            }
            .padding(24)
            .foregroundStyle(.white)
        }
        .task {
            switch request.kind {
            case .praise:
                finish("Ottima scelta! +\(XPRules.resist) XP 💪\nChiudi le altre app e torna a ciò che conta.")
            case .expired, .pauseEnded:
                phase = .choice
            case .open:
                if store.activeSession() == nil {
                    await breathe()
                } else {
                    phase = .choice
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .breathing:
            Text("Respira").font(.largeTitle.bold())
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 200, height: 200)
                    .scaleEffect(expand ? 1 : 0.55)
                Text("\(countdown)")
                    .font(.system(size: 56, weight: .black, design: .rounded))
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) { expand = true }
            }
            Text("Stai per aprire \(request.appName).\nTi serve davvero?")
                .font(.title3)
                .multilineTextAlignment(.center)
        case .choice:
            choiceView
        case .done:
            Text(doneMessage)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Button("Chiudi") { store.intercept = nil }
                .buttonStyle(BigButtonStyle(color: Color.white.opacity(0.25)))
        }
    }

    @ViewBuilder
    private var choiceView: some View {
        if request.kind == .expired {
            expiredView
        } else if request.kind == .pauseEnded {
            pauseEndedView
        } else {
            standardChoice
        }
    }

    @ViewBuilder
    private var expiredView: some View {
        Text("Tempo scaduto").font(.largeTitle.bold())
        Text("I minuti che ti eri dato per \(request.appName) sono finiti.")
            .font(.title3)
            .multilineTextAlignment(.center)
        Button("Mi fermo qui 💪  +\(XPRules.resist) XP") {
            store.stopAfterExpiry(request.appName)
            finish("Ottima scelta! +\(XPRules.resist) XP\nChiudi \(request.appName) e torna a ciò che conta.")
        }
        .buttonStyle(BigButtonStyle(color: Theme.green))
        Button("Continuo altri 5 minuti") { confirmContinue = true }
            .font(.subheadline.bold())
            .foregroundStyle(Color.white.opacity(0.85))
            .confirmationDialog("Continuare?", isPresented: $confirmContinue, titleVisibility: .visible) {
                Button("Continuo e perdo la streak (−\(XPRules.overLimitPenalty) XP)", role: .destructive) {
                    store.continueAfterExpiry(request.appName)
                    openApp(message: "Altri 5 minuti.\nApri \(request.appName) dalla Home.")
                }
            } message: {
                Text("Oggi verrà segnato come giornata persa.")
            }
    }

    @ViewBuilder
    private var pauseEndedView: some View {
        if let active = store.activeSession() {
            Text("Pausa finita").font(.largeTitle.bold())
            Text("Si torna a \(active.emoji) \(active.name)\nfino alle \(active.end.formatted(date: .omitted, time: .shortened))")
                .font(.title3)
                .multilineTextAlignment(.center)
            Button("Torno al focus 💪  +\(XPRules.resist) XP") {
                store.stopAfterPause()
                finish("Grande! +\(XPRules.resist) XP\nChiudi le altre app e torna a concentrarti.")
            }
            .buttonStyle(BigButtonStyle(color: Theme.green))
            Button("Continuo (interrompo la sessione)") { confirmBreak = true }
                .font(.subheadline.bold())
                .foregroundStyle(Color.white.opacity(0.85))
                .confirmationDialog("Interrompere la sessione?", isPresented: $confirmBreak, titleVisibility: .visible) {
                    Button("Interrompi (−\(XPRules.breakPenalty) XP)", role: .destructive) {
                        store.stopAfterPause()
                        store.breakActiveSession()
                        finish("Sessione interrotta.\nDomani si riparte!")
                    }
                } message: {
                    Text("Oggi verrà segnato come giornata persa e la streak si interrompe.")
                }
        } else {
            Text("La sessione è già finita. Ottimo lavoro! 🎉")
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Button("Chiudi") { store.intercept = nil }
                .buttonStyle(BigButtonStyle(color: Color.white.opacity(0.25)))
        }
    }

    @ViewBuilder
    private var standardChoice: some View {
        if let active = store.activeSession() {
            Text("Sei in sessione").font(.largeTitle.bold())
            Text("\(active.emoji) \(active.name)\nfino alle \(active.end.formatted(date: .omitted, time: .shortened))")
                .font(.title3)
                .multilineTextAlignment(.center)
            Button("Torna al focus 💪  +\(XPRules.resist) XP") {
                store.resist()
                finish("Grande! +\(XPRules.resist) XP\nOra chiudi e torna a ciò che stavi facendo.")
            }
            .buttonStyle(BigButtonStyle(color: Theme.green))
            let left = store.pausesLeft()
            if left > 0 {
                Text("Ti serve un attimo? Fai una pausa: gli XP restano (\(left) rimaste)")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    ForEach([5, 10], id: \.self) { m in
                        Button("Pausa \(m)'") {
                            store.startPause(minutes: m)
                            openApp(message: "Pausa di \(m) minuti iniziata.\nApri \(request.appName) dalla Home.")
                        }
                        .buttonStyle(BigButtonStyle(color: Color.orange))
                    }
                }
            }
            Button("Interrompi la sessione") { confirmBreak = true }
                .font(.subheadline.bold())
                .foregroundStyle(Color.white.opacity(0.85))
                .confirmationDialog("Interrompere la sessione?", isPresented: $confirmBreak, titleVisibility: .visible) {
                    Button("Interrompi e apri (−\(XPRules.breakPenalty) XP)", role: .destructive) {
                        store.breakActiveSession()
                        allow(5)
                    }
                } message: {
                    Text("Oggi verrà segnato come giornata persa e la streak si interrompe.")
                }
        } else {
            Text(request.appName).font(.largeTitle.bold())
            Text("Apertura \(opens + 1) di \(limit) oggi")
                .font(.headline)
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(0.2)))
            if opens >= limit {
                Text("⚠️ Hai già raggiunto il limite di oggi. Se la apri perdi la streak (−\(XPRules.overLimitPenalty) XP).")
                    .font(.subheadline.bold())
                    .multilineTextAlignment(.center)
            }
            Button("Non mi serve  +\(XPRules.resist) XP") {
                store.resist()
                finish("Bravo! +\(XPRules.resist) XP 🎉\nOra puoi chiudere Presente.")
            }
            .buttonStyle(BigButtonStyle(color: Theme.green))
            Text("Oppure aprila per…").font(.footnote)
            HStack(spacing: 10) {
                ForEach([5, 10, 15], id: \.self) { m in
                    Button("\(m) min") { allow(m) }
                        .buttonStyle(BigButtonStyle(color: Color.white.opacity(0.25)))
                }
            }
        }
    }

    private func breathe() async {
        for i in stride(from: 5, through: 1, by: -1) {
            countdown = i
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        phase = .choice
    }

    private func finish(_ message: String) {
        doneMessage = message
        phase = .done
    }

    private func allow(_ minutes: Int) {
        store.allow(appName: request.appName, minutes: minutes)
        openApp(message: "Hai \(minutes) minuti.\nApri \(request.appName) dalla Home.")
    }

    private func openApp(message: String) {
        if let scheme = app?.urlScheme, !scheme.isEmpty, let url = URL(string: scheme) {
            store.intercept = nil
            openURL(url)
        } else {
            finish(message)
        }
    }
}
