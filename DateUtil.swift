import Foundation

enum DateUtil {
    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2 // lunedì
        c.locale = Locale(identifier: "it_IT")
        return c
    }()

    static let it = Locale(identifier: "it_IT")

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]
    static let weekdayShort: [Int: String] = [2: "Lun", 3: "Mar", 4: "Mer", 5: "Gio", 6: "Ven", 7: "Sab", 1: "Dom"]
    static let weekdayLetter: [Int: String] = [2: "L", 3: "M", 4: "M", 5: "G", 6: "V", 7: "S", 1: "D"]

    static func key(_ d: Date) -> String { keyFormatter.string(from: d) }
    static func startOfDay(_ d: Date) -> Date { cal.startOfDay(for: d) }
    static func addDays(_ n: Int, to d: Date) -> Date { cal.date(byAdding: .day, value: n, to: d) ?? d.addingTimeInterval(Double(n) * 86400) }
    static func weekStart(_ d: Date) -> Date { cal.dateInterval(of: .weekOfYear, for: d)?.start ?? startOfDay(d) }
    static func weekIndex(_ d: Date) -> Int { Int((weekStart(d).timeIntervalSince1970 / 86400).rounded()) }

    static func date(fromMinutes m: Int) -> Date {
        cal.date(bySettingHour: (m / 60) % 24, minute: m % 60, second: 0, of: Date()) ?? Date()
    }
    static func minutes(from d: Date) -> Int {
        let c = cal.dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
    static func timeText(_ m: Int) -> String { String(format: "%02d:%02d", (m / 60) % 24, m % 60) }

    static func minutesText(_ m: Int) -> String {
        let h = m / 60, r = m % 60
        if h == 0 { return "\(r)m" }
        return r == 0 ? "\(h)h" : "\(h)h \(r)m"
    }
    static func durationText(_ seconds: Double) -> String {
        let s = Int(seconds)
        return "\(s / 3600)h \((s % 3600) / 60)m"
    }
    static func countdown(_ seconds: Double) -> String {
        let s = max(0, Int(seconds))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%dh %02dm", h, m) : String(format: "%02d:%02d", m, sec)
    }
}
