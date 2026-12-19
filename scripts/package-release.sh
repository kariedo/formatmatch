#!/bin/bash
# Packs dist/FormatMatch.app into a zip, with a SHA-256 file and release notes.
# Usage: scripts/package-release.sh [TAG]     (run scripts/build-app.sh first)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

fail() { echo "error: $*" >&2; exit 1; }

APP="dist/FormatMatch.app"
[ -d "$APP" ] || fail "$APP is missing, run scripts/build-app.sh first"
VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
SOURCE_VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
TAG="${1:-v$VERSION}"
[ "$VERSION" = "$SOURCE_VERSION" ] || fail "the app is $VERSION but Info.plist says $SOURCE_VERSION"
[ "$TAG" = "v$VERSION" ] || fail "the tag is $TAG but the app is $VERSION"
CHANGES="$(awk -v heading="## $VERSION" '
    index($0, "## ") == 1 { found = ($0 == heading || index($0, heading " ") == 1); next }
    found' CHANGELOG.md)"
[ -n "${CHANGES//[[:space:]]/}" ] || fail "CHANGELOG.md has no entry for $VERSION"

ZIP="FormatMatch-$VERSION.zip"
rm -f "dist/$ZIP" "dist/$ZIP.sha256" dist/release-notes.md
ditto -c -k --norsrc --noextattr --noqtn --noacl --keepParent "$APP" "dist/$ZIP"
(cd dist && shasum -a 256 "$ZIP" >"$ZIP.sha256")

REPO_URL="https://github.com/${GITHUB_REPOSITORY:-kariedo/formatmatch}"
COMMIT="$(git rev-parse --verify --quiet HEAD || echo unknown)"
XCODE="$(xcodebuild -version 2>/dev/null | paste -sd ' ' - || true)"
{
    echo "$CHANGES"
    echo ""
    echo "## Check this download"
    echo ""
    echo "The README explains how to [verify the download]($REPO_URL/blob/$TAG/README.md#verify-the-download)."
    echo ""
    echo "| Build detail | Value |"
    echo "|---|---|"
    echo "| Commit | $COMMIT |"
    echo "| SHA-256 of the zip | \`$(cut -d ' ' -f 1 "dist/$ZIP.sha256")\` |"
    echo "| CDHash of the app | \`$(codesign -d --verbose=4 "$APP" 2>&1 | sed -n 's/^CDHash=//p')\` |"
    echo "| Xcode | ${XCODE:-Command Line Tools only} |"
    echo "| Swift | $(swift --version 2>/dev/null | sed -n 's/.*Apple Swift version \([^ ]*\).*/\1/p' | head -1) |"
    echo "| macOS SDK | $(xcrun --sdk macosx --show-sdk-version) ($(xcrun --sdk macosx --show-sdk-build-version)) |"
    echo "| macOS | $(sw_vers -productVersion) ($(sw_vers -buildVersion)) |"
    if [ -n "${ImageVersion:-}" ]; then echo "| Runner image | ${ImageOS:-} $ImageVersion |"; fi
    if [ -n "${GITHUB_RUN_ID:-}" ]; then echo "| Build log | $REPO_URL/actions/runs/$GITHUB_RUN_ID |"; fi
} >dist/release-notes.md
echo "Packed dist/$ZIP"
cat "dist/$ZIP.sha256"
