#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

log="$(mktemp)"
trap 'rm -f "$log"' EXIT

# GUT silently skips test scripts that fail to load/parse and still exits 0,
# so scan the output for those specific engine/GUT messages as well.
gut_status=0
"${GODOT:-godot}" --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit 2>&1 | tee "$log" || gut_status=${PIPESTATUS[0]}

if grep -a -E 'SCRIPT ERROR: Parse Error|Failed to load script ".*" with error' "$log" >&2; then
    echo "run_tests.sh: FAIL - a script failed to load/parse (see lines above)" >&2
    exit 1
fi
exit "$gut_status"
