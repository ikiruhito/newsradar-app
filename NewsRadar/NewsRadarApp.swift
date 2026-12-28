import SwiftUI
import UserNotifications

@main
struct NewsRadarApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var notifications = NotificationManager.shared
    @StateObject private var router = DeepLinkRouter.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 仅注册本地 BGAppRefresh；无 APNs 远程更新
        LiveActivityManager.shared.registerBackgroundTask()
        UNUserNotificationCenter.current().delegate = NotificationManager.shared
    }

    var body: some Scene {
        WindowGroup {
            TabView(selection: $router.selectedTab) {
                StorylineListView(settings: settings)
                    .tabItem {
                        Label("事件线", systemImage: "list.bullet")
                    }
                    .tag(0)

                PushHistoryView(settings: settings)
                    .tabItem {
                        Label("推送", systemImage: "bell")
                    }
                    .tag(1)

                WatchlistHealthView(settings: settings)
                    .tabItem {
                        Label("盯守", systemImage: "eye")
                    }
                    .tag(2)

                SettingsView(settings: settings, notifications: notifications)
                    .tabItem {
                        Label("设置", systemImage: "gear")
                    }
                    .tag(3)
            }
            .environmentObject(settings)
            .environmentObject(notifications)
            .onOpenURL { url in
                router.handle(url: url)
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    Task {
                        await LiveActivityManager.shared.refreshAll(settings: settings)
                        LiveActivityManager.shared.scheduleBackgroundRefresh()
                    }
                }
            }
        }
    }
}
