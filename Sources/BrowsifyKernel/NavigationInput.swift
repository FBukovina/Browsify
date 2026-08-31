import Foundation

public enum NavigationInput {
    public static func normalize(_ input: String, settings: BrowserSettings) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return settings.homepage
        }
        if InternalURL.isInternal(trimmed) {
            return trimmed
        }
        if let url = URL(string: trimmed), url.scheme != nil, url.host != nil {
            return trimmed
        }
        if looksLikeHost(trimmed) {
            return "https://\(trimmed)"
        }
        return settings.searchEngine.searchURL(query: trimmed)
    }

    public static func looksLikeHost(_ value: String) -> Bool {
        value.contains(".") && !value.contains(" ") && !value.lowercased().hasPrefix("about:")
    }
}
