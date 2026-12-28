import Combine
import Foundation
import SwiftUI

@MainActor
final class DeepLinkRouter: ObservableObject {
    static let shared = DeepLinkRouter()

    @Published var selectedTab: Int = 0
    @Published var pendingStorylineId: Int? = nil

    @discardableResult
    func handle(url: URL) -> Bool {
        guard url.scheme?.lowercased() == "newsradar",
              url.host?.lowercased() == "storyline" else {
            return false
        }

        let rawID: String
        if url.path.isEmpty {
            guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  let value = components.queryItems?.first(where: { $0.name == "id" })?.value else {
                return false
            }
            rawID = value
        } else {
            let path = url.path
            guard path.hasPrefix("/") else { return false }
            let value = String(path.dropFirst())
            guard !value.isEmpty, !value.contains("/") else { return false }
            rawID = value
        }

        guard let id = Int(rawID), id > 0 else { return false }
        selectedTab = 0
        pendingStorylineId = id
        return true
    }

    func open(storylineId: Int) {
        guard storylineId > 0 else { return }
        selectedTab = 0
        pendingStorylineId = storylineId
    }

    func consumePending() -> Int? {
        let id = pendingStorylineId
        pendingStorylineId = nil
        return id
    }
}
