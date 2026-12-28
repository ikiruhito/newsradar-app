import Foundation

enum APIError: LocalizedError {
    case serverNotConfigured
    case network(String)
    case httpStatus(Int, String?)
    case server(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .serverNotConfigured:
            return "未配置服务器，请在设置中填写 BaseURL"
        case .network(let message):
            return message.isEmpty ? "网络请求失败" : "网络请求失败：\(message)"
        case .httpStatus(let status, let message):
            if let message, !message.isEmpty {
                return "HTTP \(status)：\(message)"
            }
            return "服务器返回 HTTP \(status)"
        case .server(let message):
            return message
        case .decoding(let message):
            return "响应解码失败：\(message)"
        }
    }
}

struct APIClient {
    let settings: AppSettings

    func storylines(limit: Int = 50, cursor: String? = nil) async throws -> [Storyline] {
        var query = [URLQueryItem(name: "limit", value: String(limit))]
        if let cursor, !cursor.isEmpty {
            query.append(URLQueryItem(name: "cursor", value: cursor))
        }
        let payload: ItemsPayload<Storyline> = try await get(
            ItemsPayload<Storyline>.self,
            path: "api/v2/storylines",
            query: query,
            cacheKey: "NewsRadar.APIClient.cache.storylines"
        )
        return payload.items
    }

    func storylineDetail(id: Int) async throws -> StorylineDetail {
        try await get(
            StorylineDetail.self,
            path: "api/v2/storyline/\(id)",
            query: []
        )
    }

    func pushes(limit: Int = 50, cursor: String? = nil) async throws -> [PushRecord] {
        var query = [URLQueryItem(name: "limit", value: String(limit))]
        if let cursor, !cursor.isEmpty {
            query.append(URLQueryItem(name: "cursor", value: cursor))
        }
        let payload: ItemsPayload<PushRecord> = try await get(
            ItemsPayload<PushRecord>.self,
            path: "api/v2/pushes",
            query: query,
            cacheKey: "NewsRadar.APIClient.cache.pushes"
        )
        return payload.items
    }

    func watchlist() async throws -> [WatchAccount] {
        let payload: ItemsPayload<WatchAccount> = try await get(
            ItemsPayload<WatchAccount>.self,
            path: "api/v2/watchlist",
            query: []
        )
        return payload.items
    }

    func health() async throws -> HealthData {
        try await get(
            HealthData.self,
            path: "api/v2/health",
            query: []
        )
    }

    @MainActor
    private func get<T: Decodable>(
        _ type: T.Type,
        path: String,
        query: [URLQueryItem],
        cacheKey: String? = nil
    ) async throws -> T {
        guard let baseURL = settings.baseURL else {
            throw APIError.serverNotConfigured
        }

        let url = try makeURL(baseURL: baseURL, path: path, query: query)
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let token = settings.apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            if let cacheKey,
               let cachedData = UserDefaults.standard.data(forKey: cacheKey),
               let cachedValue = try? decodePayload(type, from: cachedData) {
                return cachedValue
            }
            throw APIError.network(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.network("无效的服务器响应")
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            throw APIError.httpStatus(
                httpResponse.statusCode,
                serverMessage(from: data)
            )
        }

        let value = try decodePayload(type, from: data)
        if let cacheKey {
            UserDefaults.standard.set(data, forKey: cacheKey)
        }
        return value
    }

    private func decodePayload<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let jsonObject: Any
        do {
            jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            throw APIError.decoding("响应不是有效的 JSON：\(error.localizedDescription)")
        }

        guard let root = jsonObject as? [String: Any] else {
            throw APIError.decoding("响应根节点不是对象")
        }

        do {
            let payload = try unwrap(object: root, depth: 0)
            guard JSONSerialization.isValidJSONObject(payload) else {
                throw APIError.decoding("data 不是可解码的 JSON 值")
            }
            let payloadData = try JSONSerialization.data(withJSONObject: payload, options: [])
            return try JSONDecoder().decode(type, from: payloadData)
        } catch let error as APIError {
            throw error
        } catch {
            if let message = errorMessage(in: root) {
                throw APIError.server(message)
            }
            throw APIError.decoding(error.localizedDescription)
        }
    }

    private func unwrap(object: [String: Any], depth: Int) throws -> Any {
        guard isEnvelope(object) else {
            return object
        }

        guard depth < 6 else {
            throw APIError.decoding("响应 envelope 层级过深")
        }

        if let ok = object["ok"] as? Bool, !ok {
            throw APIError.server(errorMessage(in: object) ?? "服务端返回失败")
        }

        guard let value = object["data"], !(value is NSNull) else {
            if let message = errorMessage(in: object) {
                throw APIError.server(message)
            }
            throw APIError.decoding("响应缺少 data")
        }

        if let nested = value as? [String: Any], isEnvelope(nested) {
            return try unwrap(object: nested, depth: depth + 1)
        }
        return value
    }

    private func isEnvelope(_ object: [String: Any]) -> Bool {
        object["data"] != nil && (object["ok"] != nil || object["error"] != nil)
    }

    private func serverMessage(from data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data, options: []),
              let dictionary = object as? [String: Any] else {
            return nil
        }
        return errorMessage(in: dictionary)
    }

    private func errorMessage(in object: [String: Any]) -> String? {
        if let errorObject = object["error"] as? [String: Any],
           let message = messageString(errorObject["message"]) {
            return message
        }
        if let message = messageString(object["error"]) {
            return message
        }

        if let nested = object["data"] as? [String: Any], isEnvelope(nested) {
            return errorMessage(in: nested)
        }
        return nil
    }

    private func messageString(_ value: Any?) -> String? {
        guard let message = value as? String,
              !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return message
    }

    private func makeURL(baseURL: URL, path: String, query: [URLQueryItem]) throws -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw APIError.serverNotConfigured
        }

        let rawBasePath = components.path
        let basePath = rawBasePath == "/"
            ? ""
            : rawBasePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let cleanPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        if basePath.isEmpty {
            components.path = "/\(cleanPath)"
        } else {
            components.path = "/\(basePath)/\(cleanPath)"
        }
        components.queryItems = query.isEmpty ? nil : query

        guard let url = components.url else {
            throw APIError.serverNotConfigured
        }
        return url
    }
}

private struct ItemsPayload<Element: Decodable>: Decodable {
    let items: [Element]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let page = try? container.decode(Page<Element>.self) {
            items = page.items
        } else {
            items = try container.decode([Element].self)
        }
    }
}
