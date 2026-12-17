import Foundation
import UserNotifications

/// 温和晨间称重本地提醒服务
public enum ReminderService {
    private static let identifier = "com.baimochen.weightglass.daily-reminder"

    public static func updateSchedule(enabled: Bool, hour: Int, minute: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        guard enabled else { return }

        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return }

        let content = UNMutableNotificationContent()
        content.title = "早安，记录今天的身体趋势"
        content.body = "花 3 秒钟记一笔晨起体重，让平滑趋势线帮你看清长期变化。"
        content.sound = .default

        var components = DateComponents()
        components.hour = hour
        components.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }
}
