import SwiftUI
import BrowsifyKernel

struct InfoPageView: View {
    var page: InternalPage
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        let content = Self.content(for: page)
        PageShell(eyebrow: content.eyebrow, title: content.title, intro: content.intro, metrics: content.metrics) {
            HStack(spacing: 10) {
                Button("Open start page") { browser.openInternal(.start) }
                    .buttonStyle(BrowsifyButtonStyle())
                Button("Open settings") { browser.openInternal(.settings) }
                    .buttonStyle(BrowsifyButtonStyle(kind: .secondary))
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                ForEach(content.highlights, id: \.title) { item in
                    InsightCard(eyebrow: item.eyebrow, title: item.title, bodyText: item.body)
                }
            }

            VStack(alignment: .leading, spacing: 16) {
                ForEach(content.details, id: \.heading) { detail in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(detail.heading)
                            .font(.system(size: 18, weight: .semibold))
                        ForEach(detail.paragraphs, id: \.self) { paragraph in
                            Text(paragraph)
                                .foregroundStyle(palette.muted)
                        }
                        ForEach(detail.items, id: \.self) { item in
                            Text("• \(item)")
                                .foregroundStyle(palette.muted)
                        }
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.panel.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                pageLink(.about, "About", "About Browsify")
                pageLink(.privacy, "Privacy", "Privacy")
                pageLink(.creator, "Creator", "Creator")
            }
        }
    }

    private func pageLink(_ target: InternalPage, _ eyebrow: String, _ title: String) -> some View {
        InsightCard(
            eyebrow: eyebrow,
            title: title,
            bodyText: target == page ? "Currently open." : "Open this built-in page.",
            actionTitle: target == page ? nil : "Open",
            action: target == page ? nil : { browser.openInternal(target) }
        )
    }

    private struct PageCopy {
        var eyebrow: String
        var title: String
        var intro: String
        var metrics: [(String, String, String)]
        var highlights: [(eyebrow: String, title: String, body: String)]
        var details: [(heading: String, paragraphs: [String], items: [String])]
    }

    private static func content(for page: InternalPage) -> PageCopy {
        switch page {
        case .about:
            return PageCopy(
                eyebrow: "About Browsify",
                title: "A native browser with an agent kernel",
                intro: "Browsify is a macOS browser written in Swift. WebKit renders the web. SwiftUI owns the chrome. Agents get a structured protocol instead of a pixel puppet.",
                metrics: [
                    ("Shell", "Swift", "Native chrome, menus, and built-in pages."),
                    ("Engine", "WebKit", "WKWebView stays the renderer. No fake Chromium."),
                    ("Agents", "First-class", "Snapshot, act, policy, and a local socket."),
                ],
                highlights: [
                    ("Native chrome", "The UI is AppKit/SwiftUI", "Tabs, the address bar, and internal pages are real Mac views, not an HTML overlay."),
                    ("Agent kernel", "Observe and act with receipts", "page.snapshot returns stable refs. page.act clicks or types them. Policy can deny the rest."),
                    ("Small on purpose", "Keep the useful pieces close", "Navigation, bookmarks, settings, and a supervised agent seat. Not a suite."),
                ],
                details: [
                    (
                        "What is built in",
                        ["Browsify includes tabbed browsing, bookmarks, settings, themed internal pages, ad host blocking, and a JSON-RPC agent socket."],
                        ["Four visual themes and compact/cozy density.", "Internal routes rendered in SwiftUI.", "WebKit content rules for common ad hosts."]
                    ),
                    (
                        "What it is not",
                        ["This is not a new HTML engine and not a Chromium fork. The framework is the agent runtime around WebKit."],
                        []
                    ),
                ]
            )
        case .privacy:
            return PageCopy(
                eyebrow: "Privacy",
                title: "Local first by default",
                intro: "Settings and bookmarks stay on this Mac. There is no Browsify account, sync, or telemetry layer. The agent socket is local-only.",
                metrics: [
                    ("Storage", "Local", "Application Support/Browsify holds settings and bookmarks."),
                    ("Accounts", "None", "No profile sync or sign-in in the shell."),
                    ("Agent", "Local socket", "JSON-RPC over a Unix socket in your app support folder."),
                ],
                highlights: [
                    ("Saved locally", "Preferences stay on device", "Homepage, search engine, theme, density, and bookmarks never leave the machine through Browsify itself."),
                    ("No built-in sign-in", "No platform account layer", "The app does not ship cloud profiles or telemetry dashboards."),
                    ("Sites still matter", "The open web is still the open web", "Pages you visit can still use cookies, scripts, and their own analytics."),
                ],
                details: [
                    (
                        "Stored by the app",
                        [],
                        ["Homepage, search engine, ad blocking, theme, and density.", "Start page layout preferences.", "Bookmark titles, URLs, and timestamps.", "Optional agent trace for the current session, in memory."]
                    ),
                    (
                        "Limits",
                        ["Browsify blocks a built-in ad host list. It is not a full privacy suite or anonymity layer."],
                        []
                    ),
                ]
            )
        case .creator:
            return PageCopy(
                eyebrow: "Creator",
                title: "Built by \(BrowsifyVersion.creatorName)",
                intro: "Browsify is created by \(BrowsifyVersion.creatorName) (\(BrowsifyVersion.creatorHandle)). The Swift rewrite keeps the same taste: a browser shell that feels designed, now with a kernel that agents can actually use.",
                metrics: [
                    ("Author", BrowsifyVersion.creatorName, "One clear point of view."),
                    ("Approach", "Native", "Swift owns the frame. WebKit owns the page."),
                    ("Taste", "Custom", "Personality over generic browser chrome."),
                ],
                highlights: [
                    ("Small by choice", "Stay understandable", "Ship polish instead of vanishing under feature sprawl."),
                    ("Swift native", "Mac first", "The chrome should feel like a Mac app, because it is one."),
                    ("Agents as users", "A seat in the tab strip", "The interesting product is supervised browsing, not a headless puppet."),
                ],
                details: [
                    (
                        "Project direction",
                        ["\(BrowsifyVersion.creatorName) is shaping Browsify around speed, clarity, and a browser that keeps the right controls close — for people and for agents."],
                        ["A lightweight browser should still feel designed.", "Internal pages should look like part of the product.", "Agents should get refs and receipts, not raw mouse coordinates."]
                    ),
                ]
            )
        default:
            return content(for: .about)
        }
    }
}
