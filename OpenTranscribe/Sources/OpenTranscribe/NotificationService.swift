import UserNotifications

enum NotificationService {
    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func showTranscriptReady(_ text: String) {
        let content = UNMutableNotificationContent()
        content.title = "Transcription Ready"
        content.body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if content.body.count > 120 {
            let index = content.body.index(content.body.startIndex, offsetBy: 120)
            content.body = String(content.body[..<index]) + "…"
        }

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                NSLog("OpenTranscribe notification error: \(error.localizedDescription)")
            }
        }
    }
}
