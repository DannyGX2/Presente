import Foundation
import Combine

/// Tutto lo stato dell'app, salvato in un file JSON sul telefono. Va usato sempre dal thread principale.
final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var state: AppState
    @Published var intercept: InterceptRequest?

    private let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("presente.json")
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode(AppState.self, from: data) {
            state = saved
        } else {
            state = AppState()
        }
        tick()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: - Giorni

    func stats(for d: Date) -> DayStats { state.days[DateUtil.key(d)] ?? DayStats() }
    var today: DayStats { stats(for: Date()) }

    private func updateDay(_ d: Date, _ change: (inout DayStats) -> Void) {
        let k = DateUtil.key(d)
        var s = state.days[k] ?? DayStats()
        change(&s)
        state.days[k] = s
    }

    private func addXP(_ n: Int, at d: Date = Date()) {
        state.totalXP = max(0, state.totalXP + n)
        updateDay(d) { $0.xp += n }
    }

    private func addFocus(from a: Date, to b: Date) {
        guard b > a else { return }
        var cur = a
        while cur < b {
            let nextDay = DateUtil.addDays(1, to: DateUtil.startOfDay(cur))
            let segEnd = min(nextDay, b)
            let secs = segEnd.timeIntervalSince(cur)
            updateDay(cur) { $0.focusSeconds += secs }
            cur = segEnd
        }
    }

    func liveFocusToday(now: Date = Date()) -> Double {
        var total = stats(for: now).focusSeconds
        if let a = activeSession(at: now) {
            let start = max(a.start, DateUtil.startOfDay(now))
            total += max(0, now.timeIntervalSince(start))
        }
        return total
    }

    func bestFocusSeconds(now: Date = Date()) -> Double {
        max(state.days.values.map(\.focusSeconds).max() ?? 0, liveFocusToday(now: now))
    }

    func status(for d: Date) -> DayStatus {
        let day = DateUtil.startOfDay(d)
        let todayStart = DateUtil.startOfDay(Date())
        if day > todayStart { return .future }
        if day < state.firstDay { return .before }
        let s = stats(for: day)
        if s.failed && !s.restored { return .failed }
        return day == todayStart ? .inProgress : .success
    }

    var streak: Int {
        var count = 0
        var d = DateUtil.startOfDay(Date())
        while d >= state.firstDay {
            let s = stats(for: d)
            if s.failed && !s.restored { break }
            count += 1
            d = DateUtil.addDays(-1, to: d)
        }
        return count
    }

    // MARK: - Sessioni

    private func occurrence(of s: ScheduledSession, dayOffset: Int, from now: Date) -> ActiveSession? {
        let day = DateUtil.addDays(dayOffset, to: DateUtil.startOfDay(now))
        let wd = DateUtil.cal.component(.weekday, from: day)
        guard s.weekdays.contains(wd) else { return nil }
        let start = day.addingTimeInterval(TimeInterval(s.startMinute * 60))
        let end = start.addingTimeInterval(TimeInterval(s.durationMinutes * 60))
        return ActiveSession(key: "\(s.id.uuidString)|\(DateUtil.key(day))", name: s.name, emoji: s.emoji,
                             start: max(start, s.createdAt), end: end, isQuick: false, xp: s.xp)
    }

    func activeSession(at now: Date = Date()) -> ActiveSession? {
        if let q = state.quick, now >= q.start, now < q.end {
            return ActiveSession(key: "quick", name: "Blocco rapido", emoji: "⚡️",
                                 start: q.start, end: q.end, isQuick: true, xp: q.xp)
        }
        for s in state.schedules where s.enabled {
            for off in [-1, 0] {
                if let o = occurrence(of: s, dayOffset: off, from: now),
                   o.start <= now, now < o.end, state.broken[o.key] == nil {
                    return o
                }
            }
        }
        return nil
    }

    func isRunning(_ s: ScheduledSession) -> Bool {
        activeSession()?.key.hasPrefix(s.id.uuidString) ?? false
    }

    /// Chiude le sessioni finite, assegna gli XP e aggiorna la lega.
    func tick(now: Date = Date()) {
        if let q = state.quick, q.end <= now {
            addFocus(from: q.start, to: q.end)
            addXP(q.xp, at: q.end)
            updateDay(q.end) { $0.sessionsCompleted += 1 }
            state.quick = nil
        }
        for s in state.schedules where s.enabled {
            for off in [-2, -1, 0] {
                guard let o = occurrence(of: s, dayOffset: off, from: now) else { continue }
                guard o.end <= now, o.end > s.createdAt,
                      state.processed[o.key] == nil, state.broken[o.key] == nil else { continue }
                state.processed[o.key] = o.end
                addFocus(from: o.start, to: o.end)
                addXP(o.xp, at: o.end)
                updateDay(o.end) { $0.sessionsCompleted += 1 }
            }
        }
        let cutoff = now.addingTimeInterval(-8 * 86400)
        state.processed = state.processed.filter { $0.value > cutoff }
        state.broken = state.broken.filter { $0.value > cutoff }
        state.allowedUntil = state.allowedUntil.filter { $0.value > now }
        processLeague(now: now)
        save()
    }

    func startQuick(minutes: Int) {
        let now = Date()
        let end = now.addingTimeInterval(Double(minutes * 60))
        let xp = XPRules.quick(minutes: minutes)
        state.quick = QuickSession(start: now, end: end, xp: xp)
        save()
        Notifier.requestPermission()
        Notifier.schedule(id: "quick-end", title: "Sessione completata! 🎉",
                          body: "Hai guadagnato \(xp) XP. Ottimo lavoro.", at: end)
    }

    func breakActiveSession() {
        let now = Date()
        guard let a = activeSession(at: now) else { return }
        if a.isQuick {
            state.quick = nil
            Notifier.cancel(id: "quick-end")
        } else {
            state.broken[a.key] = a.end
        }
        addFocus(from: a.start, to: now)
        addXP(-XPRules.breakPenalty, at: now)
        updateDay(now) { $0.failed = true }
        save()
    }

    func saveSchedule(_ s: ScheduledSession) {
        if let i = state.schedules.firstIndex(where: { $0.id == s.id }) {
            state.schedules[i] = s
        } else {
            var new = s
            new.createdAt = Date()
            state.schedules.append(new)
        }
        save()
    }

    func addIdea(_ idea: ScheduledSession) {
        var s = idea
        s.id = UUID()
        s.createdAt = Date()
        state.schedules.append(s)
        save()
    }

    func setEnabled(_ id: UUID, _ enabled: Bool) {
        guard let i = state.schedules.firstIndex(where: { $0.id == id }) else { return }
        state.schedules[i].enabled = enabled
        if enabled { state.schedules[i].createdAt = Date() }
        save()
    }

    func deleteSchedule(_ id: UUID) {
        state.schedules.removeAll { $0.id == id }
        save()
    }

    // MARK: - Intercettazione app

    func app(named name: String) -> TrackedApp? {
        state.trackedApps.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    func opensToday(_ name: String) -> Int { today.opens[name] ?? 0 }

    /// Restituisce il nome "ufficiale" dell'app; se non esiste la aggiunge.
    @discardableResult
    func canonicalName(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let a = app(named: t) { return a.name }
        let preset = TrackedApp.presets.first(where: { $0.name.caseInsensitiveCompare(t) == .orderedSame })
        var new = preset ?? TrackedApp(name: t.isEmpty ? "App" : t, emoji: "📱", dailyLimit: 10, urlScheme: "")
        new.id = UUID()
        state.trackedApps.append(new)
        save()
        return new.name
    }

    /// Chiamata dal comando rapido: true = Presente deve intervenire.
    func shouldIntercept(appName: String, now: Date = Date()) -> Bool {
        tick(now: now)
        let name = canonicalName(appName)
        if let until = state.allowedUntil[name], until > now { return false }
        return true
    }

    func requestIntercept(appName: String) {
        intercept = InterceptRequest(appName: canonicalName(appName))
    }

    func handle(url: URL) {
        guard url.scheme == "presente" else { return }
        if url.host == "intercept",
           let app = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "app" })?.value {
            requestIntercept(appName: app)
        }
    }

    func resist() {
        addXP(XPRules.resist)
        updateDay(Date()) { $0.resisted += 1 }
        save()
    }

    func allow(appName: String, minutes: Int) {
        let now = Date()
        let until = now.addingTimeInterval(Double(minutes * 60))
        state.allowedUntil[appName] = until
        updateDay(now) { $0.opens[appName, default: 0] += 1 }
        if let a = app(named: appName), opensToday(appName) > a.dailyLimit {
            updateDay(now) { $0.failed = true }
            addXP(-XPRules.overLimitPenalty, at: now)
        }
        save()
        Notifier.requestPermission()
        Notifier.schedule(id: "allowed-\(appName)", title: "⏰ Tempo scaduto",
                          body: "I tuoi \(minutes) minuti su \(appName) sono finiti. Chiudila!", at: until)
    }

    // MARK: - Missione del giorno e streak

    var questsDone: Int {
        let t = today
        return [t.reviewed, t.sessionsCompleted >= 1, t.resisted >= 3].filter { $0 }.count
    }

    func markReviewed() {
        updateDay(Date()) { $0.reviewed = true }
        save()
    }

    func claimReward() {
        guard questsDone == 3, !today.rewardClaimed else { return }
        addXP(XPRules.questReward)
        updateDay(Date()) { $0.rewardClaimed = true }
        save()
    }

    var restorableDay: Date? {
        let todayStart = DateUtil.startOfDay(Date())
        for i in 0..<7 {
            let d = DateUtil.addDays(-i, to: todayStart)
            if d < state.firstDay { break }
            let s = stats(for: d)
            if s.failed && !s.restored { return d }
        }
        return nil
    }

    func restoreStreak() {
        guard let d = restorableDay, state.totalXP >= XPRules.restoreCost else { return }
        addXP(-XPRules.restoreCost)
        updateDay(d) { $0.restored = true }
        save()
    }

    // MARK: - Lega

    func weeklyXP(weekStart: Date) -> Int {
        var sum = 0
        for i in 0..<7 { sum += stats(for: DateUtil.addDays(i, to: weekStart)).xp }
        return max(0, sum)
    }

    private func processLeague(now: Date) {
        let current = DateUtil.weekStart(now)
        guard var last = state.lastLeagueWeek else {
            state.lastLeagueWeek = current
            return
        }
        var loops = 0
        while last < current && loops < 12 {
            let end = DateUtil.addDays(7, to: last)
            let table = League.standings(weekStart: last, tier: state.leagueTier,
                                         userXP: weeklyXP(weekStart: last),
                                         userName: state.userName, now: end)
            let rank = (table.firstIndex { $0.isUser } ?? 0) + 1
            if rank <= League.promoteCount && state.leagueTier < League.tiers.count - 1 {
                state.leagueTier += 1
                state.leagueMessage = "Settimana chiusa al \(rank)° posto: sei salito in Lega \(League.tiers[state.leagueTier])! 🎉"
            } else if rank > table.count - League.demoteCount && state.leagueTier > 0 {
                state.leagueTier -= 1
                state.leagueMessage = "Settimana chiusa al \(rank)° posto: sei sceso in Lega \(League.tiers[state.leagueTier]). Si riparte! 💪"
            } else {
                state.leagueMessage = "Settimana chiusa al \(rank)° posto: resti in Lega \(League.tiers[state.leagueTier])."
            }
            last = end
            loops += 1
        }
        state.lastLeagueWeek = max(last, current)
    }

    func dismissLeagueMessage() {
        state.leagueMessage = nil
        save()
    }

    // MARK: - Impostazioni

    func completeOnboarding(name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        state.userName = n.isEmpty ? "Tu" : n
        state.onboarded = true
        save()
    }

    func setName(_ name: String) {
        state.userName = name
        save()
    }

    func saveApp(_ app: TrackedApp) {
        if let i = state.trackedApps.firstIndex(where: { $0.id == app.id }) {
            state.trackedApps[i] = app
        } else {
            state.trackedApps.append(app)
        }
        save()
    }

    func addPreset(_ preset: TrackedApp) {
        var a = preset
        a.id = UUID()
        state.trackedApps.append(a)
        save()
    }

    func deleteApps(at offsets: IndexSet) {
        for i in offsets.sorted(by: >) where i < state.trackedApps.count {
            state.trackedApps.remove(at: i)
        }
        save()
    }

    func resetAll() {
        var fresh = AppState()
        fresh.onboarded = true
        fresh.userName = state.userName
        state = fresh
        save()
    }
}
