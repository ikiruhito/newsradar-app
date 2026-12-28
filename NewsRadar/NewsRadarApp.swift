import SwiftUI

@main
struct NewsRadarApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var notifications = NotificationManager()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // 仅注册本地 BGAppRefresh；无 APNs 远程更新
        LiveActivityManager.shared.registerBackgroundTask()
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                StorylineListView(settings: settings)
                    .tabItem {
                        Label("事件线", systemImage: "list.bullet")
                    }

                PushHistoryView(settings: settings)
                    .tabItem {
                        Label("推送", systemImage: "bell")
                    }

                WatchlistHealthView(settings: settings)
                    .tabItem {
                        Label("盯守", systemImage: "eye")
                    }

                SettingsView(settings: settings, notifications: notifications)
                    .tabItem {
                        Label("设置", systemImage: "gear")
                    }
            }
            .environmentObject(settings)
            .environmentObject(notifications)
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
