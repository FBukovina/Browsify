import Foundation

public struct AgentPolicy: Codable, Equatable, Sendable {
    public var allowedHosts: [String]
    public var blockedHosts: [String]
    public var maxSteps: Int
    public var maxNavigations: Int
    public var allowDownloads: Bool
    public var allowFileURLs: Bool
    public var allowInternalPages: Bool

    public init(
        allowedHosts: [String] = [],
        blockedHosts: [String] = [],
        maxSteps: Int = 80,
        maxNavigations: Int = 40,
        allowDownloads: Bool = false,
        allowFileURLs: Bool = false,
        allowInternalPages: Bool = true
    ) {
        self.allowedHosts = allowedHosts
        self.blockedHosts = blockedHosts
        self.maxSteps = maxSteps
        self.maxNavigations = maxNavigations
        self.allowDownloads = allowDownloads
        self.allowFileURLs = allowFileURLs
        self.allowInternalPages = allowInternalPages
    }

    public static let `default` = AgentPolicy()

    enum CodingKeys: String, CodingKey {
        case allowedHosts, blockedHosts, maxSteps, maxNavigations
        case allowDownloads, allowFileURLs, allowInternalPages
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        allowedHosts = try container.decodeIfPresent([String].self, forKey: .allowedHosts) ?? []
        blockedHosts = try container.decodeIfPresent([String].self, forKey: .blockedHosts) ?? []
        maxSteps = try container.decodeIfPresent(Int.self, forKey: .maxSteps) ?? 80
        maxNavigations = try container.decodeIfPresent(Int.self, forKey: .maxNavigations) ?? 40
        allowDownloads = try container.decodeIfPresent(Bool.self, forKey: .allowDownloads) ?? false
        allowFileURLs = try container.decodeIfPresent(Bool.self, forKey: .allowFileURLs) ?? false
        allowInternalPages = try container.decodeIfPresent(Bool.self, forKey: .allowInternalPages) ?? true
    }

    public func checkNavigation(to url: String, stepsUsed: Int, navigationsUsed: Int) -> PolicyDecision {
        if stepsUsed >= maxSteps {
            return .deny(reason: "step budget exhausted")
        }
        if navigationsUsed >= maxNavigations {
            return .deny(reason: "navigation budget exhausted")
        }

        let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("file:") {
            return allowFileURLs ? .allow : .deny(reason: "file URLs are not allowed")
        }
        if InternalURL.isInternal(trimmed) {
            return allowInternalPages ? .allow : .deny(reason: "internal pages are not allowed")
        }
        if AdBlockList.shouldBlock(url: trimmed) {
            return .deny(reason: "blocked by ad host list")
        }
        if let host = AdBlockList.host(of: trimmed) {
            if blockedHosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
                return .deny(reason: "host is blocked by policy")
            }
            if !allowedHosts.isEmpty {
                let allowed = allowedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
                if !allowed {
                    return .deny(reason: "host is not on the allowlist")
                }
            }
        }
        return .allow
    }

    public func checkAction(stepsUsed: Int) -> PolicyDecision {
        stepsUsed >= maxSteps ? .deny(reason: "step budget exhausted") : .allow
    }
}

public enum PolicyDecision: Equatable, Sendable {
    case allow
    case deny(reason: String)

    public var isAllowed: Bool {
        if case .allow = self { return true }
        return false
    }

    public var denialReason: String? {
        if case let .deny(reason) = self { return reason }
        return nil
    }
}

public struct AgentBudget: Equatable, Sendable {
    public var stepsUsed: Int
    public var navigationsUsed: Int

    public init(stepsUsed: Int = 0, navigationsUsed: Int = 0) {
        self.stepsUsed = stepsUsed
        self.navigationsUsed = navigationsUsed
    }
}
