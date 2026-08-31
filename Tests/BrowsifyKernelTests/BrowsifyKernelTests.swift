import XCTest
@testable import BrowsifyKernel

final class NavigationInputTests: XCTestCase {
    func testEmptyInputUsesHomepage() {
        let settings = BrowserSettings(homepage: "browsify://app/start")
        XCTAssertEqual(NavigationInput.normalize("  ", settings: settings), "browsify://app/start")
    }

    func testInternalURLIsPreserved() {
        let settings = BrowserSettings()
        XCTAssertEqual(
            NavigationInput.normalize("browsify://app/settings", settings: settings),
            "browsify://app/settings"
        )
    }

    func testBareHostGetsHTTPS() {
        let settings = BrowserSettings()
        XCTAssertEqual(NavigationInput.normalize("example.com", settings: settings), "https://example.com")
    }

    func testQueryUsesSearchEngine() {
        var settings = BrowserSettings()
        settings.searchEngine = .duckDuckGo
        XCTAssertEqual(
            NavigationInput.normalize("swift webkit", settings: settings),
            "https://duckduckgo.com/?q=swift+webkit"
        )
    }
}

final class InternalURLTests: XCTestCase {
    func testParseKnownPages() {
        XCTAssertEqual(InternalURL.parse("browsify://app/start"), .start)
        XCTAssertEqual(InternalURL.parse("browsify://app/"), .start)
        XCTAssertEqual(InternalURL.parse("browsify://app/settings"), .settings)
        XCTAssertEqual(InternalURL.parse("https://example.com"), nil)
    }

    func testHostLabelStripsWWW() {
        XCTAssertEqual(InternalURL.hostLabel(for: "https://www.apple.com/mac"), "apple.com")
        XCTAssertEqual(InternalURL.hostLabel(for: "browsify://app/bookmarks"), "Bookmarks")
    }
}

final class SettingsCompatibilityTests: XCTestCase {
    func testLegacyRustJSONLoadsWithDefaults() throws {
        let json = """
        {
            "homepage": "https://example.com",
            "search_engine": "brave",
            "adblock_enabled": false
        }
        """
        let decoded = try JSONDecoder.browsify.decode(BrowserSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.homepage, "https://example.com")
        XCTAssertEqual(decoded.searchEngine, .brave)
        XCTAssertFalse(decoded.adblockEnabled)
        XCTAssertEqual(decoded.appearance, AppearanceSettings())
        XCTAssertEqual(decoded.startPage, StartPageSettings())
    }

    func testRoundTripPreservesCustomization() throws {
        let settings = BrowserSettings(
            homepage: "https://example.com",
            searchEngine: .google,
            adblockEnabled: false,
            appearance: AppearanceSettings(theme: .sunset, chromeDensity: .compact),
            startPage: StartPageSettings(
                showQuickTips: false,
                showHomepageCard: true,
                showSearchEngineCard: false,
                showBookmarks: true,
                bookmarksLayout: .list
            )
        )
        let data = try JSONEncoder.browsify.encode(settings)
        let decoded = try JSONDecoder.browsify.decode(BrowserSettings.self, from: data)
        XCTAssertEqual(decoded, settings)
    }
}

final class AdBlockListTests: XCTestCase {
    func testBlocksKnownAdHost() {
        XCTAssertTrue(AdBlockList.shouldBlock(url: "https://doubleclick.net/track"))
        XCTAssertTrue(AdBlockList.shouldBlock(url: "https://ads.doubleclick.net/foo"))
        XCTAssertFalse(AdBlockList.shouldBlock(url: "https://example.com"))
    }

    func testContentRuleListIsJSONArray() throws {
        let json = try AdBlockList.contentRuleListJSON()
        let parsed = try JSONSerialization.jsonObject(with: Data(json.utf8))
        XCTAssertTrue(parsed is [Any])
    }
}

final class PolicyTests: XCTestCase {
    func testAllowlistDeniesUnknownHost() {
        let policy = AgentPolicy(allowedHosts: ["example.com"], maxSteps: 10, maxNavigations: 10)
        XCTAssertEqual(
            policy.checkNavigation(to: "https://evil.test", stepsUsed: 0, navigationsUsed: 0),
            .deny(reason: "host is not on the allowlist")
        )
        XCTAssertEqual(
            policy.checkNavigation(to: "https://www.example.com/x", stepsUsed: 0, navigationsUsed: 0),
            .allow
        )
    }

    func testFileURLsDeniedByDefault() {
        let decision = AgentPolicy.default.checkNavigation(to: "file:///etc/passwd", stepsUsed: 0, navigationsUsed: 0)
        XCTAssertEqual(decision, .deny(reason: "file URLs are not allowed"))
    }

    func testBudgetExhaustion() {
        let policy = AgentPolicy(maxSteps: 2, maxNavigations: 1)
        XCTAssertEqual(
            policy.checkNavigation(to: "https://example.com", stepsUsed: 0, navigationsUsed: 1),
            .deny(reason: "navigation budget exhausted")
        )
        XCTAssertEqual(policy.checkAction(stepsUsed: 2), .deny(reason: "step budget exhausted"))
    }
}

final class AgentRouterTests: XCTestCase {
    func testParsesNavigateCommand() throws {
        let line = #"{"jsonrpc":"2.0","id":1,"method":"page.navigate","params":{"url":"https://example.com","tabId":"t1"}}"#
        let request = try AgentRouter.decode(line)
        let command = try AgentRouter.command(from: request).get()
        XCTAssertEqual(command, .pageNavigate(url: "https://example.com", tabId: "t1"))
    }

    func testParsesActClick() throws {
        let line = #"{"jsonrpc":"2.0","id":"a","method":"page.act","params":{"type":"click","ref":"e12"}}"#
        let request = try AgentRouter.decode(line)
        let command = try AgentRouter.command(from: request).get()
        XCTAssertEqual(command, .pageAct(action: .click(ref: "e12"), tabId: nil))
    }

    func testUnknownMethod() throws {
        let request = JSONRPCRequest(id: .int(1), method: "nope.thing")
        switch AgentRouter.command(from: request) {
        case .failure(let error):
            XCTAssertEqual(error.code, -32601)
        case .success:
            XCTFail("expected method not found")
        }
    }

    func testEncodesSuccessLine() throws {
        let response = try AgentRouter.success(id: .int(1), ["ok": true])
        let line = try AgentRouter.encode(response)
        XCTAssertTrue(line.hasSuffix("\n"))
        XCTAssertTrue(line.contains("\"jsonrpc\":\"2.0\""))
    }
}

final class PageActionTests: XCTestCase {
    func testTypeActionDefaultsSubmitFalse() throws {
        let json = #"{"type":"type","ref":"e1","text":"hello"}"#
        let action = try JSONDecoder.browsify.decode(PageAction.self, from: Data(json.utf8))
        XCTAssertEqual(action, .type(ref: "e1", text: "hello", submit: false))
    }
}

final class AgentPolicyDecodingTests: XCTestCase {
    func testPartialPolicyJSONUsesDefaults() throws {
        let json = #"{"allowedHosts":["example.com"],"maxSteps":5}"#
        let policy = try JSONDecoder.browsify.decode(AgentPolicy.self, from: Data(json.utf8))
        XCTAssertEqual(policy.allowedHosts, ["example.com"])
        XCTAssertEqual(policy.maxSteps, 5)
        XCTAssertFalse(policy.allowFileURLs)
        XCTAssertEqual(policy.maxNavigations, 40)
    }
}
