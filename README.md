# Browsify

Browsify is a lightweight macOS browser shell built in Rust on top of WebKit via `wry`.

## Features

- WebKit-backed browsing on macOS
- Tabbed browsing
- Address bar and navigation controls
- Settings page
- Bookmarks page
- Start page
- Ad blocking using the `adblock` crate plus injected request blocking for common ad hosts

## Platform Support

Browsify currently targets macOS only. Windows and Linux support are intentionally out of scope for now.

## Local Development

```bash
cargo run
```

```bash
cargo check
```

To create a local `.app` bundle after a release build:

```bash
cargo build --release
./scripts/package-macos-app.sh target/release/Browsify
```

That writes `dist/Browsify.app`.

## GitHub And Homebrew

This repo is set up for a macOS release flow built around GitHub Releases plus a Homebrew Cask in `Casks/browsify.rb`.

1. Create the GitHub repository and add it as `origin`.
2. If your final GitHub path is not `filipbukovina/Browsify`, regenerate the cask file:

   ```bash
   ./scripts/render-homebrew-cask.sh YOUR_GITHUB_USERNAME YOUR_REPO_NAME
   ```

3. Commit and push the repo.
4. Tag a release, for example:

   ```bash
   git tag v0.1.0
   git push origin main --tags
   ```

5. The GitHub Actions workflow builds a universal macOS app bundle and uploads `Browsify-macos-universal.zip` to the GitHub Release.

Once the repo is pushed, users can install from your tap with:

```bash
brew tap YOUR_GITHUB_USERNAME/YOUR_REPO_NAME https://github.com/YOUR_GITHUB_USERNAME/YOUR_REPO_NAME
brew install --cask browsify
```

Because the cask uses the GitHub "latest release" asset URL, you do not need to update a checksum on every release.

## Notes

- Internal pages are served through the custom `browsify://app/...` protocol.
- Settings and bookmarks are stored in your config directory under `Browsify/`.
- Ad blocking currently targets common ad hosts and top-level blocked navigations.
- The bundled app is unsigned and not notarized right now, so macOS may show a first-launch warning until you add Developer ID signing and notarization.
