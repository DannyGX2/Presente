import Foundation

struct LeagueEntry: Identifiable {
    let id: String
    let name: String
    let xp: Int
    let isUser: Bool
}

/// Generatore casuale deterministico: gli stessi avversari per la stessa settimana.
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

enum League {
    static let tiers = ["Bronzo", "Argento", "Oro", "Zaffiro", "Rubino", "Smeraldo", "Ametista", "Perla", "Ossidiana", "Diamante"]
    static let tierEmoji = ["🥉", "🥈", "🥇", "🔷", "❤️‍🔥", "💚", "💜", "🤍", "🖤", "💎"]
    static let size = 20
    static let promoteCount = 5
    static let demoteCount = 5

    static let names = [
        "Giulia R.", "Marco_92", "sofia.b", "Luca Ferri", "Chiara", "andrea.dev", "Matteo P.", "Alessia",
        "Fede", "giorgia_m", "Davide", "Sara Conti", "Lorenzo", "Martina V.", "Simo", "elena.r",
        "Tommaso", "Bea", "Nico", "Francesca L.", "Gabri", "Anna", "Ric", "Ilaria", "Pietro_C",
        "Valentina", "Edo", "Camilla", "Leo", "Aurora", "Filippo", "Noemi", "Jacopo", "Greta",
        "Samuele", "Irene", "Dario", "Marta", "Emma", "Alex"
    ]

    static func standings(weekStart: Date, tier: Int, userXP: Int, userName: String, now: Date) -> [LeagueEntry] {
        let week = DateUtil.weekIndex(weekStart)
        var nameRng = SplitMix64(seed: UInt64(truncatingIfNeeded: week &* 7919 &+ tier &* 104_729))
        var pool = names
        pool.shuffle(using: &nameRng)

        var entries: [LeagueEntry] = []
        for i in 0..<(size - 1) {
            var rng = SplitMix64(seed: UInt64(truncatingIfNeeded: week &* 31 &+ tier &* 1009 &+ i &* 65_537 &+ 12_345))
            let base = Double(14 + tier * 9) * Double.random(in: 0.25...2.1, using: &rng)
            let activeStart = Double.random(in: 7...11, using: &rng)
            let activeEnd = Double.random(in: 19...24, using: &rng)
            var xp = 0.0
            for d in 0..<7 {
                let dayStart = DateUtil.addDays(d, to: weekStart)
                let skip = Double.random(in: 0...1, using: &rng) < 0.15
                let factor = Double.random(in: 0.3...1.7, using: &rng)
                let daily = skip ? 0 : base * factor
                if now >= DateUtil.addDays(1, to: dayStart) {
                    xp += daily
                } else if now > dayStart {
                    let hours = now.timeIntervalSince(dayStart) / 3600
                    let f = min(1, max(0, (hours - activeStart) / (activeEnd - activeStart)))
                    xp += daily * f
                }
            }
            entries.append(LeagueEntry(id: "bot\(i)", name: pool[i % pool.count], xp: Int(xp), isUser: false))
        }
        entries.append(LeagueEntry(id: "me", name: userName, xp: userXP, isUser: true))
        return entries.sorted { a, b in
            if a.xp != b.xp { return a.xp > b.xp }
            return a.isUser && !b.isUser
        }
    }
}
