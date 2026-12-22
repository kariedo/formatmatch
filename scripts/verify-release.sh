#!/bin/bash
# Checks that a published release was built from this source code.
# Usage: scripts/verify-release.sh TAG [--no-rebuild] [--zip FILE]
#   --no-rebuild  check the attestations only
#   --zip FILE    check this zip and skip the download and the release record
# Needs the GitHub CLI (gh). The rebuild also needs the Xcode version of the release.
# Exit codes: 0 verified, 1 failed, 2 same code without the release signature, 3 wrong Xcode.
set -euo pipefail

REPO="kariedo/formatmatch"
SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
TAG=""
ZIP=""
REBUILD=1
usage() { sed -n '3,5p' "$0" | cut -c 3-; exit 64; }
while [ $# -gt 0 ]; do
    case "$1" in
        --no-rebuild) REBUILD=0 ;;
        --zip) [ $# -ge 2 ] || usage; ZIP="$2"; shift ;;
        v[0-9]*) TAG="$1" ;;
        *) usage ;;
    esac
    shift
done
[[ "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || usage
command -v gh >/dev/null || { echo "error: install the GitHub CLI first (https://cli.github.com)"; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

if [ -z "$ZIP" ]; then
    ZIP="$WORK/FormatMatch-${TAG#v}.zip"
    echo "1. Release record: the tag and the files are the ones GitHub locked"
    gh release download "$TAG" --repo "$REPO" --pattern "$(basename "$ZIP")" --dir "$WORK"
    gh release verify "$TAG" --repo "$REPO"
    gh release verify-asset "$TAG" "$ZIP" --repo "$REPO"
fi

echo "2. Build attestation: release.yml in $REPO produced this zip at $TAG"
gh attestation verify "$ZIP" --repo "$REPO" \
    --source-ref "refs/tags/$TAG" \
    --signer-workflow "$REPO/.github/workflows/release.yml" \
    --deny-self-hosted-runners
if [ "$REBUILD" -eq 0 ]; then
    echo "Attestations verified. The rebuild was skipped."
    exit 0
fi

echo "3. Rebuild: the source at $TAG gives the same app"
git clone --quiet --depth 1 --branch "$TAG" "https://github.com/$REPO.git" "$WORK/source" 2>/dev/null
echo "Commit: $(git -C "$WORK/source" rev-parse HEAD)"
WANTED="$(cat "$WORK/source/.xcode-version")"
FOUND="$(xcodebuild -version 2>/dev/null | sed -n 's/^Xcode //p' || true)"
if [ "$FOUND" != "$WANTED" ]; then
    echo "The release was built with Xcode $WANTED. This Mac uses: ${FOUND:-no Xcode}."
    echo "Install Xcode $WANTED, select it with DEVELOPER_DIR, and run this script again."
    exit 3
fi
"$WORK/source/scripts/build-app.sh"
mkdir "$WORK/release"
ditto -x -k "$ZIP" "$WORK/release"
RESULT=0
"$SCRIPTS/compare-apps.sh" \
    "$WORK/release/FormatMatch.app" "$WORK/source/dist/FormatMatch.app" || RESULT=$?
if [ "$RESULT" -eq 2 ]; then
    echo "4. Signature: the only difference is the release signature"
    "$SCRIPTS/check-signature.sh" "$WORK/release/FormatMatch.app" || exit 2
    RESULT=0
fi
[ "$RESULT" -eq 0 ] && echo "Verified: $TAG was built from this source."
exit "$RESULT"
