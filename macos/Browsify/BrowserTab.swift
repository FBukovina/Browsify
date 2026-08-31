import Foundation
import BrowsifyKernel

struct BrowserTab: Identifiable, Equatable {
    let id: UUID
    var url: String
    var title: String
    var isLoading: Bool
    var history: [String]
    var historyIndex: Int
    var isAgentOwned: Bool

    init(
        id: UUID = UUID(),
        url: String,
        title: String,
        isLoading: Bool = false,
        history: [String] = [],
        historyIndex: Int = 0,
        isAgentOwned: Bool = false
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.isLoading = isLoading
        self.history = history.isEmpty ? [url] : history
        self.historyIndex = historyIndex
        self.isAgentOwned = isAgentOwned
    }

    var hostLabel: String {
        InternalURL.hostLabel(for: url)
    }

    var isInternal: Bool {
        InternalURL.isInternal(url)
    }
}
