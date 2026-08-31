import SwiftUI
import BrowsifyKernel

struct StartPageView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        let start = browser.settings.startPage
        PageShell(
            eyebrow: "Start Page",
            title: "Browse with a clear next move.",
            intro: "Browsify is a native macOS browser with a first-class seat for AI agents: snapshot, act, and policy without giving up the human chrome.",
            metrics: [
                ("Homepage", InternalURL.hostLabel(for: browser.settings.homepage), "Where new tabs and Home land."),
                ("Search engine", browser.settings.searchEngine.label, "Used when the address bar gets a query."),
                ("Saved pages", "\(browser.bookmarks.count)", browser.bookmarks.isEmpty ? "Star a page to pin it here." : "Bookmarks stay on this machine."),
            ]
        ) {
            HStack(spacing: 10) {
                Button("Open settings") { browser.openInternal(.settings) }
                    .buttonStyle(BrowsifyButtonStyle())
                Button("Open bookmarks") { browser.openInternal(.bookmarks) }
                    .buttonStyle(BrowsifyButtonStyle(kind: .secondary))
                Button("Open homepage") { browser.navigateActive(to: browser.settings.homepage) }
                    .buttonStyle(BrowsifyButtonStyle(kind: .ghost))
            }

            if start.showQuickTips || start.showHomepageCard || start.showSearchEngineCard {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    if start.showQuickTips {
                        InsightCard(
                            eyebrow: "Keyboard",
                            title: "Quick flow",
                            bodyText: "Cmd+L jumps to the address bar, Cmd+T opens a tab, Cmd+[ and Cmd+] move through history.",
                            actionTitle: "Open settings",
                            action: { browser.openInternal(.settings) }
                        )
                    }
                    if start.showHomepageCard {
                        InsightCard(
                            eyebrow: "Destination",
                            title: "Homepage",
                            bodyText: browser.settings.homepage,
                            actionTitle: "Open homepage",
                            action: { browser.navigateActive(to: browser.settings.homepage) }
                        )
                    }
                    if start.showSearchEngineCard {
                        InsightCard(
                            eyebrow: "Search",
                            title: browser.settings.searchEngine.label,
                            bodyText: "Typed queries in the address bar resolve through this engine.",
                            actionTitle: "Browse bookmarks",
                            action: { browser.openInternal(.bookmarks) }
                        )
                    }
                }
            }

            panel(title: "Agent runtime") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    InsightCard(
                        eyebrow: "Protocol",
                        title: "JSON-RPC on a local socket",
                        bodyText: "Agents talk to Browsify over \(AppPaths.agentSocket().path) with page.snapshot, page.act, and policy grants."
                    )
                    InsightCard(
                        eyebrow: "Supervision",
                        title: "The human keeps the window",
                        bodyText: "Agent tabs show up in the same strip. You can take over, close, or watch every step in the trace."
                    )
                }
            }

            if start.showBookmarks {
                panel(title: "Saved pages") {
                    if browser.bookmarks.isEmpty {
                        Text("No bookmarks yet. Save a page from the chrome and it will land here.")
                            .foregroundStyle(palette.muted)
                    } else {
                        LazyVGrid(
                            columns: start.bookmarksLayout == .list ? [GridItem(.flexible())] : [GridItem(.flexible()), GridItem(.flexible())],
                            spacing: 12
                        ) {
                            ForEach(browser.bookmarks.sorted { $0.createdAt > $1.createdAt }) { bookmark in
                                BookmarkCard(bookmark: bookmark, showsRemove: false)
                            }
                        }
                    }
                }
            }

            panel(title: "Built-in pages") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    InsightCard(eyebrow: "About", title: "About Browsify", bodyText: "Why the browser stays native, small, and agent-aware.", actionTitle: "Open about") {
                        browser.openInternal(.about)
                    }
                    InsightCard(eyebrow: "Privacy", title: "Privacy", bodyText: "Local settings, no account layer, honest limits of the open web.", actionTitle: "Open privacy") {
                        browser.openInternal(.privacy)
                    }
                    InsightCard(eyebrow: "Creator", title: "Creator", bodyText: "\(BrowsifyVersion.creatorName)'s point of view for a browser that still feels designed.", actionTitle: "Open creator") {
                        browser.openInternal(.creator)
                    }
                }
            }
        }
    }

    private func panel<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 20, weight: .semibold, design: .serif))
            content()
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.panel.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct BookmarkCard: View {
    var bookmark: Bookmark
    var showsRemove: Bool
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(bookmark.title)
                .font(.system(size: 15, weight: .semibold))
            Text(bookmark.url)
                .font(.system(size: 12))
                .foregroundStyle(palette.muted)
                .lineLimit(2)
            HStack {
                Text(InternalURL.hostLabel(for: bookmark.url))
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.surface)
                    .clipShape(Capsule())
                Spacer()
                Button("Open") { browser.navigateActive(to: bookmark.url) }
                    .buttonStyle(BrowsifyButtonStyle(kind: .secondary))
                if showsRemove {
                    Button("Remove") { browser.removeBookmark(id: bookmark.id) }
                        .buttonStyle(BrowsifyButtonStyle(kind: .ghost))
                }
            }
        }
        .padding(16)
        .background(palette.bgSecondary)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
