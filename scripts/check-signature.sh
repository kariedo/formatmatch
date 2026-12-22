#!/bin/bash
# Checks that an app has the release signature: the right Developer ID, notarized by
# Apple, with the ticket stapled, and the sandbox as the only entitlement.
# Usage: scripts/check-signature.sh APP
set -euo pipefail

# A change of signer must go through a reviewed commit.
TEAM_ID="8BWX3L9MT9"
BUNDLE_ID="io.github.kariedo.formatmatch"

fail() { echo "error: $*" >&2; exit 1; }

if [ $# -ne 1 ] || [ ! -d "$1" ]; then
    echo "usage: $0 APP"
    exit 64
fi
APP="$1"

# The two certificate fields are Apple's markers for Developer ID.
REQUIREMENT="=anchor apple generic
    and certificate 1[field.1.2.840.113635.100.6.2.6] exists
    and certificate leaf[field.1.2.840.113635.100.6.1.13] exists
    and certificate leaf[subject.OU] = \"$TEAM_ID\"
    and identifier \"$BUNDLE_ID\"
    and notarized"
codesign --verify --strict --check-notarization -R "$REQUIREMENT" "$APP" ||
    fail "not a notarized Developer ID signature of team $TEAM_ID"
xcrun stapler validate -q "$APP" || fail "the notarization ticket is not stapled"

DETAILS="$(codesign -d --verbose=4 "$APP" 2>&1)"
grep -qE '^CodeDirectory .*flags=0x[0-9a-f]+\(runtime\)' <<<"$DETAILS" || fail "the hardened runtime is off"
ENTITLEMENTS="$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -convert json -o - -)"
[ "$ENTITLEMENTS" = '{"com.apple.security.app-sandbox":true}' ] ||
    fail "expected only the sandbox entitlement, got: $ENTITLEMENTS"

echo "Signed with the Developer ID of team $TEAM_ID."
echo "Notarized and stapled, hardened runtime, sandbox only."
