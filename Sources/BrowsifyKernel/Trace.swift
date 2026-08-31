import Foundation

public struct TraceEvent: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var at: TimeInterval
    public var kind: String
    public var tabId: String?
    public var url: String?
    public var detail: String
    public var denied: Bool

    public init(
        id: String = UUID().uuidString,
        at: TimeInterval = Date().timeIntervalSince1970,
        kind: String,
        tabId: String? = nil,
        url: String? = nil,
        detail: String,
        denied: Bool = false
    ) {
        self.id = id
        self.at = at
        self.kind = kind
        self.tabId = tabId
        self.url = url
        self.detail = detail
        self.denied = denied
    }
}

public struct TraceLog: Codable, Equatable, Sendable {
    public var events: [TraceEvent]

    public init(events: [TraceEvent] = []) {
        self.events = events
    }

    public mutating func append(_ event: TraceEvent, limit: Int = 200) {
        events.append(event)
        if events.count > limit {
            events.removeFirst(events.count - limit)
        }
    }
}
