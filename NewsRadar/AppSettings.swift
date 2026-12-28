import Combine
import Foundation

@MainActor
final class AppSettings: ObservableObject {
    @Published var baseURLString: String
    @Published var apiToken: String
    @Published var notificationsEnabled: Bool

    private enum StorageKey {
        static let baseURLString = "newsradar.settings.baseURLString"
        static let apiToken = "newsradar.settings.apiToken"
        static let notificationsEnabled = "newsradar.settings.notificationsEnabled"
    }

    init() {
        let defaults = UserDefaults.standard
        if let storedBaseURL = defaults.string(forKey: StorageKey.baseURLString) {
            baseURLString = storedBaseURL
        } else {
            baseURLString = Bundle.main.object(forInfoDictionaryKey: "NewsRadarDefaultBaseURL") as? String ?? ""
        }
        apiToken = defaults.string(forKey: StorageKey.apiToken) ?? ""
        notificationsEnabled = defaults.object(forKey: StorageKey.notificationsEnabled) as? Bool ?? false
    }

    func save() {
        let defaults = UserDefaults.standard
        defaults.set(baseURLString, forKey: StorageKey.baseURLString)
        defaults.set(apiToken, forKey: StorageKey.apiToken)
        defaults.set(notificationsEnabled, forKey: StorageKey.notificationsEnabled)
    }

    var baseURL: URL? {
        let trimmed = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }
        return url
    }
}
