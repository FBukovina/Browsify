import Foundation

public enum InternalPage: String, Codable, CaseIterable, Equatable, Sendable {
    case start
    case settings
    case bookmarks
    case about
    case privacy
    case creator
}

public enum InternalURL {
    public static let scheme = "browsify"
    public static let host = "app"

    public static func make(_ page: InternalPage) -> String {
        "\(scheme)://\(host)/\(page.rawValue)"
    }

    public static func isInternal(_ url: String) -> Bool {
        url.lowercased().hasPrefix("\(scheme)://")
    }

    public static func parse(_ url: String) -> InternalPage? {
        guard isInternal(url), let parsed = URL(string: url) else {
            return nil
        }

        let path = parsed.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.isEmpty || path == "/" {
            return .start
        }
        return InternalPage(rawValue: path)
    }

    public static func title(for url: String) -> String {
        switch parse(url) {
        case .settings: return "Settings"
        case .bookmarks: return "Bookmarks"
        case .about: return "About Browsify"
        case .privacy: return "Privacy"
        case .creator: return "Creator"
        case .start, .none: return isInternal(url) ? "Start Page" : url
        }
    }

    public static func hostLabel(for url: String) -> String {
        if isInternal(url) {
            return title(for: url)
        }

        guard let parsed = URL(string: url), let host = parsed.host, !host.isEmpty else {
            return url
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
