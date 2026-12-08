#!/usr/bin/env bash
# Usage: check_artifacts.sh <build_dir>
# build_dir contains windows/, linux/ and web/ exports. Fails (exit 1) if an
# expected output is missing/empty, if steam_appid.txt shipped anywhere, or if
# GodotSteam leaked into the web build (desktop builds ship GodotSteam), or if
# the web build exceeds 120 MiB (125829120 bytes; override with WEB_MAX_BYTES).
# Patterns are specific paths/file names, never the bare word "godotsteam",
# so game code strings do not false-positive.
set -euo pipefail

if [[ $# -ne 1 || ! -d "$1" ]]; then
    echo "usage: $0 <build_dir>" >&2
    exit 2
fi
build_dir="${1%/}"
violations=0

fail() {
    echo "VIOLATION: $*" >&2
    violations=$((violations + 1))
}

# 1. Expected outputs exist and are non-empty (do not fail open on empty dirs).
expected=(
    windows/ProjectZoom.exe
    windows/ProjectZoom.pck
    linux/ProjectZoom.x86_64
    linux/ProjectZoom.pck
    web/index.html
    web/index.pck
)
for rel in "${expected[@]}"; do
    if [[ ! -s "$build_dir/$rel" ]]; then
        fail "missing or empty expected output: $build_dir/$rel"
    fi
done

# 2. steam_appid.txt must not be shipped on any platform.
while IFS= read -r f; do
    fail "steam_appid.txt present: $f"
done < <(find "$build_dir" -type f -name 'steam_appid.txt')

# 3. Web only: no GodotSteam path, binary or manifest.
if [[ -d "$build_dir/web" ]]; then
    while IFS= read -r f; do
        fail "godotsteam binary/manifest in web build: $f"
    done < <(find "$build_dir/web" -type f \( -name '*libgodotsteam*' -o -name 'godotsteam.gdextension' \))

    while IFS= read -r f; do
        if grep -a -q -F 'addons/godotsteam/' "$f"; then
            fail "web file contains path addons/godotsteam/: $f"
        fi
        if grep -a -q -E 'libgodotsteam|godotsteam\.gdextension' "$f"; then
            fail "web file references godotsteam binary name: $f"
        fi
    done < <(find "$build_dir/web" -type f)
fi

# 4. Web only: total size cap (sum of per-file byte counts; portable wc -c).
web_max="${WEB_MAX_BYTES:-125829120}"
if [[ -d "$build_dir/web" ]]; then
    web_total=0
    while IFS= read -r f; do
        size="$(wc -c < "$f")"
        web_total=$((web_total + size))
    done < <(find "$build_dir/web" -type f)
    if (( web_total > web_max )); then
        fail "web build too large: $web_total bytes > $web_max"
    fi
fi

if (( violations > 0 )); then
    echo "check_artifacts: $violations violation(s)" >&2
    exit 1
fi
echo "check_artifacts: OK"
