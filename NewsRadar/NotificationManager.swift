import Combine
import Foundation
import UserNotifications

@MainActor
final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    @Published var authorizationStatus: UNAuthorizationStatus

    nonisolated override init() {
        authorizationStatus = .notDetermined
        super.init()
    }

    func refreshStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await refreshStatus()
            return granted
        } catch {
            await refreshStatus()
            return false
        }
    }

    func registerForRemoteNotificationsIfPossible() {
        // APNs 接入点：需开发者账号签名 + Push capability，并配置服务端 APNs 推送。
        // 当前不注册远程推送、不购买开发者账号，也不在此触发注册流程。
        // APNs 远程通知仍需付费开发者账号 + Push capability，当前未接。
    }

    func scheduleLocal(title: String, body: String, storylineId: Int? = nil) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        // 本地通知点击深链已接：userInfo 写入 storyline_id/deep_link，点击后由 delegate 路由。
        if let storylineId {
            content.userInfo = [
                "storyline_id": storylineId,
                "deep_link": "newsradar://storyline/\(storylineId)"
            ]
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        var storylineId: Int?
        if let value = userInfo["storyline_id"] as? Int {
            storylineId = value
        } else if let text = userInfo["storyline_id"] as? String {
            storylineId = Int(text.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        let deepLinkURL: URL?
        if let text = userInfo["deep_link"] as? String {
            deepLinkURL = URL(string: text)
        } else {
            deepLinkURL = nil
        }

        Task { @MainActor in
            if let storylineId,
               storylineId > 0,
               let url = URL(string: "newsradar://storyline/\(storylineId)") {
                _ = DeepLinkRouter.shared.handle(url: url)
            } else if let deepLinkURL {
                _ = DeepLinkRouter.shared.handle(url: deepLinkURL)
            }
        }
        completionHandler()
    }
}
