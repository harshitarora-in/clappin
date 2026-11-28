import Foundation
import UserNotifications

/// One daily reminder at the user's session time. The wording follows where they are:
/// still unlocking, short of today's minimum, or ready. It is rewritten whenever those numbers change.
enum Reminders {
    private static let id = "clappin.session"

    static func reschedule(profile: Profile, todayWords: Int, totalWords: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard profile.onboarded, let time = profile.sessionTime else { return }

        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional else { return }

        let content = UNMutableNotificationContent()
        content.title = "Clappin"
        content.body = body(profile: profile, todayWords: todayWords, totalWords: totalWords)
        content.sound = .default

        var when = DateComponents()
        when.hour = time.hour
        when.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func body(profile: Profile, todayWords: Int, totalWords: Int) -> String {
        let unlock = profile.unlockWords
        let minimum = profile.dailyMinimumWords
        if totalWords < unlock {
            return "Keep talking through your day. \((unlock - totalWords).formatted()) more words and your first session opens."
        }
        if todayWords >= minimum {
            return "Your session is ready. Clapp has enough of today to work with."
        }
        return "You're at \(todayWords.formatted()) of \(minimum.formatted()) words today. A little more and your session will be worth doing."
    }
}
