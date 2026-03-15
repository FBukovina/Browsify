cask "browsify" do
  version :latest
  sha256 :no_check

  url "https://github.com/filipbukovina/Browsify/releases/latest/download/Browsify-macos-universal.zip"
  name "Browsify"
  desc "Lightweight macOS browser shell built with Rust and WebKit"
  homepage "https://github.com/filipbukovina/Browsify"

  livecheck do
    url :homepage
    strategy :github_latest
  end

  depends_on macos: ">= :monterey"

  app "Browsify.app"

  zap trash: [
    "~/Library/Application Support/Browsify",
    "~/Library/Preferences/com.filipbukovina.browsify.plist",
    "~/Library/Saved Application State/com.filipbukovina.browsify.savedState",
  ]
end
