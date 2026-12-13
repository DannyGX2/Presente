import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var quickMinutes = 30
    @State private var confirmBreak = false
    @State private var showReview = false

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
                    Text("Tempo in focus oggi").font(.title2.bold())
                    Text("Il tuo record: \(DateUtil.durationText(store.bestFocusSeconds(now: now)))")
                        .font(.subheadline.bold())
                        .foregroundStyle(Theme.blue)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Capsule().fill(Theme.blue.opacity(0.1)))
                    FlipDigits(seconds: Int(store.liveFocusToday(now: now)))
                    if let active = store.activeSession(at: now) {
                        activeBox(active, now: now)
                    } else {
                        startControls
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .confirmationDialog("Interrompere la sessione?", isPresented: $confirmBreak, titleVisibility: .visible) {
            Button("Interrompi (−\(XPRules.breakPenalty) XP)", role: .destructive) {
                store.breakActiveSession()
            }
        } message: {
            Text("Oggi verrà segnato come giornata persa e la streak si interrompe.")
        }
    }

    private func activeBox(_ a: ActiveSession, now: Date) -> some View {
        let total = a.end.timeIntervalSince(a.start)
        let done = now.timeIntervalSince(a.start)
        return VStack(spacing: 12) {
            HStack(spacing: 12) {
                Text(a.emoji).font(.largeTitle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(a.name).font(.headline)
                    Text("Fino alle \(a.end.formatted(date: .omitted, time: .shortened)) · mancano \(DateUtil.countdown(a.end.timeIntervalSince(now)))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                XPBadge(xp: a.xp)
            }
            ProgressView(value: min(1, max(0, done / max(total, 1))))
                .tint(Theme.green)
            Button("Interrompi sessione") { confirmBreak = true }
                .font(.subheadline.bold())
                .foregroundStyle(.red)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.green.opacity(0.1)))
    }

    private var startControls: some View {
        VStack(spacing: 14) {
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
                        let opens = store.opensToday(app.name)
                        HStack(spacing: 10) {
                            Text(app.emoji).font(.title)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).font(.headline).lineLimit(1)
                                Text("\(opens)/\(app.dailyLimit) aperture")
                                    .font(.caption.bold())
                                    .foregroundStyle(opens > app.dailyLimit ? Color.red : (opens == app.dailyLimit ? Color.orange : Theme.green))
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.systemGray6)))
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
