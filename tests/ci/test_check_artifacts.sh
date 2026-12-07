#!/usr/bin/env bash
# Plain bash test for tools/ci/check_artifacts.sh using fixture dirs.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
check="$here/../../tools/ci/check_artifacts.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failures=0

make_clean() {
    local d="$1"
    mkdir -p "$d/windows" "$d/linux" "$d/web"
    echo "exe" > "$d/windows/ProjectZoom.exe"
    echo "elf" > "$d/linux/ProjectZoom.x86_64"
    echo "html" > "$d/web/index.html"
    echo "pck res://main.gd" > "$d/web/index.pck"
}

expect() {
    local name="$1" want="$2" dir="$3" got=0
    "$check" "$dir" >/dev/null 2>&1 || got=$?
    if [[ "$got" -eq "$want" ]]; then
        echo "PASS: $name"
    else
        echo "FAIL: $name (expected exit $want, got $got)"
        failures=$((failures + 1))
    fi
}

make_clean "$tmp/clean";                                  expect "clean build passes" 0 "$tmp/clean"

make_clean "$tmp/webpath"
echo "res://addons/godotsteam/godotsteam.gd" > "$tmp/webpath/web/index.pck"
expect "web file with addons/godotsteam/ path fails" 1 "$tmp/webpath"

make_clean "$tmp/appid"
echo 480 > "$tmp/appid/linux/steam_appid.txt"
expect "steam_appid.txt in linux fails" 1 "$tmp/appid"

make_clean "$tmp/word"
echo 'var name := "godotsteam" # backend id' > "$tmp/word/web/index.pck"
expect "bare word godotsteam in web passes" 0 "$tmp/word"

make_clean "$tmp/bin"
touch "$tmp/bin/linux/libgodotsteam.linux.template_release.x86_64.so"
expect "godotsteam binary fails" 1 "$tmp/bin"

exit $(( failures > 0 ? 1 : 0 ))
