#!/bin/bash
# Compares two app bundles file by file.
# Usage: scripts/compare-apps.sh FIRST.app SECOND.app
# Exit codes: 0 identical, 1 different, 2 same code with a different signature.
set -euo pipefail

if [ $# -ne 2 ] || [ ! -d "$1" ] || [ ! -d "$2" ]; then
    echo "usage: $0 FIRST.app SECOND.app"
    exit 64
fi

# One line per entry: type and permissions, SHA-256 for files, target for links, path.
manifest() {
    (
        cd "$1"
        find . -print0 | LC_ALL=C sort -z | while IFS= read -r -d '' entry; do
            detail="-"
            if [ -L "$entry" ]; then
                detail="$(readlink "$entry")"
            elif [ -f "$entry" ]; then
                detail="$(shasum -a 256 <"$entry" | cut -d ' ' -f 1)"
            fi
            echo "$(stat -f '%Sp' "$entry") $detail $entry"
        done
    )
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

manifest "$1" >"$WORK/first"
manifest "$2" >"$WORK/second"
[ -s "$WORK/first" ] || exit 64
if diff "$WORK/first" "$WORK/second"; then
    echo "Identical: $(grep -c '^-' "$WORK/first") files, byte for byte."
    exit 0
fi

ditto "$1" "$WORK/a.app"
ditto "$2" "$WORK/b.app"
for app in "$WORK/a.app" "$WORK/b.app"; do
    codesign --remove-signature "$app" || true
    rm -rf "$app/Contents/_CodeSignature"
done
manifest "$WORK/a.app" >"$WORK/first"
manifest "$WORK/b.app" >"$WORK/second"
if cmp -s "$WORK/first" "$WORK/second"; then
    echo "Same code, different signature. A different macOS version can cause this,"
    echo "because codesign is part of macOS. Compare the entitlements yourself."
    exit 2
fi
echo "Different: the apps do not contain the same code."
exit 1
