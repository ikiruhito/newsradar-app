import Foundation
import SwiftUI
import UIKit

struct StorylineDetailView: View {
    let settings: AppSettings
    let storyline: Storyline

    @State private var detail: StorylineDetail?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @ObservedObject private var liveActivity = LiveActivityManager.shared

    init(settings: AppSettings, storyline: Storyline) {
        self.settings = settings
        self.storyline = storyline
        _detail = State(initialValue: nil)
        _isLoading = State(initialValue: false)
        _errorMessage = State(initialValue: nil)
    }

    private var currentStoryline: Storyline {
        detail?.storyline ?? storyline
    }

    private var timelineEvents: [TimelineEvent] {
        detail?.timeline ?? []
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard

                liveActivityCard

                if let errorMessage {
                    errorCard(errorMessage, hasExistingData: detail != nil)
                }

                if isLoading && detail == nil {
                    HStack {
                        Spacer()
                        ProgressView("正在加载时间轴…")
                        Spacer()
                    }
                    .padding(.vertical, 40)
                } else if timelineEvents.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "timeline.selection")
                            .font(.system(size: 32))
                            .foregroundStyle(.secondary)
                        Text("暂无时间轴事件")
                            .font(.headline)
                        Text("当前没有可显示的时间轴记录，可下拉刷新。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 32)
                    .background(Color(uiColor: UIColor.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("时间轴")
                                .font(.title3.weight(.bold))
                            Spacer()
                            Text("\(timelineEvents.count) 条")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(timelineEvents.indices, id: \.self) { index in
                                TimelineEventRow(
                                    event: timelineEvents[index],
                                    isLast: index == timelineEvents.count - 1
                                )
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .contentMargins(.bottom, 90, for: .scrollContent)
        .background(Color(uiColor: UIColor.systemGroupedBackground))
        .navigationTitle("事件线详情")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await load()
        }
        .refreshable {
            await load()
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(titleText(currentStoryline))
                .font(.title2.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                let stage = StageInfo(stage: currentStoryline.current_stage ?? "other")
                Text("\(stage.emoji) \(stage.label)")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.blue.opacity(0.12))
                    .clipShape(Capsule())

                Text(statusText(currentStoryline))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Divider()

            VStack(alignment: .leading, spacing: 7) {
                Text("首次事件：\(displayDate(currentStoryline.first_event_at) ?? "未知")")
                Text("最新进展：\(displayDate(currentStoryline.last_progress_at) ?? "未知")")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var liveActivityCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("锁屏卡片")
                .font(.headline)

            if !liveActivity.areActivitiesEnabled {
                Text("系统未开启实时活动，请在设置中允许")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else if liveActivity.isActive(currentStoryline.id) {
                Text("已在锁屏显示")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)

                HStack(spacing: 10) {
                    Button("更新卡片") {
                        Task {
                            await liveActivity.startOrUpdate(
                                storyline: currentStoryline,
                                latest: timelineEvents.last
                            )
                        }
                    }
                    .buttonStyle(.bordered)

                    Button("结束卡片", role: .destructive) {
                        Task {
                            await liveActivity.end(storylineId: currentStoryline.id)
                        }
                    }
                    .buttonStyle(.bordered)
                }
            } else {
                Button("启动锁屏卡片") {
                    Task {
                        await liveActivity.startOrUpdate(
                            storyline: currentStoryline,
                            latest: timelineEvents.last
                        )
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            if let lastError = liveActivity.lastError, !lastError.isEmpty {
                Text(lastError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("无 APNs 远程更新：打开 App、回到前台或系统后台刷新时会把最新进展同步到卡片；App 被杀或长时间后台时卡片不会远程更新，实时提醒靠 Bark，点开 App 即刷新。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func errorCard(_ message: String, hasExistingData: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(hasExistingData ? "刷新失败" : "加载失败", systemImage: "exclamationmark.triangle.fill")
                .font(.headline)
                .foregroundStyle(.orange)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !hasExistingData {
                Button("重试") {
                    Task { await load() }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func titleText(_ item: Storyline) -> String {
        if let title = item.title, !title.isEmpty {
            return title
        }
        return "标题未提供（#\(item.id)）"
    }

    private func statusText(_ item: Storyline) -> String {
        guard let status = item.status, !status.isEmpty else { return "状态：未知" }
        return "状态：\(status)"
    }

    private func displayDate(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        if let formatted = BeijingTime.format(text) {
            return formatted
        }
        return "\(text)（原文）"
    }

    @MainActor
    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            detail = try await APIClient(settings: settings).storylineDetail(id: storyline.id)
            if liveActivity.isActive(currentStoryline.id) {
                await liveActivity.startOrUpdate(storyline: currentStoryline, latest: timelineEvents.last)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct TimelineEventRow: View {
    let event: TimelineEvent
    let isLast: Bool

    private var stageText: String {
        let info = StageInfo(stage: event.stage ?? "other")
        if let rawLabel = event.stage_label {
            let label = rawLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            if !label.isEmpty {
                return "\(info.emoji) \(label)"
            }
        }
        return "\(info.emoji) \(info.label)"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 10, height: 10)
                    .padding(.top, 20)

                if !isLast {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.25))
                        .frame(width: 2)
                        .frame(minHeight: 90, maxHeight: .infinity)
                }
            }
            .frame(width: 10)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(stageText)
                        .font(.headline)
                    Spacer(minLength: 4)
                    if let newOld = event.new_old, !newOld.isEmpty {
                        newOldBadge(newOld)
                    }
                }

                if event.level_a != nil || event.weight_r != nil {
                    HStack(spacing: 8) {
                        if let level = event.level_a {
                            levelBadge(level)
                        }
                        if let weight = event.weight_r {
                            Text("权重 R \(String(format: "%.1f", weight))")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.secondary.opacity(0.1))
                                .clipShape(Capsule())
                        }
                    }
                }

                Text(factText)
                    .font(.body.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)

                factMetadata

                if let summary = trimmed(event.summary), summary != factText {
                    DisclosureGroup("背景与影响（默认折叠）") {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                if let originalText = trimmed(event.original_text),
                   originalText != trimmed(event.summary) {
                    DisclosureGroup("原文附录") {
                        Text(originalText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: UIColor.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.bottom, isLast ? 0 : 12)
        }
    }

    private var factText: String {
        let actor = trimmed(event.actor)
        let target = trimmed(event.target)
        let action = trimmed(event.action)

        if let actor, let action {
            if let target {
                return "\(actor)对\(target)\(action)"
            }
            return "\(actor)\(action)"
        }
        if let action {
            if let target {
                return "\(action)（\(target)）"
            }
            return action
        }
        if let fact = trimmed(event.fact) { return fact }
        if let title = trimmed(event.title) { return title }
        if let actor, let target {
            return "\(actor) → \(target)"
        }
        if let actor { return actor }
        if let target { return target }
        return "事实字段未提供"
    }

    private var sourceText: String {
        let parts = [event.source_name, event.source_kind, event.source_ref].compactMap { trimmed($0) }
        return parts.isEmpty ? "来源：未标注" : "来源：" + parts.joined(separator: " · ")
    }

    private var sourceURL: URL? {
        guard let ref = trimmed(event.source_ref),
              let url = URL(string: ref),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host != nil else {
            return nil
        }
        return url
    }

    private var claimText: String {
        let candidate = trimmed(event.claim_status) ?? trimmed(event.credibility)
        guard let raw = candidate else { return "宣称/证实：未标注" }
        let text = raw.lowercased()

        if text.contains("unverified") || text.contains("unconfirmed") || text.contains("not verified") || text.contains("not confirmed") || text.contains("pending") || text.contains("待证实") || text.contains("待确认") || text.contains("待核实") || text.contains("未证实") || text.contains("未经证实") || text.contains("未获证实") || text.contains("无法证实") || text.contains("未确认") {
            return "宣称/证实：待证实"
        }
        if text.contains("claimed") || text.contains("alleged") || text.contains("宣称") || text.contains("声称") || text.contains("据称") {
            return "宣称/证实：宣称，待证实"
        }
        if text.contains("disputed") || text.contains("有争议") {
            return "宣称/证实：有争议"
        }
        if text.contains("confirmed") || text.contains("verified") || text.contains("证实") || text.contains("已确认") {
            return "宣称/证实：已证实"
        }
        return "可信度：\(raw)"
    }

    private var factMetadata: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(timeLine("时间", event.event_at))

            if let detected = trimmed(event.detected_at),
               detected != trimmed(event.event_at) {
                Text(timeLine("监测时间", detected))
            }

            if let url = sourceURL {
                Link(destination: url) {
                    Text(sourceText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            } else {
                Text(sourceText)
            }

            Text(claimText)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func timeLine(_ label: String, _ raw: String?) -> String {
        guard let value = trimmed(raw) else { return "\(label)：未知" }
        if let formatted = BeijingTime.format(value) {
            return "\(label)：\(formatted)"
        }
        return "\(label)：\(value)（原文）"
    }

    private func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func levelBadge(_ level: Int) -> some View {
        Text("等级 A\(level)")
            .font(.caption.weight(.bold))
            .foregroundStyle(level == 1 ? Color.black : Color.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(levelColor(level))
            .clipShape(Capsule())
    }

    @ViewBuilder
    private func newOldBadge(_ value: String) -> some View {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let color: Color = normalized == "NEW" ? .red : (normalized == "OLD" ? .gray : .secondary)
        if let label = NewOldLabel.text(value) {
            Text(label)
                .font(.caption2.weight(.bold))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(color.opacity(0.14))
                .clipShape(Capsule())
        }
    }

    private func levelColor(_ level: Int) -> Color {
        switch level {
        case 3:
            return .red
        case 2:
            return .orange
        case 1:
            return .yellow
        default:
            return .gray
        }
    }

}
