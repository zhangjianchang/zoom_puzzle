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
    echo "pck res://main.gd" > "$d/windows/ProjectZoom.pck"
    echo "elf" > "$d/linux/ProjectZoom.x86_64"
    echo "pck res://main.gd" > "$d/linux/ProjectZoom.pck"
    echo "html" > "$d/web/index.html"
    echo "pck res://main.gd" > "$d/web/index.pck"
}

expect() {
    local name="$1" want="$2" dir="$3" got=0
    shift 3
    env "$@" "$check" "$dir" >/dev/null 2>&1 || got=$?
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
touch "$tmp/bin/web/libgodotsteam.web.wasm32.so"
expect "godotsteam binary in web fails" 1 "$tmp/bin"

make_clean "$tmp/desk"
echo "res://addons/godotsteam/godotsteam.gdextension" > "$tmp/desk/linux/ProjectZoom.pck"
expect "godotsteam path in linux pck passes (desktop ships it)" 0 "$tmp/desk"

mkdir -p "$tmp/empty/windows" "$tmp/empty/linux" "$tmp/empty/web"
expect "empty platform dirs fail" 1 "$tmp/empty"

make_clean "$tmp/missing"
rm "$tmp/missing/linux/ProjectZoom.x86_64"
expect "missing expected output fails" 1 "$tmp/missing"

make_clean "$tmp/zero"
: > "$tmp/zero/web/index.html"
expect "zero-size expected output fails" 1 "$tmp/zero"

make_clean "$tmp/slash"
echo "res://addons/godotsteam/godotsteam.gd" > "$tmp/slash/web/index.pck"
expect "trailing-slash arg with web violation fails" 1 "$tmp/slash/"

make_clean "$tmp/big"
dd if=/dev/zero of="$tmp/big/web/big.bin" bs=1048576 count=0 seek=121 2>/dev/null
expect "web build over 120 MiB fails" 1 "$tmp/big"

make_clean "$tmp/cap"
expect "WEB_MAX_BYTES=10 on fixture web build fails" 1 "$tmp/cap" WEB_MAX_BYTES=10

exit $(( failures > 0 ? 1 : 0 ))
