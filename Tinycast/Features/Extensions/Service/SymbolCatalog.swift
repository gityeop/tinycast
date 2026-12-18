import Foundation

struct SymbolCategory: Identifiable, Hashable, Sendable {
    let id: String
    let title: String

    static let suggested = SymbolCategory(id: "tinycast.suggested", title: "Suggested")
    static let all = SymbolCategory(id: "tinycast.all", title: "All Symbols")
    static let bundled = SymbolCategory(id: "tinycast.bundled", title: "Oncast")
}

struct SymbolCatalog: Sendable {
    static let shared = SymbolCatalog()

    static let suggested = Lucide.bundled + [
        "zap", "coffee", "moon", "sun", "power", "battery-full",
        "eye", "bell", "sparkles", "wand-sparkles", "calendar", "clock",
        "timer", "hourglass", "alarm-clock", "file-text", "text-align-start", "list-checks",
        "list", "sticky-note", "folder", "inbox", "archive", "book-open",
        "bookmark", "mail", "message-square", "send", "phone", "video",
        "users", "messages-square", "music", "volume-2", "headphones", "image",
        "camera", "play", "pause", "paintbrush", "drama", "terminal",
        "code", "hammer", "wrench", "bug", "cpu", "memory-stick",
        "hard-drive", "server", "package", "settings", "sliders-horizontal", "network",
        "globe", "link", "wifi", "monitor", "keyboard", "mouse-pointer-click",
        "grid-2x2", "lock", "key", "shield", "credit-card", "shopping-cart",
        "banknote", "chart-column", "chart-pie", "square-function", "hash", "brain",
        "star", "heart", "flag", "tag", "map", "map-pin",
        "plane", "car", "leaf", "flame", "droplet", "snowflake",
        "cloud", "gift", "trash-2", "refresh-cw",
    ].map { "lucide:" + $0 }

    private static let subjects = [
        "Arrows": "arrow chevron direction", "Communication": "chat message mail phone",
        "Devices": "device computer laptop monitor", "Development": "code terminal development",
        "Files": "file folder document", "Maps": "map location navigation",
        "Media": "media music video audio", "Nature": "nature plant animal",
        "People": "person user people", "Security": "security lock shield",
        "Shapes": "shape geometric", "Text Formatting": "text typography formatting",
        "Time": "time clock calendar", "Weather": "weather cloud rain"
    ]

    let symbols: [String]
    let categories: [SymbolCategory]
    private let terms: [String: String]

    private init() {
        symbols = Lucide.bundled + Lucide.glyphs.keys.sorted().map { "lucide:" + $0 }
        categories = [.suggested, .bundled, .all] + Self.subjects.keys.sorted().map {
            SymbolCategory(id: $0, title: $0)
        }
        var index = [
            "bluetooth": "bluetooth wireless pair device", "BrandGitHub": "github git repository code brand",
            "BrandDiscord": "discord chat community brand", "BrandX": "x twitter social brand"
        ]
        for glyph in Lucide.glyphs.values {
            index["lucide:" + glyph.name] = glyph.terms
        }
        for (key, name) in Lucide.names.merging(Lucide.pickerNames, uniquingKeysWith: { first, _ in first }) {
            index["lucide:" + name, default: ""] += " " + key
        }
        terms = index
    }

    static func title(_ symbol: String) -> String {
        symbol.hasPrefix("lucide:") ? String(symbol.dropFirst("lucide:".count)) : symbol
    }

    func symbols(in category: SymbolCategory) -> [String] {
        switch category {
        case .suggested: return Self.suggested
        case .bundled: return Lucide.bundled
        case .all: return symbols
        default:
            let tags = Self.subjects[category.id]!.split(separator: " ")
            return symbols.filter { symbol in tags.contains { terms[symbol]!.contains($0) } }
        }
    }

    func search(_ query: String, in category: SymbolCategory) -> [String] {
        let words = query.lowercased().split { $0.isWhitespace || $0 == "." || $0 == "-" }
        guard !words.isEmpty else { return symbols(in: category) }
        let pool = category == .suggested ? symbols : symbols(in: category)
        return pool.filter { symbol in words.allSatisfy { terms[symbol]!.contains($0) } }
    }
}
