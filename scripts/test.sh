#!/bin/bash
# Runs the unit tests with Xcode or with only the Command Line Tools.
# Usage: scripts/test.sh [swift test options]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

FLAGS=()
DEVELOPER="${DEVELOPER_DIR:-$(xcode-select -p)}"
PLUGINS="${DEVELOPER}/usr/lib/swift/host/plugins/testing"
# The Command Line Tools keep the Swift Testing macros where SwiftPM does not look.
if [[ "$DEVELOPER" == */CommandLineTools && -d "$PLUGINS" ]]; then
    FLAGS=(-Xswiftc -plugin-path -Xswiftc "$PLUGINS")
fi
exec swift test ${FLAGS[@]+"${FLAGS[@]}"} "$@"
