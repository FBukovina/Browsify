import SwiftUI
import BrowsifyKernel

struct SettingsPageView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette
    @State private var draft: BrowserSettings = BrowserSettings()

    var body: some View {
        PageShell(
            eyebrow: "Customize Browsify",
            title: "Shape the native shell.",
            intro: "Preview theme and density live. Agent policy stays default-deny for downloads and file URLs.",
            metrics: [
                ("Theme", draft.appearance.theme.label, "Applies to chrome and built-in pages."),
                ("Density", draft.appearance.chromeDensity.label, "Compact trims padding. Cozy keeps room."),
                ("Ad blocking", draft.adblockEnabled ? "On" : "Off", "Host list compiled into WebKit content rules."),
            ]
        ) {
            HStack(spacing: 10) {
                Button("Save changes") {
                    browser.applySettings(draft)
                }
                .buttonStyle(BrowsifyButtonStyle())
                Button("Reset customization") {
                    draft.appearance = AppearanceSettings()
                    draft.startPage = StartPageSettings()
                    browser.previewAppearance = draft.appearance
                }
                .buttonStyle(BrowsifyButtonStyle(kind: .secondary))
            }

            panel("Browser preferences") {
                VStack(alignment: .leading, spacing: 14) {
                    labeled("Homepage") {
                        TextField("browsify://app/start or https://example.com", text: $draft.homepage)
                            .textFieldStyle(.roundedBorder)
                    }
                    labeled("Search engine") {
                        Picker("Search engine", selection: $draft.searchEngine) {
                            ForEach(SearchEngine.allCases, id: \.self) { engine in
                                Text(engine.label).tag(engine)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                    Toggle(isOn: $draft.adblockEnabled) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Ad blocking").font(.system(size: 14, weight: .semibold))
                            Text("Block the built-in ad host list with WebKit content rules.")
                                .font(.system(size: 12))
                                .foregroundStyle(palette.muted)
                        }
                    }
                    .toggleStyle(.switch)
                }
            }

            panel("Appearance") {
                HStack(spacing: 10) {
                    ForEach(ThemePreset.allCases, id: \.self) { theme in
                        Button {
                            draft.appearance.theme = theme
                        } label: {
                            VStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(BrowsifyPalette.palette(for: theme).accent)
                                    .frame(height: 36)
                                Text(theme.label)
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity)
                            .background(draft.appearance.theme == theme ? palette.surfaceActive : palette.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Picker("Chrome density", selection: $draft.appearance.chromeDensity) {
                    ForEach(ChromeDensity.allCases, id: \.self) { density in
                        Text(density.label).tag(density)
                    }
                }
                .pickerStyle(.segmented)
            }

            panel("Start page") {
                Toggle("Show quick tips", isOn: $draft.startPage.showQuickTips)
                Toggle("Show homepage card", isOn: $draft.startPage.showHomepageCard)
                Toggle("Show search engine card", isOn: $draft.startPage.showSearchEngineCard)
                Toggle("Show bookmarks", isOn: $draft.startPage.showBookmarks)
                Picker("Bookmarks layout", selection: $draft.startPage.bookmarksLayout) {
                    Text("Grid").tag(BookmarksLayout.grid)
                    Text("List").tag(BookmarksLayout.list)
                }
                .pickerStyle(.segmented)
            }

            panel("Agent socket") {
                Text(AppPaths.agentSocket().path)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                Text("JSON-RPC, one object per line. Methods: session.create, page.navigate, page.snapshot, page.act, tabs.list, policy.set.")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.muted)
            }
        }
        .onAppear {
            draft = browser.settings
            browser.previewAppearance = draft.appearance
        }
        .onChange(of: draft.appearance) { appearance in
            browser.previewAppearance = appearance
        }
    }

    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.muted)
            content()
        }
    }

    private func panel<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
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
