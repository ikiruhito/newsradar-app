import Foundation
import SwiftUI

struct WatchlistHealthView: View {
    @ObservedObject var settings: AppSettings

    @State private var accounts: [WatchAccount] = []
    @State private var health: HealthData?
    @State private var hasLoadedWatchlist = false
    @State private var isLoading = false
    @State private var watchlistError: String?
    @State private var healthError: String?

    init(settings: AppSettings) {
        self._settings = ObservedObject(wrappedValue: settings)
    }

    var body: some View {
        let stats = endpointStats

        NavigationStack {
            List {
                if isLoading {
                    HStack {
                        Spacer()
                        ProgressView("加载中…")
                        Spacer()
                    }
                }

                Section("健康状态") {
                    LabeledContent("总体状态", value: healthOverallText ?? "未知")

                    if let healthError {
                        Text(healthError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section("盯守概览") {
                    LabeledContent(
                        "账号数",
                        value: hasLoadedWatchlist ? "\(accounts.count)" : "—"
                    )
                    LabeledContent(
                        "端点总数",
                        value: hasLoadedWatchlist ? "\(stats.total)" : "—"
                    )
                    LabeledContent(
                        "健康端点",
                        value: hasLoadedWatchlist ? "\(stats.healthy)" : "—"
                    )
                    LabeledContent(
                        "异常端点",
                        value: hasLoadedWatchlist ? "\(stats.failed)" : "—"
                    )
                    LabeledContent(
                        "状态未知端点",
                        value: hasLoadedWatchlist ? "\(stats.unknown)" : "—"
                    )

                    Text("连续失败次数为 0 计为健康；字段缺失的端点计为状态未知。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if let watchlistError {
                        Text(watchlistError)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                if watchlistError != nil || healthError != nil {
                    Section {
                        Button("重新加载") {
                            Task { await load() }
                        }
                    }
                }

                Section {
                    Text("当前为 MVP 摘要页，完整盯守与服务看板二期提供。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle("盯守")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("刷新") {
                        Task { await load() }
                    }
                    .disabled(isLoading)
                }
            }
            .refreshable {
                await load()
            }
            .task {
                await load()
            }
        }
    }

    private var endpointStats: (total: Int, healthy: Int, failed: Int, unknown: Int) {
        var total = 0
        var healthy = 0
        var failed = 0
        var unknown = 0

        for account in accounts {
            let endpointsValue = childValue("endpoints", from: account)
            for endpoint in arrayElements(endpointsValue ?? NSNull()) {
                total += 1
                if let failures = integerValue(childValue("consecutive_failures", from: endpoint)) {
                    if failures == 0 {
                        healthy += 1
                    } else {
                        failed += 1
                    }
                } else {
                    unknown += 1
                }
            }
        }

        return (total, healthy, failed, unknown)
    }

    private var healthOverallText: String? {
        guard let health else { return nil }

        if let value = childValue("overall", from: health),
           let text = stringValue(value),
           !text.isEmpty {
            return text
        }

        for containerName in ["snapshot", "service_board"] {
            if let container = childValue(containerName, from: health),
               let value = childValue("overall", from: container),
               let text = stringValue(value),
               !text.isEmpty {
                return text
            }
        }

        return nil
    }

    private func childValue(_ key: String, from object: Any) -> Any? {
        for child in Mirror(reflecting: object).children {
            guard child.label == key else { continue }
            return unwrapped(child.value)
        }
        return nil
    }

    private func unwrapped(_ value: Any) -> Any? {
        let mirror = Mirror(reflecting: value)
        guard mirror.displayStyle == .optional else { return value }
        guard let child = mirror.children.first else { return nil }
        return unwrapped(child.value)
    }

    private func arrayElements(_ value: Any) -> [Any] {
        guard let value = unwrapped(value) else { return [] }
        let mirror = Mirror(reflecting: value)
        guard mirror.displayStyle == .collection else { return [] }
        return mirror.children.map { $0.value }
    }

    private func integerValue(_ value: Any?) -> Int? {
        guard let value else { return nil }
        if let intValue = value as? Int { return intValue }
        if let int64Value = value as? Int64 { return Int(int64Value) }
        if let number = value as? NSNumber { return number.intValue }
        return nil
    }

    private func stringValue(_ value: Any) -> String? {
        value as? String
    }

    @MainActor
    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let client = APIClient(settings: settings)

        do {
            accounts = try await client.watchlist()
            hasLoadedWatchlist = true
            watchlistError = nil
        } catch {
            accounts = []
            hasLoadedWatchlist = false
            watchlistError = error.localizedDescription
        }

        do {
            health = try await client.health()
            healthError = nil
        } catch {
            health = nil
            healthError = error.localizedDescription
        }
    }
}
