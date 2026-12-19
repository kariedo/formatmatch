#!/bin/bash
# Builds dist/FormatMatch.app for Apple silicon, with the same bytes for the same
# source and the same Xcode. The signature is ad-hoc: no certificate, no timestamp.
# Usage: scripts/build-app.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$ROOT"
LOG_DIR="tmp/build-logs"
mkdir -p "$LOG_DIR"
find "$LOG_DIR" -name 'build-app-*.log' -type f -mtime +30 -delete
LOG="${LOG_DIR}/build-app-$(date '+%Y%m%d-%H%M%S').log"
finish() {
    local code=$?
    echo ""
    if [ "$code" -eq 0 ]; then echo "Completed."; else echo "FAILED (exit $code)."; fi
    echo "Full log: $LOG"
}
trap finish EXIT
exec > >(tee -a "$LOG") 2>&1
echo "Full log: $LOG"

fail() { echo "error: $*"; exit 1; }

# No local paths in the binary: they differ between machines and are private.
# -S leaves out the debug map. It lists the path of every object file, and the linker
# would also use those paths to compute the UUID of the binary.
BUILD=(
    swift build --configuration release --arch arm64 --product FormatMatch
    -Xswiftc -file-prefix-map -Xswiftc "${ROOT}=."
    -Xswiftc -no-stdlib-rpath
    -Xlinker -S
)
"${BUILD[@]}"
BUILT="$("${BUILD[@]}" --show-bin-path)/FormatMatch"

# Work in a staging folder, so a failed run leaves the last good app in dist.
STAGING="$(mktemp -d "${ROOT}/.build/app.XXXXXX")"
APP="${STAGING}/FormatMatch.app"
BINARY="${APP}/Contents/MacOS/FormatMatch"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "$BUILT" "$BINARY"
cp Resources/Info.plist "${APP}/Contents/Info.plist"
cp Resources/AppIcon.icns "${APP}/Contents/Resources/AppIcon.icns"

strip -S -x "$BINARY"
# The app needs only the Swift libraries that are part of macOS.
rpaths() { otool -l "$BINARY" | awk '/cmd LC_RPATH/ {found = 1} found && $1 == "path" {print $2; found = 0}'; }
while read -r path; do
    case "$path" in
        /usr/lib/swift | @loader_path) ;;
        *) install_name_tool -delete_rpath "$path" "$BINARY" ;;
    esac
done < <(rpaths)

codesign --force --sign - --timestamp=none --options runtime \
    --entitlements Resources/FormatMatch.entitlements "$APP"

echo "Checks:"
codesign --verify --strict "$APP" || fail "the signature is not valid"
[ "$(lipo -archs "$BINARY")" = "arm64" ] || fail "the binary is not arm64 only"
if grep -rqa '/Users/' "$APP"; then fail "the app contains a local path"; fi
if rpaths | grep -qvxE '/usr/lib/swift|@loader_path'; then fail "unexpected library search path"; fi
if otool -L "$BINARY" | tail -n +2 | grep -qvE '^[[:space:]]+(/System/Library|/usr/lib)/'; then
    fail "the app links a library that is not part of macOS"
fi
ENTITLEMENTS="$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -convert json -o - -)"
[ "$ENTITLEMENTS" = '{"com.apple.security.app-sandbox":true}' ] ||
    fail "expected only the sandbox entitlement, got: $ENTITLEMENTS"
echo "  signature valid, arm64 only, sandbox only, system libraries only, no local paths"

# File times come from the commit, not from the time of the build.
if EPOCH="${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct 2>/dev/null)}" && [ -n "$EPOCH" ]; then
    find "$APP" -exec touch -h -t "$(TZ=UTC date -r "$EPOCH" '+%Y%m%d%H%M.%S')" {} +
fi

mkdir -p dist
rm -rf dist/FormatMatch.app
mv "$APP" dist/FormatMatch.app
rmdir "$STAGING"
echo "Built dist/FormatMatch.app"
codesign -d --verbose=4 dist/FormatMatch.app 2>&1 | grep '^CDHash='
