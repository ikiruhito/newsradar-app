import ActivityKit
import SwiftUI
import WidgetKit

// NewsRadar Live Activities MVP 骨架（仅锁屏大号 emoji 卡片 + 简化灵动岛展示）。
// 注意：本骨架未接 APNs 远程更新（ActivityKit push-to-update / push-token）。
// 缺口：需开发者账号签名、App 开启 Push capability 与 NSSupportsLiveActivities，
// 并由服务端按 APNs liveactivity topic（<bundleId>.push-type.liveactivity）推送更新；
// 当前不注册远程通知、不购买任何证书或开发者服务，仅在 App 本地 start/update 时才可演示。
struct NewsRadarActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var emoji: String
        var title: String
        var stageLabel: String
        var updatedAt: Date
    }
}

struct NewsRadarLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NewsRadarActivityAttributes.self) { context in
            // 锁屏卡片：大号 emoji + 标题 + 阶段 + 更新时间
            HStack(alignment: .center, spacing: 16) {
                Text(context.state.emoji)
                    .font(.system(size: 64))
                    .frame(minWidth: 72)

                VStack(alignment: .leading, spacing: 4) {
                    Text(context.state.title)
                        .font(.headline)
                        .lineLimit(2)
                    Text(context.state.stageLabel)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(context.state.updatedAt, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.75))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.state.emoji)
                        .font(.largeTitle)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.title)
                        .font(.headline)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.stageLabel)
                            .font(.caption)
                        Spacer()
                        Text(context.state.updatedAt, style: .time)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Text(context.state.emoji)
            } compactTrailing: {
                Text(context.state.emoji)
            } minimal: {
                Text(context.state.emoji)
            }
        }
    }
}

@main
struct NewsRadarWidgetBundle: WidgetBundle {
    var body: some Widget {
        NewsRadarLiveActivity()
    }
}
