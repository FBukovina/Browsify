# Browsify

Browsify is a native macOS browser. SwiftUI owns the chrome. WebKit (`WKWebView`) renders the web. A local agent kernel sits beside the human UI so AI agents can snapshot, act, and follow policy without driving the mouse.

## What it is

- Native tabbed browsing on macOS 13+
- Address bar, bookmarks, settings, and themed start pages in SwiftUI
- WebKit content blocking for a built-in ad host list
- Agent protocol over a Unix socket: observe, act, receipts, allowlists

It is not a new HTML engine. Chromium and WebKit stay the renderers of the open web. Browsify is the Mac shell and the agent runtime around WebKit.

## Local development

Open the Xcode project (or the Swift package for kernel work):

```bash
open macos/Browsify.xcodeproj
```

```bash
swift test
```

Build a release `.app`:

```bash
./scripts/package-macos-app.sh
```

That writes `dist/Browsify.app`.

Minimum system: macOS 13 Ventura.

## Agent protocol

The app listens on:

```text
~/Library/Application Support/Browsify/agent.sock
```

JSON-RPC 2.0, one object per line.

```json
{"jsonrpc":"2.0","id":1,"method":"session.create","params":{"allowedHosts":["example.com"],"maxSteps":40}}
{"jsonrpc":"2.0","id":2,"method":"page.navigate","params":{"url":"https://example.com"}}
{"jsonrpc":"2.0","id":3,"method":"page.snapshot"}
{"jsonrpc":"2.0","id":4,"method":"page.act","params":{"type":"click","ref":"e12"}}
{"jsonrpc":"2.0","id":5,"method":"session.trace"}
```

Useful methods:

| Method | Role |
| --- | --- |
| `session.create` | Reset budget and optional policy |
| `policy.set` | Allowlist / blocklist / step budget |
| `tabs.list` / `tab.create` / `tab.close` / `tab.activate` | Tab control |
| `page.navigate` / `page.reload` / `page.back` / `page.forward` | Navigation |
| `page.snapshot` | Accessibility-ish refs (`e1`, `e2`, …) |
| `page.act` | `click`, `type`, `select`, `hover`, `press` |
| `session.trace` | Audit log of steps and denials |

Default policy denies `file:` URLs and downloads. Ad hosts from the built-in list are blocked. Snapshot refs are role + name, not CSS.

Example:

```bash
printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"page.snapshot"}' \
  | nc -U "$HOME/Library/Application Support/Browsify/agent.sock"
```

Settings and bookmarks stay compatible with the previous Rust shell (`settings.json`, `bookmarks.json` in Application Support).

## GitHub and Homebrew

1. Tag a release, for example `v0.2.0`.
2. GitHub Actions archives a universal `Browsify.app` and uploads `Browsify-macos-universal.zip`.
3. Install from your tap:

```bash
brew tap FBukovina/Browsify https://github.com/FBukovina/Browsify
brew install --cask browsify
```

If the GitHub path is not `filipbukovina/Browsify`, regenerate the cask:

```bash
./scripts/render-homebrew-cask.sh YOUR_GITHUB_USERNAME YOUR_REPO_NAME
```

The bundled app is unsigned and not notarized, so macOS may show a first-launch warning until Developer ID signing is added.

## Layout

- `macos/Browsify` — native SwiftUI app
- `Sources/BrowsifyKernel` — settings, policy, JSON-RPC, snapshots (no AppKit)
- `legacy/wry-shell` — previous Rust + wry prototype
