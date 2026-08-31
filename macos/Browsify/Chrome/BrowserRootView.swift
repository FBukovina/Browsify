import SwiftUI
import AppKit
import BrowsifyKernel

struct BrowserRootView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            ChromeHeaderView()
            Divider().overlay(palette.border)
            TabContentHost()
        }
        .background(palette.bg.ignoresSafeArea())
        .environment(\.browsifyPalette, browser.effectivePalette)
        .environment(\.browsifyMetrics, BrowsifyMetrics.metrics(for: browser.effectiveAppearance.chromeDensity))
        .preferredColorScheme(browser.effectivePalette.isDark ? .dark : .light)
        .background(WindowConfigurator())
        .onAppear { browser.persist() }
        .onDisappear { browser.persist() }
    }
}

struct TabContentHost: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        ZStack {
            palette.bg
            if let tab = browser.activeTab {
                if let page = InternalURL.parse(tab.url) {
                    internalView(page)
                } else {
                    PageWebView(tabID: tab.id)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func internalView(_ page: InternalPage) -> some View {
        switch page {
        case .start:
            StartPageView()
        case .settings:
            SettingsPageView()
        case .bookmarks:
            BookmarksPageView()
        case .about, .privacy, .creator:
            InfoPageView(page: page)
        }
    }
}

struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configure(view)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        configure(nsView)
    }

    private func configure(_ view: NSView) {
        guard let window = view.window else { return }
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = false
        window.minSize = NSSize(width: 960, height: 700)
        window.tabbingMode = .disallowed
        if let button = window.standardWindowButton(.closeButton) {
            button.superview?.isHidden = false
        }
    }
}
