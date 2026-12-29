import Foundation
import SwiftUI

struct PushHistoryView: View {
    @ObservedObject var settings: AppSettings

    @State private var records: [PushRecord] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    init(settings: AppSettings) {
        self._settings = ObservedObject(wrappedValue: settings)
    }

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    Section("加载提示") {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                        Button("重试") {
                            Task { await load() }
                        }
                    }
                }

                Section {
                    if isLoading && records.isEmpty {
                        HStack {
                            Spacer()
                            ProgressView("加载中…")
                            Spacer()
                        }
                        .padding(.vertical, 24)
                    } else if records.isEmpty && errorMessage == nil {
                        Text("暂无推送记录")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 32)
                    }

                    ForEach(records, id: \.id) { item in
                        pushRow(item)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .contentMargins(.bottom, 90, for: .scrollContent)
            .navigationTitle("推送历史")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if isLoading {
                        ProgressView()
                    } else {
                        Button("刷新") {
                            Task { await load() }
                        }
                    }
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

    @ViewBuilder
    private func pushRow(_ item: PushRecord) -> some View {
        let breached = (item.latency_breach ?? 0) != 0

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(displayText(item.title, fallback: "（无标题）"))
                    .font(.headline)
                Spacer(minLength: 8)
                Text("#\(item.id)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let body = item.body, !body.isEmpty {
                Text(body)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(6)
            }

            HStack(spacing: 16) {
                Text("状态：\(displayText(item.status, fallback: "未知"))")
                Text("等级：\(displayText(item.level, fallback: "未知"))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Text(timeText(for: item))
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Text(latencyText(item.latency_total_s))
                if breached {
                    Text("延迟超标")
                        .fontWeight(.semibold)
                }
            }
            .font(.caption)
            .foregroundStyle(breached ? Color.red : Color.secondary)

            if let lastError = item.last_error, !lastError.isEmpty {
                Text("错误：\(lastError)")
                    .font(.caption2)
                    .foregroundStyle(.red)
                    .lineLimit(3)
            }
        }
        .padding(.vertical, 4)
    }

    private func displayText(_ value: String?, fallback: String) -> String {
        guard let value, !value.isEmpty else { return fallback }
        return value
    }

    private func timeText(for item: PushRecord) -> String {
        let candidates: [(String, String?)] = [
            ("发送时间", item.sent_at),
            ("发布时间", item.published_at),
            ("创建时间", item.created_at)
        ]

        for (label, rawValue) in candidates {
            guard let rawValue, !rawValue.isEmpty else { continue }
            if let date = DateParse.parse(rawValue) {
                return "\(label)：\(Self.timeFormatter.string(from: date))（北京时间）"
            }
            return "\(label)：\(rawValue)"
        }
        return "时间：未知"
    }

    private func latencyText(_ latency: Double?) -> String {
        guard let latency else { return "延迟：未知" }
        return String(format: "延迟：%.2f 秒", latency)
    }

    private static var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }

    @MainActor
    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            records = try await APIClient(settings: settings).pushes(limit: 50, cursor: nil)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
