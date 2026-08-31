import Foundation

public struct Bookmark: Codable, Equatable, Identifiable, Sendable {
    public var id: UInt64
    public var title: String
    public var url: String
    public var createdAt: UInt64

    public init(id: UInt64, title: String, url: String, createdAt: UInt64 = UInt64(Date().timeIntervalSince1970)) {
        self.id = id
        self.title = title
        self.url = url
        self.createdAt = createdAt
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case url
        case createdAt = "created_at"
    }
}
