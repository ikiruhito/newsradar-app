import SwiftUI

@main
struct NewsRadarApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var notifications = NotificationManager()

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
        }
    }
}
