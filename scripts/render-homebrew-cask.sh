#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_PATH="${OUTPUT_PATH:-$ROOT_DIR/Casks/browsify.rb}"

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 <github-owner> <github-repo>" >&2
  exit 1
fi

OWNER="$1"
REPO="$2"
HOMEPAGE_URL="https://github.com/${OWNER}/${REPO}"
DOWNLOAD_URL="${HOMEPAGE_URL}/releases/latest/download/Browsify-macos-universal.zip"

mkdir -p "$(dirname "$OUTPUT_PATH")"

cat > "$OUTPUT_PATH" <<EOF
cask "browsify" do
  version :latest
  sha256 :no_check

  url "${DOWNLOAD_URL}"
  name "Browsify"
  desc "Native macOS browser with a WebKit renderer and a local agent kernel"
  homepage "${HOMEPAGE_URL}"

  livecheck do
    url :homepage
    strategy :github_latest
  end

  depends_on macos: ">= :ventura"

  app "Browsify.app"

  zap trash: [
    "~/Library/Application Support/Browsify",
    "~/Library/Preferences/com.filipbukovina.browsify.plist",
    "~/Library/Saved Application State/com.filipbukovina.browsify.savedState",
  ]
end
EOF

echo "Wrote $OUTPUT_PATH"
