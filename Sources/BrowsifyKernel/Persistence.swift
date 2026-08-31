import Foundation

public enum AppPaths {
    public static let directoryName = "Browsify"

    public static func applicationSupport(fileManager: FileManager = .default) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent(directoryName, isDirectory: true)
    }

    public static func settingsFile(fileManager: FileManager = .default) -> URL {
        applicationSupport(fileManager: fileManager).appendingPathComponent("settings.json")
    }

    public static func bookmarksFile(fileManager: FileManager = .default) -> URL {
        applicationSupport(fileManager: fileManager).appendingPathComponent("bookmarks.json")
    }

    public static func agentSocket(fileManager: FileManager = .default) -> URL {
        applicationSupport(fileManager: fileManager).appendingPathComponent("agent.sock")
    }

    public static func ensureApplicationSupport(fileManager: FileManager = .default) throws {
        try fileManager.createDirectory(at: applicationSupport(fileManager: fileManager), withIntermediateDirectories: true)
    }
}

public enum SettingsStore {
    public static func load(from url: URL = AppPaths.settingsFile()) -> BrowserSettings {
        guard let data = try? Data(contentsOf: url) else {
            return BrowserSettings()
        }
        return (try? JSONDecoder.browsify.decode(BrowserSettings.self, from: data)) ?? BrowserSettings()
    }

    public static func save(_ settings: BrowserSettings, to url: URL = AppPaths.settingsFile()) throws {
        try AppPaths.ensureApplicationSupport()
        let data = try JSONEncoder.pretty.encode(settings)
        try data.write(to: url, options: .atomic)
    }
}

public enum BookmarkStore {
    public static func load(from url: URL = AppPaths.bookmarksFile()) -> [Bookmark] {
        guard let data = try? Data(contentsOf: url) else {
            return []
        }
        return (try? JSONDecoder.browsify.decode([Bookmark].self, from: data)) ?? []
    }

    public static func save(_ bookmarks: [Bookmark], to url: URL = AppPaths.bookmarksFile()) throws {
        try AppPaths.ensureApplicationSupport()
        let data = try JSONEncoder.pretty.encode(bookmarks)
        try data.write(to: url, options: .atomic)
    }
}

public extension JSONEncoder {
    static var pretty: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
