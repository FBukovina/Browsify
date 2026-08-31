import Foundation

public enum AdBlockList {
    public static let hosts: [String] = [
        "doubleclick.net",
        "googlesyndication.com",
        "googleadservices.com",
        "adservice.google.com",
        "adnxs.com",
        "ads.yahoo.com",
        "taboola.com",
        "outbrain.com",
        "scorecardresearch.com",
        "zedo.com",
        "criteo.com",
        "quantserve.com",
        "pubmatic.com",
        "rubiconproject.com",
        "2mdn.net",
        "amazon-adsystem.com",
        "advertising.com",
        "adsrvr.org",
        "moatads.com",
        "media.net",
    ]

    public static func host(of url: String) -> String? {
        guard let parsed = URL(string: url), let host = parsed.host?.lowercased(), !host.isEmpty else {
            return nil
        }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    public static func shouldBlock(url: String) -> Bool {
        guard let host = host(of: url) else {
            return false
        }
        return hosts.contains { blocked in
            host == blocked || host.hasSuffix("." + blocked)
        }
    }

    public static func contentRuleListJSON() throws -> String {
        let rules: [[String: Any]] = hosts.map { host in
            let escaped = NSRegularExpression.escapedPattern(for: host)
            return [
                "trigger": [
                    "url-filter": "https?://([^/]*\\.)?\(escaped)",
                    "resource-type": ["document", "image", "style-sheet", "script", "font", "raw", "svg-document", "media", "popup"],
                ],
                "action": ["type": "block"],
            ]
        }
        let data = try JSONSerialization.data(withJSONObject: rules, options: [.prettyPrinted, .sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }
}
