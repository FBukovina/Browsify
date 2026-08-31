import Foundation

public struct PageSnapshot: Codable, Equatable, Sendable {
    public var url: String
    public var title: String
    public var refs: [SnapshotRef]

    public init(url: String, title: String, refs: [SnapshotRef]) {
        self.url = url
        self.title = title
        self.refs = refs
    }
}

public struct SnapshotRef: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var role: String
    public var name: String
    public var tag: String
    public var value: String?
    public var href: String?
    public var placeholder: String?
    public var disabled: Bool
    public var visible: Bool

    public init(
        id: String,
        role: String,
        name: String,
        tag: String,
        value: String? = nil,
        href: String? = nil,
        placeholder: String? = nil,
        disabled: Bool = false,
        visible: Bool = true
    ) {
        self.id = id
        self.role = role
        self.name = name
        self.tag = tag
        self.value = value
        self.href = href
        self.placeholder = placeholder
        self.disabled = disabled
        self.visible = visible
    }
}

public enum PageAction: Codable, Equatable, Sendable {
    case click(ref: String)
    case type(ref: String, text: String, submit: Bool)
    case select(ref: String, value: String)
    case press(key: String)
    case hover(ref: String)

    enum CodingKeys: String, CodingKey {
        case type
        case ref
        case text
        case submit
        case value
        case key
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "click":
            self = .click(ref: try container.decode(String.self, forKey: .ref))
        case "type":
            self = .type(
                ref: try container.decode(String.self, forKey: .ref),
                text: try container.decode(String.self, forKey: .text),
                submit: try container.decodeIfPresent(Bool.self, forKey: .submit) ?? false
            )
        case "select":
            self = .select(
                ref: try container.decode(String.self, forKey: .ref),
                value: try container.decode(String.self, forKey: .value)
            )
        case "press":
            self = .press(key: try container.decode(String.self, forKey: .key))
        case "hover":
            self = .hover(ref: try container.decode(String.self, forKey: .ref))
        default:
            throw DecodingError.dataCorruptedError(forKey: .type, in: container, debugDescription: "Unknown action type \(type)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .click(ref):
            try container.encode("click", forKey: .type)
            try container.encode(ref, forKey: .ref)
        case let .type(ref, text, submit):
            try container.encode("type", forKey: .type)
            try container.encode(ref, forKey: .ref)
            try container.encode(text, forKey: .text)
            try container.encode(submit, forKey: .submit)
        case let .select(ref, value):
            try container.encode("select", forKey: .type)
            try container.encode(ref, forKey: .ref)
            try container.encode(value, forKey: .value)
        case let .press(key):
            try container.encode("press", forKey: .type)
            try container.encode(key, forKey: .key)
        case let .hover(ref):
            try container.encode("hover", forKey: .type)
            try container.encode(ref, forKey: .ref)
        }
    }

    public var summary: String {
        switch self {
        case let .click(ref): return "click \(ref)"
        case let .type(ref, _, _): return "type \(ref)"
        case let .select(ref, _): return "select \(ref)"
        case let .press(key): return "press \(key)"
        case let .hover(ref): return "hover \(ref)"
        }
    }
}

public struct ActReceipt: Codable, Equatable, Sendable {
    public var ok: Bool
    public var url: String
    public var title: String
    public var action: String
    public var error: String?
    public var snapshot: PageSnapshot?

    public init(
        ok: Bool,
        url: String,
        title: String,
        action: String,
        error: String? = nil,
        snapshot: PageSnapshot? = nil
    ) {
        self.ok = ok
        self.url = url
        self.title = title
        self.action = action
        self.error = error
        self.snapshot = snapshot
    }
}

public struct TabSummary: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var url: String
    public var isInternal: Bool
    public var isLoading: Bool
    public var isAgentOwned: Bool

    public init(
        id: String,
        title: String,
        url: String,
        isInternal: Bool,
        isLoading: Bool,
        isAgentOwned: Bool = false
    ) {
        self.id = id
        self.title = title
        self.url = url
        self.isInternal = isInternal
        self.isLoading = isLoading
        self.isAgentOwned = isAgentOwned
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case url
        case isInternal = "is_internal"
        case isLoading = "is_loading"
        case isAgentOwned = "is_agent_owned"
    }
}
