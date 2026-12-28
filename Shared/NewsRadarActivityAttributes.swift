import ActivityKit
import Foundation

struct NewsRadarActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var emoji: String
        var title: String
        var stage: String
        var stageLabel: String
        var levelA: Int?
        var latestTitle: String?
        var latestSummary: String?
        var newOld: String?
        var updatedAt: Date
        var lastProgressAt: Date?
    }

    var storylineId: Int
}

enum NewOldLabel {
    static func text(_ raw: String?) -> String? {
        guard let raw else { return nil }
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() {
        case "NEW":
            return "【新】"
        case "OLD":
            return "【旧】"
        default:
            return nil
        }
    }
}

enum StageEmoji {
    static func emoji(stage: String?, text: String?) -> String {
        let source = text ?? ""
        let keywordRules: [([String], String)] = [
            (["空袭", "轰炸"], "✈️"),
            (["导弹"], "🚀"),
            (["军舰", "舰队", "航母"], "🚢"),
            (["地震"], "🌍"),
            (["海啸"], "🌊"),
            (["制裁"], "🚫"),
            (["关税"], "💰"),
            (["股市", "暴跌", "市场大跌"], "📉"),
            (["战争", "开战"], "⚔️")
        ]

        for (keywords, emoji) in keywordRules where keywords.contains(where: { source.contains($0) }) {
            return emoji
        }

        switch stage?.lowercased() {
        case "strike": return "⚔️"
        case "counter": return "🚀"
        case "deployment": return "🚢"
        case "threat": return "⚠️"
        case "response": return "🗣️"
        case "mediation": return "🤝"
        case "deescalation": return "🕊️"
        case "statement": return "📢"
        default: return "🌍"
        }
    }

    static func label(stage: String?) -> String {
        switch stage?.lowercased() {
        case "strike": return "打击"
        case "counter": return "反击"
        case "deployment": return "调兵"
        case "threat": return "威胁"
        case "response": return "回应"
        case "mediation": return "斡旋"
        case "deescalation": return "降温"
        case "statement": return "表态"
        default: return "其他"
        }
    }
}
