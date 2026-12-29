import Foundation

struct Envelope<T: Decodable>: Decodable {
    let ok: Bool
    let data: T?
    let error: APIEnvelopeError?
}

struct APIEnvelopeError: Decodable {
    let message: String?
}

struct Page<T: Decodable>: Decodable {
    let items: [T]
    let next_cursor: String?
}

struct Storyline: Decodable, Identifiable {
    let id: Int
    let title: String?
    let country: String?
    let actors_key: String?
    let status: String?
    let current_stage: String?
    let first_event_at: String?
    let last_progress_at: String?
    let created_at: String?
    let updated_at: String?
    let version: Int?
}

struct TimelineEvent: Decodable, Identifiable {
    let id: Int?
    let storyline_id: Int?
    let stage: String?
    let stage_label: String?
    let event_at: String?
    let detected_at: String?
    let title: String?
    let summary: String?
    let original_text: String?
    let source_kind: String?
    let source_ref: String?
    let level_a: Int?
    let weight_r: Double?
    let credibility: String?
    let actor: String?
    let target: String?
    let action: String?
    let fact: String?
    let claim_status: String?
    let source_name: String?
    let new_old: String?
    let prev_stage: String?
    let created_at: String?
}

struct StorylineDetail: Decodable {
    let storyline: Storyline
    let timeline: [TimelineEvent]
    let events: [TimelineEvent]
}

struct PushRecord: Decodable, Identifiable {
    let id: Int
    let kind: String?
    let title: String?
    let body: String?
    let level: String?
    let storyline_id: Int?
    let status: String?
    let attempts: Int?
    let last_error: String?
    let created_at: String?
    let sent_at: String?
    let published_at: String?
    let fetched_at: String?
    let detected_at: String?
    let latency_total_s: Double?
    let latency_breach: Int?
    let stuck_segment: String?

    private enum CodingKeys: String, CodingKey {
        case id, kind, title, body, level, storyline_id, status, attempts
        case last_error, created_at, sent_at, published_at, fetched_at, detected_at
        case latency_total_s, latency_breach, stuck_segment
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        kind = try container.decodeIfPresent(String.self, forKey: .kind)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        body = try container.decodeIfPresent(String.self, forKey: .body)
        level = decodeFlexibleString(from: container, forKey: .level)
        storyline_id = try container.decodeIfPresent(Int.self, forKey: .storyline_id)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        attempts = try container.decodeIfPresent(Int.self, forKey: .attempts)
        last_error = try container.decodeIfPresent(String.self, forKey: .last_error)
        created_at = try container.decodeIfPresent(String.self, forKey: .created_at)
        sent_at = try container.decodeIfPresent(String.self, forKey: .sent_at)
        published_at = try container.decodeIfPresent(String.self, forKey: .published_at)
        fetched_at = try container.decodeIfPresent(String.self, forKey: .fetched_at)
        detected_at = try container.decodeIfPresent(String.self, forKey: .detected_at)
        latency_total_s = try container.decodeIfPresent(Double.self, forKey: .latency_total_s)
        latency_breach = try container.decodeIfPresent(Int.self, forKey: .latency_breach)
        stuck_segment = try container.decodeIfPresent(String.self, forKey: .stuck_segment)
    }
}

struct Endpoint: Decodable, Identifiable {
    let id: Int?
    let kind: String?
    let last_ok_at: String?
    let last_error: String?
    let consecutive_failures: Int?
    let last_status: Int?

    private enum CodingKeys: String, CodingKey {
        case id, kind, last_ok_at, last_error, consecutive_failures, last_status
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(Int.self, forKey: .id)
        kind = try container.decodeIfPresent(String.self, forKey: .kind)
        last_ok_at = try container.decodeIfPresent(String.self, forKey: .last_ok_at)
        last_error = try container.decodeIfPresent(String.self, forKey: .last_error)
        consecutive_failures = try container.decodeIfPresent(Int.self, forKey: .consecutive_failures)
        if let value = try? container.decodeIfPresent(Int.self, forKey: .last_status) {
            last_status = value
        } else if let text = try? container.decodeIfPresent(String.self, forKey: .last_status) {
            last_status = Int(text)
        } else {
            last_status = nil
        }
    }
}

struct WatchAccount: Decodable, Identifiable {
    let id: Int
    let platform: String?
    let handle: String?
    let display_name: String?
    let category: String?
    let tier: String?
    let verified: Bool?
    let enabled: Bool?
    let endpoints: [Endpoint]?

    private enum CodingKeys: String, CodingKey {
        case id, platform, handle, display_name, category, tier, verified, enabled, endpoints
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        platform = try container.decodeIfPresent(String.self, forKey: .platform)
        handle = try container.decodeIfPresent(String.self, forKey: .handle)
        display_name = try container.decodeIfPresent(String.self, forKey: .display_name)
        category = try container.decodeIfPresent(String.self, forKey: .category)
        tier = decodeFlexibleString(from: container, forKey: .tier)
        verified = decodeFlexibleBool(from: container, forKey: .verified)
        enabled = decodeFlexibleBool(from: container, forKey: .enabled)
        endpoints = try container.decodeIfPresent([Endpoint].self, forKey: .endpoints)
    }
}

struct HealthData: Decodable {
    struct Snapshot: Decodable {
        let overall: String?
        let live: Bool?
        let shadow_mode: Bool?
    }

    struct ServiceBoard: Decodable {
        let overall: String?
    }

    let snapshot: Snapshot?
    let service_board: ServiceBoard?
}

private func decodeFlexibleString<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K) -> String? {
    if let value = try? container.decodeIfPresent(String.self, forKey: key) {
        return value
    }
    if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
        return String(value)
    }
    return nil
}

private func decodeFlexibleBool<K: CodingKey>(from container: KeyedDecodingContainer<K>, forKey key: K) -> Bool? {
    if let value = try? container.decodeIfPresent(Bool.self, forKey: key) {
        return value
    }
    if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
        return value != 0
    }
    if let value = try? container.decodeIfPresent(String.self, forKey: key) {
        switch value.lowercased() {
        case "true", "1", "yes": return true
        case "false", "0", "no": return false
        default: return nil
        }
    }
    return nil
}

func StageInfo(stage: String?) -> (label: String, emoji: String) {
    switch stage?.lowercased() {
    case "strike": return ("打击", "⚔️")
    case "counter": return ("反击", "🚀")
    case "deployment": return ("调兵", "🚢")
    case "threat": return ("威胁", "⚠️")
    case "response": return ("回应", "🗣️")
    case "mediation": return ("斡旋", "🤝")
    case "deescalation": return ("降温", "🕊️")
    case "statement": return ("表态", "📢")
    default: return ("其他", "🌍")
    }
}

enum DateParse {
    static func parse(_ string: String?) -> Date? {
        guard var text = string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }

        if text.count > 10 {
            let position = text.index(text.startIndex, offsetBy: 10)
            if text[position] == " " {
                text.replaceSubrange(position...position, with: "T")
            }
        }

        let isoWithFraction = ISO8601DateFormatter()
        isoWithFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = isoWithFraction.date(from: text) {
            return date
        }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) {
            return date
        }

        let formats = [
            "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX",
            "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX",
            "yyyy-MM-dd'T'HH:mm:ssXXXXX",
            "yyyy-MM-dd'T'HH:mm:ss.SSSSSS",
            "yyyy-MM-dd'T'HH:mm:ss.SSS",
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd HH:mm:ss.SSSXXXXX",
            "yyyy-MM-dd HH:mm:ssXXXXX",
            "yyyy-MM-dd HH:mm:ss.SSS",
            "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd"
        ]

        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.dateFormat = format
            formatter.isLenient = false
            if let date = formatter.date(from: text) {
                return date
            }
        }

        return nil
    }
}

enum BeijingTime {
    static func format(_ raw: String?, seconds: Bool = false) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        guard let date = DateParse.parse(text) else { return nil }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = seconds ? "yyyy-MM-dd HH:mm:ss" : "yyyy-MM-dd HH:mm"
        return formatter.string(from: date) + "（北京时间）"
    }
}
