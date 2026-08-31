import Combine
import Foundation
import WebKit
import BrowsifyKernel

@MainActor
final class BrowserController: ObservableObject {
    @Published var tabs: [BrowserTab] = []
    @Published var activeTabID: BrowserTab.ID?
    @Published var settings: BrowserSettings
    @Published var bookmarks: [Bookmark]
    @Published var previewAppearance: AppearanceSettings?
    @Published var addressDraft: String = ""
    @Published var isEditingAddress = false
    @Published var agentClientCount = 0
    @Published var lastAgentDetail: String?
    @Published var policy: AgentPolicy
    @Published var trace = TraceLog()

    let webViews = TabWebViewStore()
    private let agentServer = AgentSocketServer()
    private var nextBookmarkID: UInt64
    private var budget = AgentBudget()

    var activeTab: BrowserTab? {
        tabs.first { $0.id == activeTabID }
    }

    var activeIndex: Int? {
        tabs.firstIndex { $0.id == activeTabID }
    }

    var effectiveAppearance: AppearanceSettings {
        previewAppearance ?? settings.appearance
    }

    var effectivePalette: BrowsifyPalette {
        BrowsifyPalette.palette(for: effectiveAppearance.theme)
    }

    var isBookmarked: Bool {
        guard let url = activeTab?.url else { return false }
        return bookmarks.contains { $0.url == url }
    }

    var canGoBack: Bool {
        activeTab.map { $0.historyIndex > 0 } ?? false
    }

    var canGoForward: Bool {
        guard let tab = activeTab else { return false }
        return tab.historyIndex + 1 < tab.history.count
    }

    init() {
        let loadedSettings = SettingsStore.load()
        let loadedBookmarks = BookmarkStore.load()
        settings = loadedSettings
        bookmarks = loadedBookmarks
        policy = .default
        nextBookmarkID = (loadedBookmarks.map(\.id).max() ?? 0) + 1
        openTab(url: loadedSettings.homepage, activate: true)
        startAgentServer()
        Task {
            await ContentBlocker.shared.prepare()
            webViews.updateContentBlocking(enabled: settings.adblockEnabled)
        }
    }

    func persist() {
        try? SettingsStore.save(settings)
        try? BookmarkStore.save(bookmarks)
    }

    @discardableResult
    func openTab(url: String? = nil, activate: Bool = true, agentOwned: Bool = false) -> BrowserTab {
        let resolved = NavigationInput.normalize(url ?? settings.homepage, settings: settings)
        var tab = BrowserTab(url: resolved, title: InternalURL.title(for: resolved), isAgentOwned: agentOwned)
        tab.history = [resolved]
        tabs.append(tab)
        if activate {
            select(tab.id)
        }
        load(tabID: tab.id, url: resolved, pushHistory: false)
        return tab
    }

    func select(_ id: BrowserTab.ID) {
        activeTabID = id
        if !isEditingAddress {
            addressDraft = tabs.first { $0.id == id }?.url ?? ""
        }
        discardPreviewIfNeeded()
    }

    func closeTab(_ id: BrowserTab.ID) {
        let index = tabs.firstIndex { $0.id == id }
        webViews.remove(id)
        tabs.removeAll { $0.id == id }
        if tabs.isEmpty {
            openTab(url: settings.homepage, activate: true)
            return
        }
        if activeTabID == id {
            let next = min(index ?? 0, tabs.count - 1)
            select(tabs[next].id)
        }
        discardPreviewIfNeeded()
    }

    func closeActiveTab() {
        if let id = activeTabID {
            closeTab(id)
        }
    }

    func selectOffset(_ offset: Int) {
        guard !tabs.isEmpty, let index = activeIndex else { return }
        let next = (index + offset + tabs.count) % tabs.count
        select(tabs[next].id)
    }

    func navigateActive(to input: String) {
        guard let id = activeTabID else { return }
        navigate(tabID: id, to: input)
    }

    func navigate(tabID: BrowserTab.ID, to input: String, pushHistory: Bool = true) {
        let url = NavigationInput.normalize(input, settings: settings)
        load(tabID: tabID, url: url, pushHistory: pushHistory)
        select(tabID)
    }

    func goHome() {
        navigateActive(to: settings.homepage)
    }

    func reload() {
        guard let tab = activeTab else { return }
        if InternalURL.isInternal(tab.url) {
            mutate(tab.id) { $0.isLoading = false }
            return
        }
        mutate(tab.id) { $0.isLoading = true }
        webViews.webView(for: tab.id).reload()
    }

    func goBack() {
        guard let tab = activeTab, tab.historyIndex > 0 else { return }
        let index = tab.historyIndex - 1
        let url = tab.history[index]
        mutate(tab.id) { $0.historyIndex = index }
        load(tabID: tab.id, url: url, pushHistory: false)
    }

    func goForward() {
        guard let tab = activeTab, tab.historyIndex + 1 < tab.history.count else { return }
        let index = tab.historyIndex + 1
        let url = tab.history[index]
        mutate(tab.id) { $0.historyIndex = index }
        load(tabID: tab.id, url: url, pushHistory: false)
    }

    func openInternal(_ page: InternalPage) {
        navigateActive(to: InternalURL.make(page))
    }

    func toggleBookmark() {
        guard let tab = activeTab else { return }
        if let index = bookmarks.firstIndex(where: { $0.url == tab.url }) {
            bookmarks.remove(at: index)
        } else {
            bookmarks.append(Bookmark(id: nextBookmarkID, title: tab.title.isEmpty ? tab.url : tab.title, url: tab.url))
            nextBookmarkID += 1
        }
        persist()
    }

    func removeBookmark(id: UInt64) {
        bookmarks.removeAll { $0.id == id }
        persist()
    }

    func applySettings(_ next: BrowserSettings) {
        var next = next
        if next.homepage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            next.homepage = InternalURL.make(.start)
        } else {
            next.homepage = NavigationInput.normalize(next.homepage, settings: next)
        }
        settings = next
        previewAppearance = nil
        persist()
        Task { await ContentBlocker.shared.prepare() }
        webViews.updateContentBlocking(enabled: settings.adblockEnabled)
    }

    func submitAddressBar() {
        isEditingAddress = false
        navigateActive(to: addressDraft)
    }

    func focusAddressBar() {
        isEditingAddress = true
        addressDraft = activeTab?.url ?? ""
        NotificationCenter.default.post(name: .browsifyFocusAddressBar, object: nil)
    }

    func updatePageInfo(tabID: BrowserTab.ID, url: String?, title: String?, loading: Bool) {
        mutate(tabID) { tab in
            if let url, !url.isEmpty, url != "about:blank" {
                tab.url = url
            }
            if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                tab.title = title
            } else if InternalURL.isInternal(tab.url) {
                tab.title = InternalURL.title(for: tab.url)
            }
            tab.isLoading = loading
        }
        if tabID == activeTabID, !isEditingAddress {
            addressDraft = tabs.first { $0.id == tabID }?.url ?? addressDraft
        }
        discardPreviewIfNeeded()
    }

    func performAgent(_ command: AgentCommand) async -> Result<JSONValue, JSONRPCError> {
        switch command {
        case let .sessionCreate(policy):
            if let policy {
                self.policy = policy
            }
            budget = AgentBudget()
            trace = TraceLog()
            appendTrace(kind: "session.create", detail: "session ready")
            return .success(.object([
                "ok": .bool(true),
                "socket": .string(AppPaths.agentSocket().path),
                "version": .string(BrowsifyVersion.string),
            ]))

        case .sessionClose:
            budget = AgentBudget()
            appendTrace(kind: "session.close", detail: "session closed")
            return encode(["ok": true])

        case .sessionTrace:
            return encode(trace)

        case .policyGet:
            return encode(policy)

        case let .policySet(policy):
            self.policy = policy
            appendTrace(kind: "policy.set", detail: "policy updated")
            return encode(policy)

        case .tabsList:
            return encode(tabSummaries())

        case let .tabCreate(url, activate):
            if let url {
                if case let .deny(reason) = policy.checkNavigation(to: NavigationInput.normalize(url, settings: settings), stepsUsed: budget.stepsUsed, navigationsUsed: budget.navigationsUsed) {
                    return deny(reason, url: url)
                }
            }
            let tab = openTab(url: url, activate: activate, agentOwned: true)
            budget.stepsUsed += 1
            budget.navigationsUsed += 1
            appendTrace(kind: "tab.create", tabId: tab.id.uuidString, url: tab.url, detail: "opened tab")
            return encode(summary(for: tab))

        case let .tabClose(id):
            let tabID = resolveTabID(id)
            guard let tabID else { return .failure(.invalidParams("unknown tab")) }
            closeTab(tabID)
            budget.stepsUsed += 1
            return encode(["ok": true])

        case let .tabActivate(id):
            guard let tabID = UUID(uuidString: id), tabs.contains(where: { $0.id == tabID }) else {
                return .failure(.invalidParams("unknown tab"))
            }
            select(tabID)
            budget.stepsUsed += 1
            return encode(["ok": true])

        case let .pageNavigate(url, tabId):
            let target = NavigationInput.normalize(url, settings: settings)
            if case let .deny(reason) = policy.checkNavigation(to: target, stepsUsed: budget.stepsUsed, navigationsUsed: budget.navigationsUsed) {
                return deny(reason, url: target, tabId: tabId)
            }
            let tabID = resolveTabID(tabId) ?? activeTabID ?? openTab(agentOwned: true).id
            navigate(tabID: tabID, to: target)
            budget.stepsUsed += 1
            budget.navigationsUsed += 1
            let tab = tabs.first { $0.id == tabID }
            appendTrace(kind: "page.navigate", tabId: tabID.uuidString, url: target, detail: "navigate")
            return encode(ActReceipt(ok: true, url: target, title: tab?.title ?? "", action: "navigate"))

        case let .pageReload(tabId):
            if case let .deny(reason) = policy.checkAction(stepsUsed: budget.stepsUsed) {
                return deny(reason, tabId: tabId)
            }
            if let tabID = resolveTabID(tabId) {
                select(tabID)
            }
            reload()
            budget.stepsUsed += 1
            return encode(["ok": true])

        case let .pageBack(tabId):
            if let tabID = resolveTabID(tabId) { select(tabID) }
            goBack()
            budget.stepsUsed += 1
            return encode(["ok": true])

        case let .pageForward(tabId):
            if let tabID = resolveTabID(tabId) { select(tabID) }
            goForward()
            budget.stepsUsed += 1
            return encode(["ok": true])

        case let .pageSnapshot(tabId):
            if case let .deny(reason) = policy.checkAction(stepsUsed: budget.stepsUsed) {
                return deny(reason, tabId: tabId)
            }
            do {
                let snapshot = try await snapshot(tabId: tabId)
                budget.stepsUsed += 1
                appendTrace(kind: "page.snapshot", tabId: resolveTabID(tabId)?.uuidString, url: snapshot.url, detail: "\(snapshot.refs.count) refs")
                return encode(snapshot)
            } catch {
                return .failure(.failed(error.localizedDescription))
            }

        case let .pageAct(action, tabId):
            if case let .deny(reason) = policy.checkAction(stepsUsed: budget.stepsUsed) {
                return deny(reason, tabId: tabId)
            }
            do {
                let receipt = try await act(action, tabId: tabId)
                budget.stepsUsed += 1
                appendTrace(kind: "page.act", tabId: resolveTabID(tabId)?.uuidString, url: receipt.url, detail: action.summary, denied: !receipt.ok)
                lastAgentDetail = action.summary
                return encode(receipt)
            } catch {
                return .failure(.failed(error.localizedDescription))
            }
        }
    }

    func snapshot(tabId: String?) async throws -> PageSnapshot {
        let tabID = resolveTabID(tabId) ?? activeTabID
        guard let tabID, let tab = tabs.first(where: { $0.id == tabID }) else {
            throw JSONRPCError.invalidParams("no active tab")
        }
        if InternalURL.isInternal(tab.url) {
            return PageSnapshot(url: tab.url, title: tab.title, refs: [])
        }
        let webView = webViews.webView(for: tabID)
        let object = try await webView.evaluateJavaScriptAsync(PageScripts.snapshot)
        let data = try JSONSerialization.data(withJSONObject: object)
        return try JSONDecoder.browsify.decode(PageSnapshot.self, from: data)
    }

    func act(_ action: PageAction, tabId: String?) async throws -> ActReceipt {
        let tabID = resolveTabID(tabId) ?? activeTabID
        guard let tabID, let tab = tabs.first(where: { $0.id == tabID }) else {
            throw JSONRPCError.invalidParams("no active tab")
        }
        if InternalURL.isInternal(tab.url) {
            return ActReceipt(ok: false, url: tab.url, title: tab.title, action: action.summary, error: "internal pages do not support DOM actions; use page.navigate")
        }
        let webView = webViews.webView(for: tabID)
        let object = try await webView.evaluateJavaScriptAsync(PageScripts.script(for: action))
        let data = try JSONSerialization.data(withJSONObject: object)
        struct JSResult: Decodable {
            var ok: Bool
            var error: String?
        }
        let result = try JSONDecoder.browsify.decode(JSResult.self, from: data)
        let current = tabs.first { $0.id == tabID }
        return ActReceipt(
            ok: result.ok,
            url: current?.url ?? tab.url,
            title: current?.title ?? tab.title,
            action: action.summary,
            error: result.error
        )
    }

    private func load(tabID: BrowserTab.ID, url: String, pushHistory: Bool) {
        mutate(tabID) { tab in
            tab.url = url
            tab.title = InternalURL.title(for: url)
            tab.isLoading = !InternalURL.isInternal(url)
            if pushHistory, tab.history.indices.contains(tab.historyIndex), tab.history[tab.historyIndex] != url {
                tab.history = Array(tab.history.prefix(tab.historyIndex + 1))
                tab.history.append(url)
                tab.historyIndex = tab.history.count - 1
            } else if tab.history.isEmpty {
                tab.history = [url]
                tab.historyIndex = 0
            }
        }
        if !isEditingAddress, tabID == activeTabID {
            addressDraft = url
        }
        if InternalURL.isInternal(url) {
            webViews.webView(for: tabID).stopLoading()
            mutate(tabID) { $0.isLoading = false }
            if InternalURL.parse(url) != .settings {
                previewAppearance = nil
            }
            return
        }
        guard let resolved = URL(string: url) else { return }
        let webView = webViews.webView(for: tabID)
        webViews.attach(tabID: tabID, controller: self)
        webView.load(URLRequest(url: resolved))
    }

    private func mutate(_ id: BrowserTab.ID, _ body: (inout BrowserTab) -> Void) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        body(&tabs[index])
    }

    private func resolveTabID(_ raw: String?) -> BrowserTab.ID? {
        guard let raw else { return activeTabID }
        return UUID(uuidString: raw)
    }

    private func tabSummaries() -> [TabSummary] {
        tabs.map(summary(for:))
    }

    private func summary(for tab: BrowserTab) -> TabSummary {
        TabSummary(
            id: tab.id.uuidString,
            title: tab.title,
            url: tab.url,
            isInternal: InternalURL.isInternal(tab.url),
            isLoading: tab.isLoading,
            isAgentOwned: tab.isAgentOwned
        )
    }

    private func encode<T: Encodable>(_ value: T) -> Result<JSONValue, JSONRPCError> {
        do {
            return .success(try JSONValue.encode(value))
        } catch {
            return .failure(.failed(error.localizedDescription))
        }
    }

    private func deny(_ reason: String, url: String? = nil, tabId: String? = nil) -> Result<JSONValue, JSONRPCError> {
        appendTrace(kind: "policy.deny", tabId: tabId, url: url, detail: reason, denied: true)
        lastAgentDetail = "denied: \(reason)"
        return .failure(.denied(reason))
    }

    private func appendTrace(kind: String, tabId: String? = nil, url: String? = nil, detail: String, denied: Bool = false) {
        trace.append(TraceEvent(kind: kind, tabId: tabId, url: url, detail: detail, denied: denied))
        lastAgentDetail = detail
    }

    private func discardPreviewIfNeeded() {
        let settingsOpen = tabs.contains { InternalURL.parse($0.url) == .settings }
        if previewAppearance != nil, !settingsOpen {
            previewAppearance = nil
        }
    }

    private func startAgentServer() {
        do {
            try AppPaths.ensureApplicationSupport()
            try agentServer.start(path: AppPaths.agentSocket().path) { [weak self] line in
                guard let self else { return Self.errorLine(id: nil, "browser is shutting down") }
                return await self.handleAgentLine(line)
            } onClientsChanged: { [weak self] count in
                self?.agentClientCount = count
            }
        } catch {
            lastAgentDetail = "agent socket failed: \(error.localizedDescription)"
        }
    }

    private func handleAgentLine(_ line: String) async -> String {
        do {
            let request = try AgentRouter.decode(line)
            switch AgentRouter.command(from: request) {
            case let .success(command):
                switch await performAgent(command) {
                case let .success(value):
                    return try AgentRouter.encode(JSONRPCResponse(id: request.id, result: value))
                case let .failure(error):
                    return try AgentRouter.encode(AgentRouter.failure(id: request.id, error))
                }
            case let .failure(error):
                return try AgentRouter.encode(AgentRouter.failure(id: request.id, error))
            }
        } catch {
            return Self.errorLine(id: nil, error.localizedDescription)
        }
    }

    private static func errorLine(id: JSONRPCID?, _ message: String) -> String {
        (try? AgentRouter.encode(AgentRouter.failure(id: id, .failed(message)))) ?? "{\"jsonrpc\":\"2.0\",\"error\":{\"code\":-32000,\"message\":\"failed\"}}\n"
    }
}

extension Notification.Name {
    static let browsifyFocusAddressBar = Notification.Name("browsifyFocusAddressBar")
}

extension JSONRPCError: LocalizedError {
    public var errorDescription: String? { message }
}
