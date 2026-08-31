import SwiftUI
import WebKit

struct PageWebView: NSViewRepresentable {
    var tabID: BrowserTab.ID
    @EnvironmentObject private var browser: BrowserController

    func makeNSView(context: Context) -> WKWebView {
        let webView = browser.webViews.webView(for: tabID)
        webView.removeFromSuperview()
        browser.webViews.attach(tabID: tabID, controller: browser)
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        browser.webViews.attach(tabID: tabID, controller: browser)
    }
}
