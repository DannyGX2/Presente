import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var quickMinutes = 30
    @State private var confirmBreak = false
    @State private var showReview = false
    @State private var showQuickAllowed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    HStack {
                        Text("Presente")
                            .font(.title.bold())
                            .foregroundStyle(.white)
                        Spacer()
                        StreakPill(value: store.streak)
                        XPPill(value: store.state.totalXP)
                    }
                    .padding(.top, 8)

                    WeekStrip()

                    if let msg = store.state.leagueMessage {
                        Card {
                            HStack(alignment: .top) {
                                Text("🏆").font(.largeTitle)
                                Text(msg).font(.headline)
                                Spacer()
                                Button { store.dismissLeagueMessage() } label: {
                                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }

                    focusCard
                    appsCard
                    questCard

                    NavigationLink {
                        ShortcutGuideView()
                    } label: {
                        Card {
                            HStack {
                                Text("⚙️").font(.title2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Collega le app").font(.headline)
                                    Text("Configura Comandi Rapidi per far comparire Presente").font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .background(alignment: .top) { HeaderBackground(height: 380) }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showReview) {
                ReviewView().environmentObject(store)
            }
        }
    }

    // MARK: - Focus

    private var focusCard: some View {
        Card {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let now = context.date
                VStack(spacing: 16) {
                    if let active = store.activeSession(at: now) {
                        activeView(active, now: now)
                    } else {
                        idleView
                    }
                    Text("Focus oggi \(DateUtil.durationText(store.liveFocusToday(now: now))) · record \(DateUtil.durationText(store.bestFocusSeconds(now: now)))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .confirmationDialog("Interrompere la sessione?", isPresented: $confirmBreak, titleVisibility: .visible) {
            Button("Interrompi (−\(XPRules.breakPenalty) XP)", role: .destructive) {
                store.breakActiveSession()
            }
        } message: {
            Text("Oggi verrà segnato come giornata persa e la streak si interrompe. Se ti serve solo un momento, fai una pausa: gli XP restano.")
        }
        .sheet(isPresented: $showQuickAllowed) {
            QuickAllowedSheet().environmentObject(store)
        }
    }

    @ViewBuilder
    private func activeView(_ a: ActiveSession, now: Date) -> some View {
        let total = a.end.timeIntervalSince(a.start)
        let done = now.timeIntervalSince(a.start)
        let paused = store.isPaused(now: now)

        HStack(spacing: 10) {
            Text(a.emoji).font(.largeTitle)
            VStack(alignment: .leading, spacing: 2) {
                Text(a.name).font(.title3.bold())
                Text("Fino alle \(a.end.formatted(date: .omitted, time: .shortened))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            XPBadge(xp: a.xp)
        }
        Text("Tempo rimanente").font(.headline).foregroundStyle(.secondary)
        FlipDigits(seconds: Int(max(0, a.end.timeIntervalSince(now))))
        ProgressView(value: min(1, max(0, done / max(total, 1))))
            .tint(paused ? Color.orange : Theme.green)

        if paused {
            VStack(spacing: 10) {
                Text("⏸ In pausa: tutte le app sono libere per \(DateUtil.countdown(store.pauseRemaining(now: now)))")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                Button("Riprendi ora") { store.endPauseEarly() }
                    .buttonStyle(BigButtonStyle(color: Theme.green))
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.orange.opacity(0.12)))
        } else {
            let left = store.pausesLeft(now: now)
            if left > 0 {
                HStack(spacing: 10) {
                    Button("Pausa 5'") { store.startPause(minutes: 5) }
                        .buttonStyle(BigButtonStyle(color: Color.orange))
                    Button("Pausa 10'") { store.startPause(minutes: 10) }
                        .buttonStyle(BigButtonStyle(color: Color.orange))
                }
                Text("Pause rimaste in questa sessione: \(left) · gli XP restano")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Hai usato tutte le pause di questa sessione.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        Button("Interrompi sessione") { confirmBreak = true }
            .font(.subheadline.bold())
            .foregroundStyle(.red)
    }

    private var idleView: some View {
        VStack(spacing: 14) {
            Text("Pronto a concentrarti?").font(.title2.bold())
            HStack(spacing: 12) {
                Menu {
                    ForEach([15, 30, 45, 60, 90, 120, 180, 240], id: \.self) { m in
                        Button(DateUtil.minutesText(m)) { quickMinutes = m }
                    }
                } label: {
                    HStack {
                        Image(systemName: "timer").foregroundStyle(Theme.sky)
                        Text(DateUtil.minutesText(quickMinutes)).font(.title3.bold())
                        Image(systemName: "chevron.down").font(.caption.bold())
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(Capsule().fill(Color(.systemGray6)))
                }
                XPBadge(xp: XPRules.quick(minutes: quickMinutes))
            }
            Button { showQuickAllowed = true } label: {
                HStack {
                    Image(systemName: "checkmark.shield.fill").foregroundStyle(Theme.green)
                    Text(store.state.quickAllowed.isEmpty ? "Nessuna app consentita" : "App consentite: \(store.state.quickAllowed.sorted().joined(separator: ", "))")
                        .lineLimit(1)
                    Image(systemName: "chevron.right").font(.caption.bold())
                }
                .font(.subheadline)
                .foregroundStyle(.primary)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(Capsule().fill(Color(.systemGray6)))
            }
            Button {
                store.startQuick(minutes: quickMinutes)
            } label: {
                Label("Blocca ora", systemImage: "play.fill")
            }
            .buttonStyle(BigButtonStyle())
        }
    }

    // MARK: - App

    private var appsCard: some View {
        Card {
            TimelineView(.periodic(from: .now, by: 5)) { context in
                let now = context.date
                let sessionOn = store.activeSession(at: now) != nil
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("App collegate").font(.title3.bold())
                        Spacer()
                        NavigationLink {
                            AppsSettingsView()
                        } label: {
                            Image(systemName: "plus")
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 34)
                                .background(Capsule().fill(Theme.blue))
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(store.state.trackedApps) { app in
                            AppTile(app: app,
                                    opens: store.opensToday(app.name),
                                    blocked: store.isBlocked(app.name, now: now),
                                    sessionOn: sessionOn)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Missione

    private var questCard: some View {
        let t = store.today
        return Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Missione del giorno").font(.title3.bold())
                    Spacer()
                    Text("\(store.questsDone)/3 completate").font(.subheadline.bold())
                }
                ProgressView(value: Double(store.questsDone), total: 3).tint(Theme.blue)
                QuestRow(title: "Rivedi la giornata di ieri", done: t.reviewed) { showReview = true }
                QuestRow(title: "Completa una sessione focus", done: t.sessionsCompleted >= 1)
                QuestRow(title: "Resisti a 3 aperture (\(min(t.resisted, 3))/3)", done: t.resisted >= 3)
                if t.rewardClaimed {
                    Text("🎁 Ricompensa riscattata. Ci vediamo domani!")
                        .font(.subheadline.bold())
                        .foregroundStyle(.secondary)
                } else {
                    Button {
                        store.claimReward()
                    } label: {
                        HStack {
                            Text("🎁").font(.title2)
                            Text(store.questsDone == 3 ? "Riscatta +\(XPRules.questReward) XP" : "Ricompensa: +\(XPRules.questReward) XP")
                                .font(.headline)
                            Spacer()
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color(red: 1, green: 0.96, blue: 0.84)))
                        .foregroundStyle(.black)
                    }
                    .disabled(store.questsDone < 3)
                    .opacity(store.questsDone < 3 ? 0.6 : 1)
                }
            }
        }
    }
}

struct QuestRow: View {
    let title: String
    let done: Bool
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button(action: action) { row }.buttonStyle(.plain)
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(done ? Theme.green : Color(.systemGray3))
            Text(title)
                .strikethrough(done)
                .foregroundStyle(done ? Color.secondary : Color.primary)
            Spacer()
            if action != nil && !done {
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(done ? Theme.green.opacity(0.1) : Color(.systemGray6)))
    }
}

struct ReviewView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let y = DateUtil.addDays(-1, to: DateUtil.startOfDay(Date()))
        let s = store.stats(for: y)
        let status = store.status(for: y)
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text(status == .failed ? "❌" : (status == .before ? "🆕" : "✅")).font(.largeTitle)
                        Text(status == .failed ? "Ieri hai perso la giornata. Oggi si riparte!" :
                                (status == .before ? "Ieri non usavi ancora Presente." : "Ieri hai tenuto duro. Grande!"))
                            .font(.headline)
                    }
                }
                Section("Ieri") {
                    LabeledContent("Tempo in focus", value: DateUtil.durationText(s.focusSeconds))
                    LabeledContent("Sessioni completate", value: "\(s.sessionsCompleted)")
                    LabeledContent("Aperture concesse", value: "\(s.totalOpens)")
                    LabeledContent("Volte che hai resistito", value: "\(s.resisted)")
                    LabeledContent("XP guadagnati", value: "\(s.xp)")
                }
                if !s.opens.isEmpty {
                    Section("Aperture per app") {
                        ForEach(s.opens.sorted { $0.value > $1.value }, id: \.key) { item in
                            LabeledContent(item.key, value: "\(item.value)")
                        }
                    }
                }
            }
            .navigationTitle("Com'è andata ieri")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fatto") { dismiss() } }
            }
            .onAppear { store.markReviewed() }
        }
    }
}

struct AppTile: View {
    let app: TrackedApp
    let opens: Int
    let blocked: Bool
    let sessionOn: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                Text(app.emoji)
                    .font(.title)
                    .grayscale(blocked ? 1 : 0)
                    .opacity(blocked ? 0.45 : 1)
                if blocked {
                    Image(systemName: "lock.fill")
                        .font(.caption2.bold())
                        .foregroundStyle(.white)
                        .padding(3)
                        .background(Circle().fill(Color.black.opacity(0.7)))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.headline)
                    .lineLimit(1)
                    .foregroundStyle(blocked ? Color.secondary : Color.primary)
                if blocked {
                    Text("Bloccata").font(.caption.bold()).foregroundStyle(.secondary)
                } else if sessionOn {
                    Text("Consentita").font(.caption.bold()).foregroundStyle(Theme.green)
                } else {
                    Text("\(opens)/\(app.dailyLimit) aperture")
                        .font(.caption.bold())
                        .foregroundStyle(opens > app.dailyLimit ? Color.red : (opens == app.dailyLimit ? Color.orange : Theme.green))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(blocked ? Color(.systemGray4) : Color(.systemGray6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(sessionOn && !blocked ? Theme.green.opacity(0.6) : Color.clear, lineWidth: 2)
        )
    }
}

struct QuickAllowedSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    AllowedAppsList(selection: Binding(get: { store.state.quickAllowed },
                                                       set: { store.setQuickAllowed($0) }))
                } footer: {
                    Text("Durante il blocco rapido queste app si aprono senza interruzioni.")
                }
            }
            .navigationTitle("App consentite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fatto") { dismiss() } }
            }
        }
    }
}

/// Righe con un interruttore per ogni app collegata (da usare dentro un Form).
struct AllowedAppsList: View {
    @EnvironmentObject var store: Store
    @Binding var selection: Set<String>

    var body: some View {
        if store.state.trackedApps.isEmpty {
            Text("Non hai ancora collegato nessuna app.").foregroundStyle(.secondary)
        }
        ForEach(store.state.trackedApps) { app in
            Toggle(isOn: Binding(
                get: { selection.contains(app.name) },
                set: { on in
                    if on { selection.insert(app.name) } else { selection.remove(app.name) }
                }
            )) {
                HStack {
                    Text(app.emoji)
                    Text(app.name)
                }
            }
            .tint(Theme.green)
        }
    }
}
