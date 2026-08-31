import Foundation

public struct BrowserSettings: Codable, Equatable, Sendable {
    public var homepage: String
    public var searchEngine: SearchEngine
    public var adblockEnabled: Bool
    public var appearance: AppearanceSettings
    public var startPage: StartPageSettings

    public init(
        homepage: String = InternalURL.make(.start),
        searchEngine: SearchEngine = .duckDuckGo,
        adblockEnabled: Bool = true,
        appearance: AppearanceSettings = AppearanceSettings(),
        startPage: StartPageSettings = StartPageSettings()
    ) {
        self.homepage = homepage
        self.searchEngine = searchEngine
        self.adblockEnabled = adblockEnabled
        self.appearance = appearance
        self.startPage = startPage
    }

    enum CodingKeys: String, CodingKey {
        case homepage
        case searchEngine = "search_engine"
        case adblockEnabled = "adblock_enabled"
        case appearance
        case startPage = "start_page"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        homepage = try container.decodeIfPresent(String.self, forKey: .homepage) ?? InternalURL.make(.start)
        searchEngine = try container.decodeIfPresent(SearchEngine.self, forKey: .searchEngine) ?? .duckDuckGo
        adblockEnabled = try container.decodeIfPresent(Bool.self, forKey: .adblockEnabled) ?? true
        appearance = try container.decodeIfPresent(AppearanceSettings.self, forKey: .appearance) ?? AppearanceSettings()
        startPage = try container.decodeIfPresent(StartPageSettings.self, forKey: .startPage) ?? StartPageSettings()
    }
}

public enum SearchEngine: String, Codable, CaseIterable, Equatable, Sendable {
    case google
    case duckDuckGo = "duck-duck-go"
    case brave
    case bing

    public var label: String {
        switch self {
        case .google: return "Google"
        case .duckDuckGo: return "DuckDuckGo"
        case .brave: return "Brave"
        case .bing: return "Bing"
        }
    }

    public func searchURL(query: String) -> String {
        let escaped = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "+")
        switch self {
        case .google: return "https://www.google.com/search?q=\(escaped)"
        case .duckDuckGo: return "https://duckduckgo.com/?q=\(escaped)"
        case .brave: return "https://search.brave.com/search?q=\(escaped)"
        case .bing: return "https://www.bing.com/search?q=\(escaped)"
        }
    }
}

public struct AppearanceSettings: Codable, Equatable, Sendable {
    public var theme: ThemePreset
    public var chromeDensity: ChromeDensity

    public init(theme: ThemePreset = .graphite, chromeDensity: ChromeDensity = .cozy) {
        self.theme = theme
        self.chromeDensity = chromeDensity
    }

    enum CodingKeys: String, CodingKey {
        case theme
        case chromeDensity = "chrome_density"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        theme = try container.decodeIfPresent(ThemePreset.self, forKey: .theme) ?? .graphite
        chromeDensity = try container.decodeIfPresent(ChromeDensity.self, forKey: .chromeDensity) ?? .cozy
    }
}

public enum ThemePreset: String, Codable, CaseIterable, Equatable, Sendable {
    case graphite
    case paper
    case forest
    case sunset

    public var label: String {
        switch self {
        case .graphite: return "Graphite"
        case .paper: return "Paper"
        case .forest: return "Forest"
        case .sunset: return "Sunset"
        }
    }
}

public enum ChromeDensity: String, Codable, CaseIterable, Equatable, Sendable {
    case compact
    case cozy

    public var label: String {
        rawValue.capitalized
    }
}

public struct StartPageSettings: Codable, Equatable, Sendable {
    public var showQuickTips: Bool
    public var showHomepageCard: Bool
    public var showSearchEngineCard: Bool
    public var showBookmarks: Bool
    public var bookmarksLayout: BookmarksLayout

    public init(
        showQuickTips: Bool = true,
        showHomepageCard: Bool = true,
        showSearchEngineCard: Bool = true,
        showBookmarks: Bool = true,
        bookmarksLayout: BookmarksLayout = .grid
    ) {
        self.showQuickTips = showQuickTips
        self.showHomepageCard = showHomepageCard
        self.showSearchEngineCard = showSearchEngineCard
        self.showBookmarks = showBookmarks
        self.bookmarksLayout = bookmarksLayout
    }

    enum CodingKeys: String, CodingKey {
        case showQuickTips = "show_quick_tips"
        case showHomepageCard = "show_homepage_card"
        case showSearchEngineCard = "show_search_engine_card"
        case showBookmarks = "show_bookmarks"
        case bookmarksLayout = "bookmarks_layout"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        showQuickTips = try container.decodeIfPresent(Bool.self, forKey: .showQuickTips) ?? true
        showHomepageCard = try container.decodeIfPresent(Bool.self, forKey: .showHomepageCard) ?? true
        showSearchEngineCard = try container.decodeIfPresent(Bool.self, forKey: .showSearchEngineCard) ?? true
        showBookmarks = try container.decodeIfPresent(Bool.self, forKey: .showBookmarks) ?? true
        bookmarksLayout = try container.decodeIfPresent(BookmarksLayout.self, forKey: .bookmarksLayout) ?? .grid
    }
}

public enum BookmarksLayout: String, Codable, CaseIterable, Equatable, Sendable {
    case grid
    case list
}
