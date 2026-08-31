import SwiftUI
import BrowsifyKernel

struct BrowserCommands: Commands {
    var browser: BrowserController

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Tab") { _ = browser.openTab() }
                .keyboardShortcut("t", modifiers: .command)
            Button("Open Location…") { browser.focusAddressBar() }
                .keyboardShortcut("l", modifiers: .command)
        }

        CommandMenu("View") {
            Button("Reload") { browser.reload() }
                .keyboardShortcut("r", modifiers: .command)
            Button("Home") { browser.goHome() }
            Divider()
            Button(browser.isBookmarked ? "Remove Current Page" : "Add Current Page") {
                browser.toggleBookmark()
            }
            .keyboardShortcut("d", modifiers: .command)
            Divider()
            Button("Settings") { browser.openInternal(.settings) }
                .keyboardShortcut(",", modifiers: .command)
            Button("Bookmarks") { browser.openInternal(.bookmarks) }
        }

        CommandMenu("History") {
            Button("Back") { browser.goBack() }
                .keyboardShortcut("[", modifiers: .command)
            Button("Forward") { browser.goForward() }
                .keyboardShortcut("]", modifiers: .command)
        }

        CommandMenu("Tabs") {
            Button("Close Tab") { browser.closeActiveTab() }
                .keyboardShortcut("w", modifiers: .command)
            Button("Show Previous Tab") { browser.selectOffset(-1) }
                .keyboardShortcut("[", modifiers: [.command, .shift])
            Button("Show Next Tab") { browser.selectOffset(1) }
                .keyboardShortcut("]", modifiers: [.command, .shift])
        }

        CommandGroup(replacing: .help) {
            Button("About Browsify") { browser.openInternal(.about) }
            Button("Privacy") { browser.openInternal(.privacy) }
            Button("Creator") { browser.openInternal(.creator) }
        }
    }
}
