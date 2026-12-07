#!/usr/bin/env bash
# Plain bash test for tools/ci/release_guards.sh using fixture dirs.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
guards="$here/../../tools/ci/release_guards.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failures=0

make_repo() { # dir app_id with_gdextension(0|1)
    mkdir -p "$1/addons/godotsteam"
    printf '[application]\n\nsteam/app_id=%s\n' "$2" > "$1/project.godot"
    echo "readme" > "$1/addons/godotsteam/README.md"
    if [[ "$3" == "1" ]]; then echo "[configuration]" > "$1/addons/godotsteam/godotsteam.gdextension"; fi
}

expect() {
    local name="$1" want="$2" dir="$3" got=0
    "$guards" "$dir" >/dev/null 2>&1 || got=$?
    if [[ "$got" -eq "$want" ]]; then echo "PASS: $name"
    else echo "FAIL: $name (expected exit $want, got $got)"; failures=$((failures + 1)); fi
}

make_repo "$tmp/ok" 3141590 1;      expect "both fine passes" 0 "$tmp/ok"
make_repo "$tmp/noext" 3141590 0;   expect "no gdextension fails" 1 "$tmp/noext"
make_repo "$tmp/spacewar" 480 1;    expect "app_id 480 fails" 1 "$tmp/spacewar"

[[ "$failures" -eq 0 ]]
