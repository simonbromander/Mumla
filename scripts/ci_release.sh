#!/usr/bin/env bash
# Steps for .github/workflows/release.yml. Run only on a temporary GitHub runner.
set -euo pipefail
umask 077

XCODEGEN_VERSION=2.47.0
XCODEGEN_SHA256=6ef12a3ef5327c2c713397f46d9160550f8b1cdc5c925cd884d65c77c9f696cd
SPARKLE_VERSION=2.10.0
SPARKLE_SHA256=c2bf58aa8387266ac179357b1415d6f2635f044da8be41042af32425dae6da0c

[[ "${GITHUB_ACTIONS:-}" == true ]] || { echo "This script runs only in GitHub Actions." >&2; exit 1; }
private="$RUNNER_TEMP/release-private"
keychain="$private/release.keychain-db"

download() { # url sha256 output
  curl --fail --location --silent --show-error --proto '=https' --proto-redir '=https' --output "$3" "$1"
  printf '%s  %s\n' "$2" "$3" | shasum -a 256 --check
}

require() {
  local name
  for name in "$@"; do
    [[ -n "${!name:-}" ]] || { echo "::error::The release environment has no $name secret."; exit 1; }
  done
}

tools() {
  local dir="$RUNNER_TEMP/release-tools"
  mkdir -p "$dir/sparkle"
  download "https://github.com/yonaskolb/XcodeGen/releases/download/$XCODEGEN_VERSION/xcodegen.zip" \
    "$XCODEGEN_SHA256" "$dir/xcodegen.zip"
  unzip -q "$dir/xcodegen.zip" -d "$dir"
  download "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE_VERSION/Sparkle-$SPARKLE_VERSION.tar.xz" \
    "$SPARKLE_SHA256" "$dir/sparkle.tar.xz"
  tar -xf "$dir/sparkle.tar.xz" -C "$dir/sparkle"
  echo "$dir/xcodegen/bin" >> "$GITHUB_PATH"
  echo "SPARKLE_BIN=$dir/sparkle/bin" >> "$GITHUB_ENV"
  xcodebuild -version
  fastlane --version | tail -1
  xcrun metal --version >/dev/null 2>&1 || xcodebuild -downloadComponent MetalToolchain
}

signing() {
  require CERTIFICATES_P12 CERTIFICATES_PASSWORD ASC_KEY_P8
  mkdir -p "$private"
  local password
  password=$(openssl rand -hex 24)
  echo "::add-mask::$password"
  printf '%s' "$CERTIFICATES_P12" | base64 --decode > "$private/certificates.p12"
  security create-keychain -p "$password" "$keychain"
  security set-keychain-settings -lut 21600 "$keychain"
  security unlock-keychain -p "$password" "$keychain"
  security import "$private/certificates.p12" -k "$keychain" -f pkcs12 -P "$CERTIFICATES_PASSWORD" \
    -T /usr/bin/codesign -T /usr/bin/security >/dev/null
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$keychain" >/dev/null
  security list-keychains -d user -s "$keychain" "$HOME/Library/Keychains/login.keychain-db"
  rm -f "$private/certificates.p12"
  printf '%s\n' "$ASC_KEY_P8" > "$private/AuthKey.p8"
  echo "ASC_KEY_PATH=$private/AuthKey.p8" >> "$GITHUB_ENV"
  security find-identity -v -p codesigning "$keychain" | tail -1
}

update_key() {
  require SPARKLE_PRIVATE_KEY
  mkdir -p "$private"
  printf '%s' "$SPARKLE_PRIVATE_KEY" > "$private/update-key"
  echo "SPARKLE_KEY_FILE=$private/update-key" >> "$GITHUB_ENV"
}

publish() { # repository target
  local tag="macos-$VERSION-$BUILD_NUMBER" name="Mumla-$VERSION-$BUILD_NUMBER" title
  require GH_TOKEN
  if gh release view "$tag" --repo "$1" >/dev/null 2>&1; then
    # A rerun must not replace a published download. The feed check compares its bytes.
    echo "$tag already exists in $1; keeping it."
    return
  fi
  title=$(sed -n '1s/^# //p' "docs/releases/macos-direct-$VERSION-$BUILD_NUMBER.md")
  gh release create "$tag" --repo "$1" --target "$2" --prerelease --title "$title" \
    --notes-file "docs/releases/macos-direct-$VERSION-$BUILD_NUMBER.md" \
    ".build/UpdateFeed/$name.zip" ".build/UpdateFeed/$name.zip.sha256"
}

feed() {
  require GH_TOKEN SPARKLE_BIN SPARKLE_KEY_FILE
  local url="https://raw.githubusercontent.com/$RELEASES_REPO/main/appcast.xml" live=.build/LiveFeed
  base64 < .build/UpdateFeed/appcast.xml | tr -d '\n' > "$RUNNER_TEMP/feed.b64"
  # The previous blob SHA makes GitHub reject the write if the feed changed meanwhile.
  jq -n --rawfile content "$RUNNER_TEMP/feed.b64" --arg sha "$(cat .build/PreviousFeed/sha)" \
    --arg message "Publish Mumla for Mac $VERSION ($BUILD_NUMBER)" \
    '{message: $message, content: $content, sha: $sha, branch: "main",
      committer: {name: "github-actions[bot]", email: "41898282+github-actions[bot]@users.noreply.github.com"}}
     | .author = .committer' > "$RUNNER_TEMP/feed.json"
  gh api -X PUT "repos/$RELEASES_REPO/contents/appcast.xml" --input "$RUNNER_TEMP/feed.json" --jq '.commit.sha'
  mkdir -p "$live"
  for _ in $(seq 1 40); do
    curl --fail --silent --show-error --proto '=https' --output "$live/appcast.xml" "$url" || true
    if cmp -s .build/UpdateFeed/appcast.xml "$live/appcast.xml"; then
      ruby fastlane/mac_updates.rb verify-public --feed "$live/appcast.xml" \
        --sparkle-bin "$SPARKLE_BIN" --ed-key-file "$SPARKLE_KEY_FILE"
      echo "## Mac $VERSION ($BUILD_NUMBER) is published and the live feed is verified" >> "$GITHUB_STEP_SUMMARY"
      return
    fi
    sleep 15
  done
  echo "::error::The feed was committed, but the live copy did not match within 10 minutes."
  exit 1
}

cleanup() {
  security delete-keychain "$keychain" 2>/dev/null || true
  rm -rf "$private"
}

case "${1:-}" in
  tools|signing|publish|feed|cleanup) "$@" ;;
  update-key) update_key ;;
  *) echo "Unknown step: ${1:-}" >&2; exit 1 ;;
esac
