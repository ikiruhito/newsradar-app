import Foundation
import SwiftUI

struct StorylineListView: View {
    let settings: AppSettings

    @ObservedObject private var router = DeepLinkRouter.shared
    @State private var items: [Storyline] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var path: [Int] = []

    init(settings: AppSettings) {
        self.settings = settings
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if isLoading && items.isEmpty {
                    Section {
                        HStack {
                            Spacer()
                            ProgressView("正在加载事件线…")
                            Spacer()
                        }
                        .padding(.vertical, 32)
                    }
                    .listRowBackground(Color.clear)
                } else if let errorMessage, items.isEmpty {
                    Section {
                        VStack(spacing: 14) {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 32))
                                .foregroundStyle(.orange)
                            Text("加载失败")
                                .font(.headline)
                            Text(errorMessage)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("重试") {
                                Task { await load() }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                    }
                    .listRowBackground(Color.clear)
                } else if items.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "list.bullet.rectangle")
                                .font(.system(size: 32))
                                .foregroundStyle(.secondary)
                            Text("暂无事件线")
                                .font(.headline)
                            Text("当前没有可显示的事件线，可下拉刷新。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                    }
                    .listRowBackground(Color.clear)
                } else {
                    if let errorMessage {
                        Section {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("刷新失败，当前显示上次加载的内容", systemImage: "exclamationmark.triangle.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.orange)
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Button("重新加载") {
                                    Task { await load() }
                                }
                                .font(.subheadline)
                            }
                            .padding(.vertical, 4)
                        }
                    }

                    Section {
                        ForEach(items, id: \.id) { storyline in
                            NavigationLink(value: storyline.id) {
                                StorylineRow(storyline: storyline)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle("正在升级事件线")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await load()
            }
            .navigationDestination(for: Int.self) { id in
                StorylineDetailView(
                    settings: settings,
                    storyline: items.first(where: { $0.id == id }) ?? Storyline(
                        id: id,
                        title: nil,
                        country: nil,
                        actors_key: nil,
                        status: nil,
                        current_stage: nil,
                        first_event_at: nil,
                        last_progress_at: nil,
                        created_at: nil,
                        updated_at: nil,
                        version: nil
                    )
                )
            }
            .onChange(of: router.pendingStorylineId) { _, _ in
                consumePendingIfNeeded()
            }
            .task {
                consumePendingIfNeeded()
                await load()
            }
        }
    }

    @MainActor
    private func consumePendingIfNeeded() {
        if let id = router.consumePending() {
            path = [id]
        }
    }

    @MainActor
    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            items = try await APIClient(settings: settings).storylines()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct StorylineRow: View {
    let storyline: Storyline

    private var titleText: String {
        if let title = storyline.title, !title.isEmpty {
            return title
        }
        return "标题未提供（#\(storyline.id)）"
    }

    private var stageText: String {
        let info = StageInfo(stage: storyline.current_stage ?? "other")
        return "\(info.emoji) \(info.label)"
    }

    private var statusText: String {
        guard let status = storyline.status, !status.isEmpty else { return "状态：未知" }
        return "状态：\(status)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titleText)
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Text(stageText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            latestProgressText
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var latestProgressText: Text {
        guard let raw = storyline.last_progress_at, !raw.isEmpty else {
            return Text("最新进展：时间未知")
        }
        guard let date = DateParse.parse(raw) else {
            return Text("最新进展：\(raw)")
        }

        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.unitsStyle = .full
        let relative = formatter.localizedString(for: date, relativeTo: Date())
        return Text("最新进展：\(relative)")
    }
}
