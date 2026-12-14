import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Profilo") {
                    TextField("Il tuo nome", text: Binding(get: { store.state.userName }, set: { store.setName($0) }))
                    LabeledContent("XP totali", value: "\(store.state.totalXP)")
                    LabeledContent("Lega", value: "\(League.tierEmoji[store.state.leagueTier]) \(League.tiers[store.state.leagueTier])")
                }

                Section("App") {
                    NavigationLink("App collegate (\(store.state.trackedApps.count))") { AppsSettingsView() }
                    NavigationLink("Configura Comandi Rapidi") { ShortcutGuideView() }
                }

                Section {
                    LabeledContent("Streak attuale", value: "\(store.streak) 🔥")
                    Button("Ripara la streak (−\(XPRules.restoreCost) XP)") { store.restoreStreak() }
                        .disabled(store.restorableDay == nil || store.state.totalXP < XPRules.restoreCost)
                } header: {
                    Text("Streak")
                } footer: {
                    if let d = store.restorableDay {
                        Text("Puoi recuperare la giornata persa del \(d.formatted(.dateTime.day().month(.wide).locale(DateUtil.it))).")
                    } else {
                        Text("Nessuna giornata persa negli ultimi 7 giorni.")
                    }
                }

                Section {
                    Button("Azzera tutti i dati", role: .destructive) { confirmReset = true }
                } footer: {
                    Text("Presente – versione personale 1.2 (pause, app consentite, tempo scaduto)")
                }
            }
            .navigationTitle("Profilo")
            .confirmationDialog("Azzerare tutto?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Azzera XP, streak, sessioni e app", role: .destructive) { store.resetAll() }
            }
        }
    }
}

struct AppsSettingsView: View {
    @EnvironmentObject var store: Store
    @State private var custom: TrackedApp?

    private var availablePresets: [TrackedApp] {
        TrackedApp.presets.filter { p in store.app(named: p.name) == nil }
    }

    var body: some View {
        List {
            Section {
                ForEach(store.state.trackedApps) { app in
                    NavigationLink {
                        AppEditor(app: app)
                    } label: {
                        HStack {
                            Text(app.emoji)
                            Text(app.name)
                            Spacer()
                            Text("max \(app.dailyLimit) al giorno").foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { store.deleteApps(at: $0) }
            } header: {
                Text("Collegate")
            } footer: {
                Text("Per ogni app qui serve un'automazione in Comandi Rapidi (vedi la guida).")
            }

            Section("Aggiungi") {
                ForEach(availablePresets) { p in
                    Button {
                        store.addPreset(p)
                    } label: {
                        HStack {
                            Text(p.emoji)
                            Text(p.name).foregroundStyle(Color.primary)
                            Spacer()
                            Image(systemName: "plus.circle.fill")
                        }
                    }
                }
                Button("Altra app…") {
                    custom = TrackedApp(name: "", emoji: "📱", dailyLimit: 5, urlScheme: "")
                }
            }
        }
        .navigationTitle("App collegate")
        .sheet(item: $custom) { app in
            NavigationStack {
                AppEditor(app: app)
            }
            .environmentObject(store)
        }
    }
}

struct AppEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var app: TrackedApp

    var body: some View {
        Form {
            Section {
                HStack {
                    TextField("📱", text: $app.emoji)
                        .frame(width: 44)
                        .multilineTextAlignment(.center)
                    TextField("Nome dell'app", text: $app.name)
                }
                Stepper("Aperture al giorno: \(app.dailyLimit)", value: $app.dailyLimit, in: 1...50)
            } header: {
                Text("App")
            } footer: {
                Text("Il nome deve essere uguale a quello che scrivi nel comando rapido.")
            }
            Section {
                TextField("es. instagram://", text: $app.urlScheme)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("Link per riaprirla")
            } footer: {
                Text("Serve per riaprire l'app quando scegli di continuare. Se lo lasci vuoto, la riapri tu dalla Home.")
            }
        }
        .navigationTitle(app.name.isEmpty ? "Nuova app" : app.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Salva") {
                    store.saveApp(app)
                    dismiss()
                }
                .disabled(app.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

struct ShortcutGuideView: View {
    @EnvironmentObject var store: Store
    @State private var copied: String?

    private let steps: [String] = [
        "Apri l'app Comandi Rapidi e vai nella scheda «Automazione». Tocca «+» (o «Nuova automazione»).",
        "Scegli «App», tocca «Scegli» e seleziona l'app da limitare (es. Instagram). Lascia spuntato «È aperta» e scegli «Esegui subito». Tocca «Avanti».",
        "Tocca «Nuovo comando rapido vuoto». Cerca «Presente» e aggiungi l'azione «Controlla app». Nel campo scrivi il nome dell'app esattamente come appare qui sotto.",
        "Aggiungi l'azione «Se». Come condizione deve risultare: «Se Risultato è vero» (Risultato = l'uscita di «Controlla app»).",
        "Dentro il «Se» (prima di «Altrimenti») aggiungi l'azione «Intervieni su app» di Presente e scrivi di nuovo il nome dell'app. Puoi eliminare il ramo «Altrimenti».",
        "Fatto! Ripeti per ogni app collegata. Prova ad aprire l'app: deve comparire Presente con la schermata «Respira»."
    ]

    var body: some View {
        List {
            Section {
                Text("Senza l'account sviluppatore a pagamento Presente non può bloccare le app da sola. Con Comandi Rapidi però compare ogni volta che apri un'app collegata e ti chiede se ti serve davvero.")
                    .font(.subheadline)
            }

            Section("Passaggi") {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Theme.blue))
                        Text(step)
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                ForEach(store.state.trackedApps) { app in
                    HStack {
                        Text(app.emoji)
                        Text(app.name).font(.headline)
                        Spacer()
                        Button(copied == app.name ? "Copiato ✓" : "Copia nome") {
                            UIPasteboard.general.string = app.name
                            copied = app.name
                        }
                        .buttonStyle(.bordered)
                    }
                }
            } header: {
                Text("Nomi da usare")
            } footer: {
                Text("Alternativa al passo 5: usa l'azione «Apri URL» con presente://intercept?app=NomeApp")
            }

            Section("Consigli") {
                Text("• Durante i minuti concessi l'app si riapre senza interruzioni.")
                Text("• Allo scadere ricevi una notifica: consenti le notifiche a Presente.")
                Text("• L'app va reinstallata con Sideloadly ogni 7 giorni: i tuoi dati restano se non la elimini prima.")
            }
            .font(.subheadline)
        }
        .navigationTitle("Comandi Rapidi")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct OnboardingView: View {
    @EnvironmentObject var store: Store
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer()
            Text("👋").font(.system(size: 64))
            Text("Benvenuto in Presente").font(.largeTitle.bold())
            VStack(alignment: .leading, spacing: 12) {
                Label("Fai sessioni di focus e guadagna XP", systemImage: "bolt.fill")
                Label("Tieni viva la streak ogni giorno", systemImage: "flame.fill")
                Label("Scala le leghe contro altri 19 giocatori", systemImage: "trophy.fill")
                Label("Presente compare quando apri un'app che vuoi limitare", systemImage: "hand.raised.fill")
            }
            .font(.headline)
            TextField("Come ti chiami?", text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
            Spacer()
            Button("Inizia") {
                Notifier.requestPermission()
                store.completeOnboarding(name: name)
            }
            .buttonStyle(BigButtonStyle())
        }
        .padding(28)
    }
}
