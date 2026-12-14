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
            total += max(0, now.timeIntervalSince(start) - pausedSeconds(key: a.key, now: now))
        }
        return max(0, total)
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
                             start: max(start, s.createdAt), end: end, isQuick: false, xp: s.xp,
                             allowedApps: s.allowedApps)
    }

    func activeSession(at now: Date = Date()) -> ActiveSession? {
        if let q = state.quick, now >= q.start, now < q.end {
            return ActiveSession(key: "quick", name: "Blocco rapido", emoji: "⚡️",
                                 start: q.start, end: q.end, isQuick: true, xp: q.xp,
                                 allowedApps: state.quickAllowed)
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
            subtractPauses(key: "quick", at: q.end, now: now)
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
                subtractPauses(key: o.key, at: o.end, now: now)
                addXP(o.xp, at: o.end)
                updateDay(o.end) { $0.sessionsCompleted += 1 }
            }
        }
        let cutoff = now.addingTimeInterval(-8 * 86400)
        state.processed = state.processed.filter { $0.value > cutoff }
        state.broken = state.broken.filter { $0.value > cutoff }
        // Le finestre scadute restano 15 minuti per mostrare «Tempo scaduto»
        state.allowedUntil = state.allowedUntil.filter { $0.value > now.addingTimeInterval(-900) }
        state.pauses = state.pauses.filter { $0.value.last > cutoff }
        if let p = state.pauseUntil, p <= now {
            state.pauseUntil = nil
            state.pauseKey = nil
        }
        processLeague(now: now)
        save()
    }

    func startQuick(minutes: Int) {
        let now = Date()
        let end = now.addingTimeInterval(Double(minutes * 60))
        let xp = XPRules.quick(minutes: minutes)
        state.quick = QuickSession(start: now, end: end, xp: xp)
        state.pauses["quick"] = nil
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
        subtractPauses(key: a.key, at: now, now: now)
        clearPause()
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
        if let a = activeSession(at: now) {
            if a.allowedApps.contains(name) { return false }
            if isPaused(now: now) { return false }
        }
        return true
    }

    // MARK: - Pause

    func isPaused(now: Date = Date()) -> Bool {
        guard let until = state.pauseUntil, until > now, let a = activeSession(at: now) else { return false }
        return state.pauseKey == a.key
    }

    func pauseRemaining(now: Date = Date()) -> Double {
        guard isPaused(now: now), let until = state.pauseUntil else { return 0 }
        return until.timeIntervalSince(now)
    }

    func pausesLeft(now: Date = Date()) -> Int {
        guard let a = activeSession(at: now) else { return 0 }
        return max(0, XPRules.maxPauses - (state.pauses[a.key]?.count ?? 0))
    }

    /// Secondi di pausa già trascorsi per una sessione (non contano come focus).
    func pausedSeconds(key: String, now: Date = Date()) -> Double {
        guard let info = state.pauses[key] else { return 0 }
        var secs = info.seconds
        if state.pauseKey == key, let until = state.pauseUntil, until > now {
            secs -= until.timeIntervalSince(now)
        }
        return max(0, secs)
    }

    private func subtractPauses(key: String, at d: Date, now: Date) {
        let secs = pausedSeconds(key: key, now: now)
        guard secs > 0 else { return }
        updateDay(d) { $0.focusSeconds = max(0, $0.focusSeconds - secs) }
        state.pauses[key] = nil
    }

    private func clearPause() {
        state.pauseUntil = nil
        state.pauseKey = nil
        Notifier.cancelNag(prefix: "pause")
    }

    func startPause(minutes: Int) {
        let now = Date()
        guard let a = activeSession(at: now), !isPaused(now: now), pausesLeft(now: now) > 0 else { return }
        let length = min(Double(minutes * 60), a.end.timeIntervalSince(now))
        var info = state.pauses[a.key] ?? PauseInfo()
        info.count += 1
        info.seconds += length
        info.last = now
        state.pauses[a.key] = info
        state.pauseUntil = now.addingTimeInterval(length)
        state.pauseKey = a.key
        save()
        Notifier.requestPermission()
        Notifier.scheduleNag(prefix: "pause", kind: "pause", app: "",
                             title: "⏸ Pausa finita",
                             firstBody: "Si torna al focus: \(a.emoji) \(a.name). Tocca per tornare.",
                             nagBody: "La pausa è finita da un po'. Torni al focus?",
                             at: now.addingTimeInterval(length))
    }

    func endPauseEarly() {
        let now = Date()
        guard isPaused(now: now), let key = state.pauseKey, let until = state.pauseUntil else { return }
        state.pauses[key]?.seconds -= until.timeIntervalSince(now)
        clearPause()
        save()
    }

    func setQuickAllowed(_ apps: Set<String>) {
        state.quickAllowed = apps
        save()
    }

    /// True se l'app ora è bloccata da una sessione attiva.
    func isBlocked(_ name: String, now: Date = Date()) -> Bool {
        guard let a = activeSession(at: now), !isPaused(now: now) else { return false }
        if let until = state.allowedUntil[name], until > now { return false }
        return !a.allowedApps.contains(name)
    }

    func requestIntercept(appName: String) {
        let name = canonicalName(appName)
        let now = Date()
        var kind = InterceptRequest.Kind.open
        if let until = state.allowedUntil[name], until <= now, now.timeIntervalSince(until) < 900 {
            kind = .expired
        }
        intercept = InterceptRequest(appName: name, kind: kind)
    }

    // MARK: - Tempo scaduto / fine pausa

    /// Risposta a una notifica (tocco o pulsante).
    func handleNotification(kind: String, app: String, action: String) {
        tick()
        switch (kind, action) {
        case ("expired", "STOP"):
            stopAfterExpiry(app)
            intercept = InterceptRequest(appName: app, kind: .praise)
        case ("expired", "CONTINUE"):
            continueAfterExpiry(app)
        case ("expired", _):
            intercept = InterceptRequest(appName: app, kind: .expired)
        case ("pause", "STOP"):
            stopAfterPause()
            intercept = InterceptRequest(appName: "", kind: .praise)
        case ("pause", "CONTINUE"):
            Notifier.cancelNag(prefix: "pause")
            breakActiveSession()
        case ("pause", _):
            intercept = InterceptRequest(appName: "", kind: .pauseEnded)
        default:
            break
        }
    }

    func stopAfterExpiry(_ app: String) {
        Notifier.cancelNag(prefix: "expired-\(app)")
        resist()
    }

    func continueAfterExpiry(_ app: String) {
        let now = Date()
        updateDay(now) { $0.failed = true }
        addXP(-XPRules.overLimitPenalty, at: now)
        allow(appName: app, minutes: 5)
    }

    func stopAfterPause() {
        Notifier.cancelNag(prefix: "pause")
        resist()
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
        Notifier.scheduleNag(prefix: "expired-\(appName)", kind: "expired", app: appName,
                             title: "⏰ Tempo scaduto su \(appName)",
                             firstBody: "I tuoi \(minutes) minuti sono finiti. Tocca: ti fermi o continui perdendo la streak?",
                             nagBody: "Sei ancora su \(appName)? Tocca per decidere.",
                             at: until)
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
