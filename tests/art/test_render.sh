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
exit $((failures > 0))
