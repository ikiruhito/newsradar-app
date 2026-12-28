import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var notifications: NotificationManager

    @State private var savedMessage: String?

    init(settings: AppSettings, notifications: NotificationManager) {
        self._settings = ObservedObject(wrappedValue: settings)
        self._notifications = ObservedObject(wrappedValue: notifications)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("后端根地址", text: $settings.baseURLString)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("API Token（可选）", text: $settings.apiToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    LabeledContent("地址检查", value: addressStatusText)

                    Button("保存服务器与 Token") {
                        settings.save()
                        savedMessage = "已保存到本机"
                    }
                    .frame(maxWidth: .infinity, alignment: .center)

                    if let savedMessage {
                        Text(savedMessage)
                            .font(.caption)
                            .foregroundStyle(.green)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                } header: {
                    Text("服务器")
                } footer: {
                    Text("服务器地址默认留空，请填写后端根地址。Token 非空时由客户端作为 Bearer 凭证发送。")
                }

                Section("通知") {
                    Toggle("启用推送通知", isOn: $settings.notificationsEnabled)

                    LabeledContent("权限状态") {
                        Text(authorizationStatusText)
                            .foregroundStyle(authorizationStatusColor)
                    }

                    Button("请求通知权限") {
                        Task { @MainActor in
                            _ = await notifications.requestAuthorization()
                        }
                    }
                    .disabled(notifications.authorizationStatus == .authorized)

                    if notifications.authorizationStatus == .denied {
                        Button("打开系统通知设置") {
                            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                            UIApplication.shared.open(url)
                        }
                    }

                    Text(notificationHintText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .task {
                await notifications.refreshStatus()
            }
            .onChange(of: settings.baseURLString) { _, _ in
                savedMessage = nil
            }
            .onChange(of: settings.apiToken) { _, _ in
                savedMessage = nil
            }
            .onChange(of: settings.notificationsEnabled) { _, enabled in
                settings.save()
                savedMessage = nil

                guard enabled else { return }
                Task { @MainActor in
                    let granted = await notifications.requestAuthorization()
                    if !granted {
                        settings.notificationsEnabled = false
                        settings.save()
                    }
                }
            }
        }
    }

    private var addressStatusText: String {
        if settings.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "未配置"
        }
        return settings.baseURL == nil ? "格式无效" : "格式有效"
    }

    private var authorizationStatusText: String {
        switch notifications.authorizationStatus {
        case .notDetermined:
            return "未请求"
        case .denied:
            return "已拒绝"
        case .authorized:
            return "已授权"
        case .provisional:
            return "临时授权"
        case .ephemeral:
            return "临时授权（App Clip）"
        default:
            return "未知"
        }
    }

    private var authorizationStatusColor: Color {
        switch notifications.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .green
        case .denied:
            return .red
        default:
            return .secondary
        }
    }

    private var notificationHintText: String {
        switch notifications.authorizationStatus {
        case .notDetermined:
            return "开启开关或点击按钮后，系统会显示通知权限请求。"
        case .denied:
            return "通知权限已被拒绝，需要在系统设置中手动开启。"
        case .authorized, .provisional, .ephemeral:
            return "系统允许发送通知；远程推送能力取决于工程签名与配置。"
        default:
            return "请检查系统通知权限。"
        }
    }
}
