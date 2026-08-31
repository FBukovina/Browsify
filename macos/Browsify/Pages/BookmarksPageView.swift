import SwiftUI
import BrowsifyKernel

struct BookmarksPageView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        let sorted = browser.bookmarks.sorted { $0.createdAt > $1.createdAt }
        PageShell(
            eyebrow: "Library",
            title: "Bookmarks that stay within reach.",
            intro: "Star a page from the chrome. The collection lives in your Application Support folder, not in an account.",
            metrics: [
                ("Bookmarks", "\(sorted.count)", sorted.isEmpty ? "Nothing saved yet." : "Ready to open."),
                ("Latest save", sorted.first.map { format(timestamp: $0.createdAt) } ?? "None yet", "Newest bookmark by saved date."),
                ("Library state", sorted.isEmpty ? "Empty" : "Active", "Open or remove pages from this view."),
            ]
        ) {
            HStack(spacing: 10) {
                Button("Open start page") { browser.openInternal(.start) }
                    .buttonStyle(BrowsifyButtonStyle())
                Button("Open settings") { browser.openInternal(.settings) }
                    .buttonStyle(BrowsifyButtonStyle(kind: .secondary))
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("Saved pages")
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                if sorted.isEmpty {
                    Text("No bookmarks yet. Save a page with the star in the browser chrome.")
                        .foregroundStyle(palette.muted)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(sorted) { bookmark in
                            BookmarkCard(bookmark: bookmark, showsRemove: true)
                        }
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.panel.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }

    private func format(timestamp: UInt64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}
