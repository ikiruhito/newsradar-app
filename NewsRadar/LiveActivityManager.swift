import ActivityKit
import BackgroundTasks
import Foundation
import Combine

@MainActor
final class LiveActivityManager: ObservableObject {
    static let shared = LiveActivityManager()
    static let backgroundTaskIdentifier = "fun.purefeed.newsradar.refresh"

    @Published private(set) var activeStorylineIds: Set<Int>
    @Published private(set) var lastError: String?

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    private init() {
        activeStorylineIds = Set(
            Activity<NewsRadarActivityAttributes>.activities.map { $0.attributes.storylineId }
        )
        lastError = nil
    }

    func isActive(_ storylineId: Int) -> Bool {
        activeStorylineIds.contains(storylineId)
    }

    func startOrUpdate(storyline: Storyline, latest: TimelineEvent?) async {
        guard areActivitiesEnabled else {
            lastError = "系统未开启实时活动，请在设置中允许"
            return
        }

        let content = makeContent(storyline: storyline, latest: latest)
        if let existing = Activity<NewsRadarActivityAttributes>.activities.first(where: {
            $0.attributes.storylineId == storyline.id
        }) {
            await existing.update(content)
            activeStorylineIds.insert(storyline.id)
            lastError = nil
            return
        }

        do {
            _ = try Activity<NewsRadarActivityAttributes>.request(
                attributes: NewsRadarActivityAttributes(storylineId: storyline.id),
                content: content,
                pushType: nil
            )
            activeStorylineIds.insert(storyline.id)
            lastError = nil
        } catch {
            lastError = "启动锁屏卡片失败：\(error.localizedDescription)"
        }
    }

    func end(storylineId: Int) async {
        let matchingActivities = Activity<NewsRadarActivityAttributes>.activities.filter {
            $0.attributes.storylineId == storylineId
        }
        for activity in matchingActivities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        activeStorylineIds.remove(storylineId)
    }

    func refreshAll(settings: AppSettings) async {
        let activities = Activity<NewsRadarActivityAttributes>.activities

        for activity in activities {
            do {
                let detail = try await APIClient(settings: settings).storylineDetail(
                    id: activity.attributes.storylineId
                )
                let status = detail.storyline.status?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()

                if let status, ["closed", "archived", "merged"].contains(status) {
                    await activity.end(nil, dismissalPolicy: .immediate)
                    continue
                }

                let content = makeContent(
                    storyline: detail.storyline,
                    latest: detail.timeline.last
                )
                await activity.update(content)
            } catch {
                // 单条失败保留旧卡，继续处理其余实时活动。
                continue
            }
        }

        syncActiveStorylineIds()
    }

    func registerBackgroundTask() {
        _ = BGTaskScheduler.shared.register(
            forTaskWithIdentifier: Self.backgroundTaskIdentifier,
            using: nil
        ) { task in
            Task { @MainActor in
                self.scheduleBackgroundRefresh()

                let refreshTask = Task { @MainActor in
                    await self.refreshAll(settings: AppSettings())
                    if !Task.isCancelled {
                        task.setTaskCompleted(success: true)
                    }
                }

                task.expirationHandler = {
                    refreshTask.cancel()
                    task.setTaskCompleted(success: false)
                }
            }
        }
    }

    func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTaskIdentifier)
        request.earliestBeginDate = Date().addingTimeInterval(15 * 60)
        // 无活跃实时活动时同样允许提交，是否唤醒及具体时间由系统调度。
        try? BGTaskScheduler.shared.submit(request)
    }

    private func makeContent(
        storyline: Storyline,
        latest: TimelineEvent?
    ) -> ActivityContent<NewsRadarActivityAttributes.ContentState> {
        let rawStage = latest?.stage ?? storyline.current_stage
        let resolvedStage = rawStage ?? "other"
        let stageText = [latest?.title, storyline.title]
            .compactMap { $0 }
            .joined(separator: " ")
        let state = NewsRadarActivityAttributes.ContentState(
            emoji: StageEmoji.emoji(stage: rawStage, text: stageText),
            title: storyline.title ?? "实时动态",
            stage: resolvedStage,
            stageLabel: StageEmoji.label(stage: rawStage),
            levelA: latest?.level_a,
            latestTitle: latest?.title,
            latestSummary: latest?.summary,
            newOld: latest?.new_old,
            updatedAt: Date(),
            lastProgressAt: DateParse.parse(storyline.last_progress_at)
        )
        return ActivityContent(
            state: state,
            staleDate: Date().addingTimeInterval(8 * 3600)
        )
    }

    private func syncActiveStorylineIds() {
        activeStorylineIds = Set(
            Activity<NewsRadarActivityAttributes>.activities.map { $0.attributes.storylineId }
        )
    }
}
