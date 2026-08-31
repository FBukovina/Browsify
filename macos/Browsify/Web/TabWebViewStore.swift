import Combine
import WebKit
import BrowsifyKernel

@MainActor
final class TabWebViewStore: ObservableObject {
    private var views: [BrowserTab.ID: WKWebView] = [:]
    private var coordinators: [BrowserTab.ID: WebViewCoordinator] = [:]

    func webView(for id: BrowserTab.ID) -> WKWebView {
        if let existing = views[id] {
            return existing
        }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController.addUserScript(
            WKUserScript(source: PageScripts.bootstrap, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        )
        if let list = ContentBlockerStore.shared.ruleList {
            configuration.userContentController.add(list)
        }
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.allowsBackForwardNavigationGestures = true
        webView.underPageBackgroundColor = .clear
        views[id] = webView
        return webView
    }

    func attach(tabID: BrowserTab.ID, controller: BrowserController) {
        let webView = webView(for: tabID)
        let coordinator = coordinators[tabID] ?? WebViewCoordinator(tabID: tabID)
        coordinator.controller = controller
        webView.navigationDelegate = coordinator
        coordinators[tabID] = coordinator
    }

    func remove(_ id: BrowserTab.ID) {
        views[id]?.navigationDelegate = nil
        views[id]?.stopLoading()
        views.removeValue(forKey: id)
        coordinators.removeValue(forKey: id)
    }

    func updateContentBlocking(enabled: Bool) {
        for webView in views.values {
            webView.configuration.userContentController.removeAllContentRuleLists()
            if enabled, let list = ContentBlockerStore.shared.ruleList {
                webView.configuration.userContentController.add(list)
            }
        }
    }
}

@MainActor
final class WebViewCoordinator: NSObject, WKNavigationDelegate {
    let tabID: BrowserTab.ID
    weak var controller: BrowserController?

    init(tabID: BrowserTab.ID) {
        self.tabID = tabID
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        controller?.updatePageInfo(tabID: tabID, url: webView.url?.absoluteString, title: webView.title, loading: true)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        controller?.updatePageInfo(tabID: tabID, url: webView.url?.absoluteString, title: webView.title, loading: false)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        controller?.updatePageInfo(tabID: tabID, url: webView.url?.absoluteString, title: webView.title, loading: false)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        controller?.updatePageInfo(tabID: tabID, url: webView.url?.absoluteString, title: webView.title, loading: false)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url?.absoluteString else {
            return .allow
        }
        if AdBlockList.shouldBlock(url: url), controller?.settings.adblockEnabled == true {
            return .cancel
        }
        if url.lowercased().hasPrefix("file:"), controller?.policy.allowFileURLs != true {
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        controller?.updatePageInfo(tabID: tabID, url: webView.url?.absoluteString, title: webView.title, loading: true)
    }
}

@MainActor
final class ContentBlockerStore {
    static let shared = ContentBlockerStore()
    private(set) var ruleList: WKContentRuleList?

    func prepare() async {
        guard let json = try? AdBlockList.contentRuleListJSON() else { return }
        guard let store = WKContentRuleListStore.default() else { return }
        ruleList = try? await withCheckedThrowingContinuation { (continuation: CheckedContinuation<WKContentRuleList?, Error>) in
            store.compileContentRuleList(forIdentifier: "browsify-ads", encodedContentRuleList: json) { list, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: list)
                }
            }
        }
    }
}

extension WKWebView {
    func evaluateJavaScriptAsync(_ script: String) async throws -> Any {
        try await withCheckedThrowingContinuation { continuation in
            evaluateJavaScript(script) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: result ?? NSNull())
                }
            }
        }
    }
}
