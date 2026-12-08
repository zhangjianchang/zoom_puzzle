#!/usr/bin/env bash
# Plain bash test for tools/art/render.sh using the probe fixture.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$here/../.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failures=0

check() {
    if [[ "$2" == "$3" ]]; then echo "PASS: $1"; else echo "FAIL: $1 (want '$3', got '$2')"; failures=$((failures + 1)); fi
}

ART_SRC="$here/fixtures" ART_OUT="$tmp" "$root/tools/art/render.sh" probe front
out="$tmp/probe/art/probe_front.png"
[[ -f "$out" ]] || { echo "FAIL: output missing: $out"; exit 1; }
check "width" "$(sips -g pixelWidth "$out" | awk '/pixelWidth/{print $2}')" 3840
check "height" "$(sips -g pixelHeight "$out" | awk '/pixelHeight/{print $2}')" 2400
check "hasAlpha" "$(sips -g hasAlpha "$out" | awk '/hasAlpha/{print $2}')" yes

GODOT="${GODOT:-/Users/zhangjianchang/项目/aistudio/_tools/Godot.app/Contents/MacOS/Godot}"
px="$("$GODOT" --headless --path "$root" -s "$here/probe_pixels.gd" -- "$out" 3000,2000 100,100 500,500 2>&1 | awk '/^ALPHA/{print $2"="$3}' | tr '\n' ' ')"
get() { for kv in $px; do [[ "${kv%%=*}" == "$1" ]] && echo "${kv#*=}"; done; }
check "transparent at (3000,2000)" "$(get 3000,2000)" 0
check "opaque red rect at (100,100)" "$(get 100,100)" 255
glow="$(get 500,500)"
if [[ -n "$glow" && "$glow" -gt 100 ]]; then echo "PASS: @defs glow gradient resolved ($glow)"; else echo "FAIL: @defs glow gradient missing (alpha '$glow')"; failures=$((failures + 1)); fi

rc=0
CHROME=/nonexistent ART_SRC="$here/fixtures" ART_OUT="$tmp/x" "$root/tools/art/render.sh" probe front >/dev/null 2>&1 || rc=$?
check "missing Chrome exits 2" "$rc" 2

# stale output must not mask a failed render
mkdir -p "$tmp/stale/probe/art"; echo stale > "$tmp/stale/probe/art/probe_front.png"
fake="$tmp/fakechrome"; printf '#!/bin/sh\nexit 0\n' > "$fake"; chmod +x "$fake"
rc=0
CHROME="$fake" ART_SRC="$here/fixtures" ART_OUT="$tmp/stale" "$root/tools/art/render.sh" probe front >/dev/null 2>&1 || rc=$?
check "stale PNG does not mask failed render" "$([[ $rc -ne 0 ]] && echo fail || echo ok)" fail

exit $((failures > 0))
