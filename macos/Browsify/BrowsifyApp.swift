import SwiftUI
import BrowsifyKernel

@main
struct BrowsifyApp: App {
    @StateObject private var browser = BrowserController()

    var body: some Scene {
        WindowGroup {
            BrowserRootView()
                .environmentObject(browser)
                .environment(\.browsifyPalette, browser.effectivePalette)
        }
        .defaultSize(width: 1400, height: 920)
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unifiedCompact(showsTitle: false))
        .commands {
            BrowserCommands(browser: browser)
        }
    }
}
