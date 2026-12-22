#!/bin/bash
# Signs and notarizes the app that CI built for a tag, and uploads it to the draft
# release. It never builds the app: CI publishes only the code that CI built.
# Usage: scripts/sign-release.sh TAG NOTARY_PROFILE
# Needs gh with write access, the Developer ID certificate in the keychain, and a
# profile from: xcrun notarytool store-credentials NOTARY_PROFILE
set -euo pipefail

REPO="kariedo/formatmatch"
if [ $# -ne 2 ] || [[ ! "$1" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    sed -n '4,6p' "$0" | cut -c 3-
    exit 64
fi
TAG="$1"
PROFILE="$2"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$ROOT"
LOG_DIR="tmp/sign-logs"
mkdir -p "$LOG_DIR"
find "$LOG_DIR" -name 'sign-release-*.log' -type f -mtime +30 -delete
LOG="${LOG_DIR}/sign-release-${TAG}-$(date '+%Y%m%d-%H%M%S').log"
WORK="$(mktemp -d)"
finish() {
    local code=$?
    rm -rf "$WORK"
    echo ""
    if [ "$code" -eq 0 ]; then echo "Completed."; else echo "FAILED (exit $code)."; fi
    echo "Full log: $LOG"
}
trap finish EXIT
exec > >(tee -a "$LOG") 2>&1
echo "Full log: $LOG"

fail() { echo "error: $*"; exit 1; }
pack() { ditto -c -k --norsrc --noextattr --noqtn --noacl --keepParent "$1" "$2"; }

[ "$(gh release view "$TAG" --repo "$REPO" --json isDraft --jq .isDraft)" = true ] ||
    fail "$TAG has no draft release, or it is already published"

echo "1. Download the CI build"
RUN="$(gh run list --repo "$REPO" --workflow release.yml --branch "$TAG" --event push \
    --limit 1 --json databaseId --jq '.[0].databaseId // empty')"
[ -n "$RUN" ] || fail "no release run for $TAG"
gh run download "$RUN" --repo "$REPO" --name release --dir "$WORK/ci"
ditto -x -k "$WORK/ci/FormatMatch-${TAG#v}-unsigned.zip" "$WORK/ci"
mkdir "$WORK/signed"
APP="$WORK/signed/FormatMatch.app"
ditto "$WORK/ci/FormatMatch.app" "$APP"

echo "2. Sign"
codesign --force --sign "Developer ID Application" --timestamp --options runtime \
    --entitlements Resources/FormatMatch.entitlements "$APP"

echo "3. Notarize (Apple needs a few minutes)"
pack "$APP" "$WORK/notarize.zip"
xcrun notarytool submit "$WORK/notarize.zip" --keychain-profile "$PROFILE" \
    --wait --timeout 30m --output-format json >"$WORK/notary.json" ||
    { cat "$WORK/notary.json"; fail "the notarization did not finish"; }
STATUS="$(plutil -extract status raw "$WORK/notary.json")"
[ "$STATUS" = Accepted ] || { cat "$WORK/notary.json"; fail "Apple answered: $STATUS"; }
xcrun stapler staple "$APP"

echo "4. Check"
scripts/check-signature.sh "$APP"
SAME=0
scripts/compare-apps.sh "$WORK/ci/FormatMatch.app" "$APP" || SAME=$?
[ "$SAME" -eq 2 ] || fail "the signed app is not the CI build"

echo "5. Upload"
ZIP="$WORK/FormatMatch-${TAG#v}.zip"
pack "$APP" "$ZIP"
gh release upload "$TAG" "$ZIP" --repo "$REPO" --clobber
echo "Uploaded. Do not publish the draft by hand: approve run $RUN, and CI publishes it."
