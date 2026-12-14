import Foundation
import UserNotifications

enum Notifier {
    static func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func schedule(id: String, title: String, body: String, at date: Date) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSinceNow), repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func cancel(id: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    static let nagCount = 4

    /// Pulsanti che compaiono sulla notifica (tieni premuto o scorri in basso).
    static func registerCategories() {
        let stop = UNNotificationAction(identifier: "STOP", title: "Mi fermo 💪", options: [.foreground])
        let cont = UNNotificationAction(identifier: "CONTINUE", title: "Altri 5 min (perdo la streak)", options: [.destructive])
        let expired = UNNotificationCategory(identifier: "EXPIRED", actions: [stop, cont], intentIdentifiers: [], options: [])

        let back = UNNotificationAction(identifier: "STOP", title: "Torno al focus 💪", options: [.foreground])
        let quit = UNNotificationAction(identifier: "CONTINUE", title: "Continuo (interrompo la sessione)", options: [.destructive])
        let pause = UNNotificationCategory(identifier: "PAUSE_END", actions: [back, quit], intentIdentifiers: [], options: [])

        UNUserNotificationCenter.current().setNotificationCategories([expired, pause])
    }

    /// Una notifica alla scadenza e altre di richiamo, una al minuto, finché non rispondi.
    static func scheduleNag(prefix: String, kind: String, app: String, title: String,
                            firstBody: String, nagBody: String, at date: Date) {
        cancelNag(prefix: prefix)
        for i in 0..<nagCount {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = i == 0 ? firstBody : nagBody
            content.sound = .default
            content.categoryIdentifier = kind == "expired" ? "EXPIRED" : "PAUSE_END"
            content.threadIdentifier = prefix
            content.userInfo = ["kind": kind, "app": app]
            let fire = date.addingTimeInterval(Double(i * 60))
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, fire.timeIntervalSinceNow), repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "\(prefix)-\(i)", content: content, trigger: trigger))
        }
    }

    static func cancelNag(prefix: String) {
        let ids = (0..<nagCount).map { "\(prefix)-\($0)" }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }
}
