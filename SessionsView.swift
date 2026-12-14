import SwiftUI

struct SessionsView: View {
    @EnvironmentObject var store: Store
    @State private var editing: ScheduledSession?

    private var availableIdeas: [ScheduledSession] {
        ScheduledSession.ideas.filter { idea in !store.state.schedules.contains { $0.name == idea.name } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Sessioni programmate")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                        .padding(.top, 8)

                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Attive").font(.title2.bold())
                            Text("In queste fasce orarie le app collegate sono bloccate.")
                                .foregroundStyle(.secondary)
                            if store.state.schedules.isEmpty {
                                Text("Nessuna sessione. Aggiungine una qui sotto o scegli un'idea.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            ForEach(store.state.schedules) { s in
                                ScheduleRow(session: s, isRunning: store.isRunning(s),
                                            onTap: { editing = s },
                                            onToggle: { store.setEnabled(s.id, $0) })
                            }
                            Button {
                                editing = ScheduledSession(name: "Nuova sessione", emoji: "🎯",
                                                           startMinute: 540, endMinute: 600,
                                                           weekdays: [2, 3, 4, 5, 6])
                            } label: {
                                Label("Nuova sessione", systemImage: "plus.circle.fill")
                            }
                            .buttonStyle(BigButtonStyle())
                        }
                    }

                    if !availableIdeas.isEmpty {
                        Card {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("Idee").font(.title2.bold())
                                ForEach(availableIdeas) { idea in
                                    HStack(spacing: 14) {
                                        Text(idea.emoji)
                                            .font(.title)
                                            .frame(width: 52, height: 52)
                                            .background(Circle().fill(Color(.systemGray6)))
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(idea.name).font(.headline)
                                            Text("\(idea.timeText) · \(idea.daysText)")
                                                .font(.subheadline).foregroundStyle(.secondary)
                                            XPBadge(xp: idea.xp)
                                        }
                                        Spacer()
                                        Button { store.addIdea(idea) } label: {
                                            Image(systemName: "plus")
                                                .font(.headline.bold())
                                                .foregroundStyle(.white)
                                                .frame(width: 48, height: 34)
                                                .background(Capsule().fill(Theme.blue))
                                        }
                                    }
                                    .padding(12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 18)
                                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                                            .foregroundStyle(Color(.systemGray4))
                                    )
                                }
                            }
                        }
                    }

                    Text("Durante una sessione, se apri un'app collegata Presente ti chiede di interrompere la sessione (−\(XPRules.breakPenalty) XP e giornata persa).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .background(alignment: .top) { HeaderBackground(height: 300) }
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $editing) { s in
                ScheduleEditor(session: s).environmentObject(store)
            }
        }
    }
}

struct ScheduleRow: View {
    let session: ScheduledSession
    let isRunning: Bool
    let onTap: () -> Void
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(spacing: 14) {
            Text(session.emoji)
                .font(.title)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color(.systemGray6)))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(session.name).font(.headline).lineLimit(1)
                    if isRunning {
                        Text("IN CORSO")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Theme.green))
                            .foregroundStyle(.white)
                    }
                }
                Text(session.timeText).font(.subheadline).foregroundStyle(.secondary)
                Text(session.daysText).font(.caption).foregroundStyle(.secondary)
                if !session.allowedApps.isEmpty {
                    Text("✅ Consentite: \(session.allowedApps.sorted().joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                XPBadge(xp: session.xp)
                Toggle("", isOn: Binding(get: { session.enabled }, set: { onToggle($0) }))
                    .labelsHidden()
                    .tint(Theme.blue)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(.systemGray6).opacity(0.6)))
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .opacity(session.enabled ? 1 : 0.55)
    }
}

struct ScheduleEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State var session: ScheduledSession
    @State private var confirmDelete = false

    private var isNew: Bool { !store.state.schedules.contains { $0.id == session.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nome") {
                    HStack {
                        TextField("🎯", text: $session.emoji)
                            .frame(width: 44)
                            .multilineTextAlignment(.center)
                        TextField("Nome della sessione", text: $session.name)
                    }
                }
                Section {
                    DatePicker("Inizia", selection: minutesBinding(\.startMinute), displayedComponents: .hourAndMinute)
                    DatePicker("Finisce", selection: minutesBinding(\.endMinute), displayedComponents: .hourAndMinute)
                } header: {
                    Text("Orario")
                } footer: {
                    if session.endMinute <= session.startMinute {
                        Text("Finisce il giorno dopo.")
                    }
                }
                Section("Giorni") {
                    WeekdayPicker(selection: $session.weekdays)
                }
                Section {
                    AllowedAppsList(selection: $session.allowedApps)
                } header: {
                    Text("App consentite")
                } footer: {
                    Text("Durante questa sessione queste app si aprono senza interruzioni. Le altre app collegate restano bloccate.")
                }
                Section {
                    HStack {
                        Text("Ricompensa")
                        Spacer()
                        Text("⚡️ \(session.xp) XP a sessione").bold()
                    }
                }
                if !isNew {
                    Section {
                        Button("Elimina sessione", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(isNew ? "Nuova sessione" : "Modifica")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        store.saveSchedule(session)
                        dismiss()
                    }
                    .disabled(session.weekdays.isEmpty || session.name.isEmpty)
                }
            }
            .confirmationDialog("Eliminare la sessione?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Elimina", role: .destructive) {
                    store.deleteSchedule(session.id)
                    dismiss()
                }
            }
        }
    }

    private func minutesBinding(_ kp: WritableKeyPath<ScheduledSession, Int>) -> Binding<Date> {
        Binding(
            get: { DateUtil.date(fromMinutes: session[keyPath: kp]) },
            set: { session[keyPath: kp] = DateUtil.minutes(from: $0) }
        )
    }
}

struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    var body: some View {
        HStack {
            ForEach(DateUtil.weekdayOrder, id: \.self) { d in
                let on = selection.contains(d)
                Button {
                    if on { selection.remove(d) } else { selection.insert(d) }
                } label: {
                    Text(DateUtil.weekdayLetter[d] ?? "")
                        .font(.headline)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(on ? Theme.sky : Color.clear))
                        .overlay(Circle().strokeBorder(on ? Color.clear : Theme.sky,
                                                       style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                        .foregroundStyle(on ? Color.white : Theme.sky)
                }
                .buttonStyle(.plain)
                if d != 1 { Spacer(minLength: 0) }
            }
        }
        .padding(.vertical, 4)
    }
}
