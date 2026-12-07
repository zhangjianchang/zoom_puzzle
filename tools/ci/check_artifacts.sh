#!/usr/bin/env bash
# Usage: check_artifacts.sh <build_dir>
# build_dir contains windows/, linux/ and web/ exports. Fails (exit 1) if any
# Steam-only content leaked into them. Patterns are specific paths/file names,
# never the bare word "godotsteam", so game code strings do not false-positive.
set -euo pipefail

if [[ $# -ne 1 || ! -d "$1" ]]; then
    echo "usage: $0 <build_dir>" >&2
    exit 2
fi
build_dir="$1"
violations=0

fail() {
    echo "VIOLATION: $*" >&2
    violations=$((violations + 1))
}

# 1. steam_appid.txt must not be shipped anywhere.
while IFS= read -r f; do
    fail "steam_appid.txt present: $f"
done < <(find "$build_dir" -type f -name 'steam_appid.txt')

# 2. GodotSteam binaries / extension manifest must not be shipped anywhere.
while IFS= read -r f; do
    fail "godotsteam binary/manifest present: $f"
done < <(find "$build_dir" -type f \( -name '*libgodotsteam*' -o -name 'godotsteam.gdextension' \))

# 3. Web build: no addons/godotsteam/ path inside any file (the .pck lists paths).
if [[ -d "$build_dir/web" ]]; then
    while IFS= read -r f; do
        if grep -a -q -F 'addons/godotsteam/' "$f"; then
            fail "web file contains path addons/godotsteam/: $f"
        fi
    done < <(find "$build_dir/web" -type f)
else
    fail "missing directory: $build_dir/web"
fi

# 4. Binary names must not appear inside any file of any platform (e.g. a pck listing).
while IFS= read -r f; do
    if grep -a -q -E 'libgodotsteam|godotsteam\.gdextension' "$f"; then
        fail "godotsteam binary name referenced inside: $f"
    fi
done < <(find "$build_dir" -type f -name '*.pck' -o -type f -path "$build_dir/web/*")

if (( violations > 0 )); then
    echo "check_artifacts: $violations violation(s)" >&2
    exit 1
fi
echo "check_artifacts: OK"
