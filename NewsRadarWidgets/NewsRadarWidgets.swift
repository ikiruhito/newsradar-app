import ActivityKit
import Foundation
import SwiftUI
import WidgetKit

// 本地实时活动视图：只展示 App 侧最近一次写入的 ContentState。
// 未接 APNs push-to-update / push-token；App 被杀或长期后台时，服务端不能远程更新卡片，
// 卡片可能停留在旧内容。实时提醒仍依赖 Bark，用户打开 App 后才会触发前台本地同步。
struct NewsRadarLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NewsRadarActivityAttributes.self) { context in
            HStack(alignment: .center, spacing: 16) {
                Text(context.state.emoji)
                    .font(.system(size: 60))
                    .frame(minWidth: 68)

                VStack(alignment: .leading, spacing: 6) {
                    Text(context.state.title)
                        .font(.headline)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text(stageLine(context.state))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        if let badge = NewOldLabel.text(context.state.newOld) {
                            Text(badge)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.28), in: Capsule())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                    }

                    if let progress = progressText(context.state) {
                        Text(progress)
                            .font(.subheadline)
                            .lineLimit(3)
                    }

                    HStack(spacing: 5) {
                        Text("更新 ") + Text(context.state.updatedAt, style: .time)

                        if let lastProgressAt = context.state.lastProgressAt {
                            Text("·")
                            Text("进展 ") + Text(lastProgressAt, style: .relative)
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding()
            .activityBackgroundTint(Color(red: 0.07, green: 0.09, blue: 0.14))
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "newsradar://storyline/\(context.attributes.storylineId)"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.state.emoji)
                        .font(.system(size: 44))
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.title)
                        .font(.headline)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stageLine(context.state))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        if let progress = progressText(context.state) {
                            Text(progress)
                                .font(.caption2)
                                .lineLimit(1)
                        }

                        Text("更新 ") + Text(context.state.updatedAt, style: .time)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Text(context.state.emoji)
            } compactTrailing: {
                if let levelA = context.state.levelA {
                    Text("A\(levelA)")
                        .font(.caption2.bold())
                } else {
                    Text(context.state.emoji)
                }
            } minimal: {
                Text(context.state.emoji)
            }
        }
    }

    private func stageLine(_ state: NewsRadarActivityAttributes.ContentState) -> String {
        let level = state.levelA.map { " · A\($0)" } ?? ""
        return "\(state.emoji) \(state.stageLabel)\(level)"
    }

    private func progressText(_ state: NewsRadarActivityAttributes.ContentState) -> String? {
        nonBlank(state.latestTitle) ?? nonBlank(state.latestSummary)
    }

    private func nonBlank(_ value: String?) -> String? {
        guard let value,
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return value
    }
}

@main
struct NewsRadarWidgetBundle: WidgetBundle {
    var body: some Widget {
        NewsRadarLiveActivity()
    }
}
