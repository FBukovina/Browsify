import SwiftUI
import BrowsifyKernel

struct ChromeHeaderView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette
    @Environment(\.browsifyMetrics) private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            titleRow
            toolbar
            TabStripView()
        }
        .padding(.leading, metrics.trafficLightSpace)
        .padding(.trailing, metrics.padding)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background(palette.bgSecondary.opacity(0.98))
    }

    private var titleRow: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Text("Browsify")
                    .font(.system(size: 13, weight: .semibold, design: .serif))
                    .textCase(.uppercase)
                    .tracking(1.2)
                Text(browser.activeTab?.title ?? "Ready")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .frame(height: 30)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.panel)
            .overlay(RoundedRectangle(cornerRadius: 999).stroke(palette.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 999))

            AgentStatusView()
            Text(browser.activeTab?.hostLabel ?? "No page loaded")
                .font(.system(size: 12))
                .foregroundStyle(palette.muted)
                .lineLimit(1)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                chromeButton("chevron.left", enabled: browser.canGoBack) { browser.goBack() }
                chromeButton("chevron.right", enabled: browser.canGoForward) { browser.goForward() }
                chromeButton("arrow.clockwise") { browser.reload() }
                chromeButton("house") { browser.goHome() }
            }

            AddressBarView()

            HStack(spacing: 8) {
                labeledButton(browser.isBookmarked ? "star.fill" : "star", browser.isBookmarked ? "Saved" : "Save") {
                    browser.toggleBookmark()
                }
                labeledButton("bookmark", "Library") { browser.openInternal(.bookmarks) }
                labeledButton("gearshape", "Settings") { browser.openInternal(.settings) }
                labeledButton("plus", "New tab") { _ = browser.openTab() }
            }
        }
    }

    private func chromeButton(_ systemName: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: metrics.toolbarButton, height: metrics.toolbarButton)
                .foregroundStyle(enabled ? palette.text : palette.muted.opacity(0.45))
                .background(palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func labeledButton(_ systemName: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemName)
                Text(title)
            }
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 12)
            .frame(height: metrics.buttonHeight)
            .foregroundStyle(palette.text)
            .background(palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct AgentStatusView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette

    var body: some View {
        let connected = browser.agentClientCount > 0
        HStack(spacing: 6) {
            Circle()
                .fill(connected ? palette.accent : palette.muted.opacity(0.5))
                .frame(width: 7, height: 7)
            Text(connected ? "Agent \(browser.agentClientCount)" : "Agent idle")
                .font(.system(size: 11, weight: .semibold))
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(connected ? palette.surfaceActive : palette.surface)
        .clipShape(Capsule())
        .help(browser.lastAgentDetail ?? AppPaths.agentSocket().path)
    }
}

struct AddressBarView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette
    @Environment(\.browsifyMetrics) private var metrics
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(browser.activeTab?.title ?? "Ready")
                        .font(.system(size: 11, weight: .semibold))
                    Text(tabCountLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                }
                TextField("Search the web or enter an address", text: $browser.addressDraft)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit { browser.submitAddressBar() }
                    .font(.system(size: 14, weight: .medium))
            }
            Text(browser.activeTab?.hostLabel ?? "No page loaded")
                .font(.system(size: 11))
                .foregroundStyle(palette.muted)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .frame(height: metrics.addressHeight)
        .frame(maxWidth: .infinity)
        .background(palette.panelStrong)
        .overlay(RoundedRectangle(cornerRadius: metrics.radiusMD, style: .continuous).stroke(focused ? palette.borderStrong : palette.border, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: metrics.radiusMD, style: .continuous))
        .onChange(of: focused) { isFocused in
            browser.isEditingAddress = isFocused
        }
        .onReceive(NotificationCenter.default.publisher(for: .browsifyFocusAddressBar)) { _ in
            focused = true
        }
    }

    private var tabCountLabel: String {
        let count = browser.tabs.count
        if count == 1 { return "1 tab" }
        return "\(count) tabs"
    }
}

struct TabStripView: View {
    @EnvironmentObject private var browser: BrowserController
    @Environment(\.browsifyPalette) private var palette
    @Environment(\.browsifyMetrics) private var metrics

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Open pages")
                    .font(.system(size: 12, weight: .semibold))
                Text("Switch fast, keep context")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.muted)
            }
            .frame(width: 140, alignment: .leading)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(browser.tabs) { tab in
                        tabChip(tab)
                    }
                }
            }
        }
    }

    private func tabChip(_ tab: BrowserTab) -> some View {
        let active = tab.id == browser.activeTabID
        return Button {
            browser.select(tab.id)
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(tab.title)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        if tab.isLoading {
                            Text("Loading")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(palette.warning)
                        } else if tab.isAgentOwned {
                            Text("Agent")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(palette.accent)
                        } else if tab.isInternal {
                            Text("App")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(palette.muted)
                        }
                    }
                    Text(tab.hostLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.muted)
                        .lineLimit(1)
                }
                Button {
                    browser.closeTab(tab.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(palette.muted)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(minWidth: metrics.tabMinWidth, alignment: .leading)
            .frame(height: metrics.tabHeight)
            .background(active ? palette.surfaceActive : palette.surface)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(active ? palette.borderStrong : palette.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .foregroundStyle(palette.text)
        }
        .buttonStyle(.plain)
    }
}
