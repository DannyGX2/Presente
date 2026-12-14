import Foundation

// MARK: - Regole XP

enum XPRules {
    /// Blocco rapido: 5 XP ogni 30 minuti
    static func quick(minutes: Int) -> Int { max(1, minutes / 6) }
    /// Sessione programmata: in base alla durata
    static func scheduled(minutes: Int) -> Int {
        if minutes <= 15 { return 1 }
        if minutes <= 60 { return 10 }
        return 25
    }
    static let resist = 2
    static let breakPenalty = 20
    static let overLimitPenalty = 5
    static let questReward = 15
    static let restoreCost = 100
    static let maxPauses = 2
}

// MARK: - App collegate

struct TrackedApp: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var emoji: String
    var dailyLimit: Int
    var urlScheme: String

    static let presets: [TrackedApp] = [
        TrackedApp(name: "Instagram", emoji: "📸", dailyLimit: 6, urlScheme: "instagram://"),
        TrackedApp(name: "TikTok", emoji: "🎵", dailyLimit: 4, urlScheme: "tiktok://"),
        TrackedApp(name: "YouTube", emoji: "▶️", dailyLimit: 6, urlScheme: "youtube://"),
        TrackedApp(name: "WhatsApp", emoji: "💬", dailyLimit: 20, urlScheme: "whatsapp://"),
        TrackedApp(name: "Telegram", emoji: "✈️", dailyLimit: 15, urlScheme: "tg://"),
        TrackedApp(name: "Snapchat", emoji: "👻", dailyLimit: 6, urlScheme: "snapchat://"),
        TrackedApp(name: "Facebook", emoji: "📘", dailyLimit: 4, urlScheme: "fb://"),
        TrackedApp(name: "X", emoji: "✖️", dailyLimit: 4, urlScheme: "twitter://"),
        TrackedApp(name: "Reddit", emoji: "👽", dailyLimit: 4, urlScheme: "reddit://"),
        TrackedApp(name: "Netflix", emoji: "🎬", dailyLimit: 2, urlScheme: "nflx://")
    ]
}

// MARK: - Sessioni

struct ScheduledSession: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var emoji: String
    var startMinute: Int
    var endMinute: Int
    /// Giorni della settimana come in Calendar: 1 = domenica ... 7 = sabato
    var weekdays: Set<Int>
    var enabled: Bool = true
    var createdAt: Date = Date()
    /// App che si possono aprire liberamente durante questa sessione
    var allowedApps: Set<String> = []

    var durationMinutes: Int {
        let d = endMinute - startMinute
        return d > 0 ? d : d + 1440
    }
    var xp: Int { XPRules.scheduled(minutes: durationMinutes) }
    var timeText: String { "\(DateUtil.timeText(startMinute)) – \(DateUtil.timeText(endMinute))" }
    var daysText: String {
        if weekdays.count == 7 { return "Tutti i giorni" }
        if weekdays == [2, 3, 4, 5, 6] { return "Feriali" }
        if weekdays == [1, 7] { return "Weekend" }
        if weekdays.isEmpty { return "Nessun giorno" }
        return DateUtil.weekdayOrder
            .filter { weekdays.contains($0) }
            .map { DateUtil.weekdayShort[$0] ?? "" }
            .joined(separator: " ")
    }

    static let ideas: [ScheduledSession] = [
        ScheduledSession(name: "Mattina Ninja", emoji: "🥷", startMinute: 480, endMinute: 690, weekdays: [2, 3, 4, 5, 6]),
        ScheduledSession(name: "Turbo Focus", emoji: "🧑‍💻", startMinute: 570, endMinute: 1020, weekdays: [2, 3, 4, 5, 6]),
        ScheduledSession(name: "Ora di cena", emoji: "🍽️", startMinute: 1110, endMinute: 1170, weekdays: Set(1...7)),
        ScheduledSession(name: "Guerriero del weekend", emoji: "⛳️", startMinute: 750, endMinute: 1080, weekdays: [1, 7]),
        ScheduledSession(name: "Allenamento", emoji: "💪", startMinute: 450, endMinute: 510, weekdays: [2, 4, 6]),
        ScheduledSession(name: "Meditazione", emoji: "🧘", startMinute: 540, endMinute: 555, weekdays: Set(1...7)),
        ScheduledSession(name: "Modalità notte", emoji: "🌙", startMinute: 1320, endMinute: 300, weekdays: Set(1...7))
    ]
}

extension ScheduledSession {
    enum CodingKeys: String, CodingKey {
        case id, name, emoji, startMinute, endMinute, weekdays, enabled, createdAt, allowedApps
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Sessione"
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "🎯"
        startMinute = try c.decodeIfPresent(Int.self, forKey: .startMinute) ?? 540
        endMinute = try c.decodeIfPresent(Int.self, forKey: .endMinute) ?? 600
        weekdays = try c.decodeIfPresent(Set<Int>.self, forKey: .weekdays) ?? []
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        allowedApps = try c.decodeIfPresent(Set<String>.self, forKey: .allowedApps) ?? []
    }
}

struct PauseInfo: Codable {
    var count: Int = 0
    var seconds: Double = 0
    var last: Date = Date()
}

struct QuickSession: Codable {
    var start: Date
    var end: Date
    var xp: Int
}

struct ActiveSession: Equatable {
    let key: String
    let name: String
    let emoji: String
    let start: Date
    let end: Date
    let isQuick: Bool
    let xp: Int
    let allowedApps: Set<String>
}

// MARK: - Statistiche giornaliere

struct DayStats: Codable {
    var focusSeconds: Double = 0
    var opens: [String: Int] = [:]
    var resisted: Int = 0
    var sessionsCompleted: Int = 0
    var failed: Bool = false
    var restored: Bool = false
    var xp: Int = 0
    var reviewed: Bool = false
    var rewardClaimed: Bool = false

    var totalOpens: Int { opens.values.reduce(0, +) }

    init() {}

    enum CodingKeys: String, CodingKey {
        case focusSeconds, opens, resisted, sessionsCompleted, failed, restored, xp, reviewed, rewardClaimed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        focusSeconds = try c.decodeIfPresent(Double.self, forKey: .focusSeconds) ?? 0
        opens = try c.decodeIfPresent([String: Int].self, forKey: .opens) ?? [:]
        resisted = try c.decodeIfPresent(Int.self, forKey: .resisted) ?? 0
        sessionsCompleted = try c.decodeIfPresent(Int.self, forKey: .sessionsCompleted) ?? 0
        failed = try c.decodeIfPresent(Bool.self, forKey: .failed) ?? false
        restored = try c.decodeIfPresent(Bool.self, forKey: .restored) ?? false
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        reviewed = try c.decodeIfPresent(Bool.self, forKey: .reviewed) ?? false
        rewardClaimed = try c.decodeIfPresent(Bool.self, forKey: .rewardClaimed) ?? false
    }
}

enum DayStatus {
    case success, failed, inProgress, future, before
}

struct InterceptRequest: Identifiable {
    enum Kind { case open, expired, pauseEnded, praise }
    let id = UUID()
    let appName: String
    var kind: Kind = .open
}

// MARK: - Stato salvato

struct AppState: Codable {
    var userName: String = "Tu"
    var onboarded: Bool = false
    var firstDay: Date = DateUtil.startOfDay(Date())
    var totalXP: Int = 0
    var trackedApps: [TrackedApp] = [TrackedApp.presets[0]]
    var schedules: [ScheduledSession] = []
    var quick: QuickSession? = nil
    var days: [String: DayStats] = [:]
    var allowedUntil: [String: Date] = [:]
    var processed: [String: Date] = [:]
    var broken: [String: Date] = [:]
    var leagueTier: Int = 0
    var lastLeagueWeek: Date? = nil
    var leagueMessage: String? = nil
    var quickAllowed: Set<String> = []
    var pauseUntil: Date? = nil
    var pauseKey: String? = nil
    var pauses: [String: PauseInfo] = [:]

    init() {}

    enum CodingKeys: String, CodingKey {
        case userName, onboarded, firstDay, totalXP, trackedApps, schedules, quick, days
        case allowedUntil, processed, broken, leagueTier, lastLeagueWeek, leagueMessage
        case quickAllowed, pauseUntil, pauseKey, pauses
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppState()
        userName = try c.decodeIfPresent(String.self, forKey: .userName) ?? d.userName
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? d.onboarded
        firstDay = try c.decodeIfPresent(Date.self, forKey: .firstDay) ?? d.firstDay
        totalXP = try c.decodeIfPresent(Int.self, forKey: .totalXP) ?? d.totalXP
        trackedApps = try c.decodeIfPresent([TrackedApp].self, forKey: .trackedApps) ?? d.trackedApps
        schedules = try c.decodeIfPresent([ScheduledSession].self, forKey: .schedules) ?? d.schedules
        quick = try c.decodeIfPresent(QuickSession.self, forKey: .quick)
        days = try c.decodeIfPresent([String: DayStats].self, forKey: .days) ?? d.days
        allowedUntil = try c.decodeIfPresent([String: Date].self, forKey: .allowedUntil) ?? d.allowedUntil
        processed = try c.decodeIfPresent([String: Date].self, forKey: .processed) ?? d.processed
        broken = try c.decodeIfPresent([String: Date].self, forKey: .broken) ?? d.broken
        leagueTier = try c.decodeIfPresent(Int.self, forKey: .leagueTier) ?? d.leagueTier
        lastLeagueWeek = try c.decodeIfPresent(Date.self, forKey: .lastLeagueWeek)
        leagueMessage = try c.decodeIfPresent(String.self, forKey: .leagueMessage)
        quickAllowed = try c.decodeIfPresent(Set<String>.self, forKey: .quickAllowed) ?? []
        pauseUntil = try c.decodeIfPresent(Date.self, forKey: .pauseUntil)
        pauseKey = try c.decodeIfPresent(String.self, forKey: .pauseKey)
        pauses = try c.decodeIfPresent([String: PauseInfo].self, forKey: .pauses) ?? [:]
    }
}
